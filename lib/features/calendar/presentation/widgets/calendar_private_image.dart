import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/calendar_storage_paths.dart';

class CalendarPrivateImage extends StatefulWidget {
  const CalendarPrivateImage({
    super.key,
    required this.client,
    required this.bucketId,
    required this.objectPath,
    required this.fit,
    this.width,
    this.height,
    this.errorBuilder,
    this.signedUrlTtl = const Duration(minutes: 10),
  });

  final SupabaseClient client;
  final String bucketId;
  final String objectPath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final ImageErrorWidgetBuilder? errorBuilder;
  final Duration signedUrlTtl;

  @override
  State<CalendarPrivateImage> createState() => _CalendarPrivateImageState();
}

class _CalendarPrivateImageState extends State<CalendarPrivateImage> {
  String? _signedUrl;
  Object? _error;
  Timer? _refreshTimer;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadSignedUrl();
  }

  @override
  void didUpdateWidget(CalendarPrivateImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client ||
        oldWidget.bucketId != widget.bucketId ||
        oldWidget.objectPath != widget.objectPath ||
        oldWidget.signedUrlTtl != widget.signedUrlTtl) {
      _clearSensitiveState();
      _loadSignedUrl();
    }
  }

  @override
  void dispose() {
    _clearSensitiveState();
    super.dispose();
  }

  Future<void> _loadSignedUrl() async {
    final generation = ++_loadGeneration;
    if (!CalendarStoragePaths.isCalendarBucket(widget.bucketId) ||
        widget.objectPath.trim().isEmpty) {
      setState(() => _error = StateError('Invalid Calendar photo reference.'));
      return;
    }

    final authUserId = widget.client.auth.currentUser?.id;
    if (authUserId == null || authUserId.isEmpty) {
      setState(() => _error = StateError('Authentication required.'));
      return;
    }

    try {
      final signedUrl = await widget.client.storage
          .from(widget.bucketId)
          .createSignedUrl(widget.objectPath, widget.signedUrlTtl.inSeconds);
      if (!mounted ||
          generation != _loadGeneration ||
          widget.client.auth.currentUser?.id != authUserId) {
        return;
      }
      setState(() {
        _signedUrl = signedUrl;
        _error = null;
      });
      _scheduleRefresh();
    } catch (error) {
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _signedUrl = null;
        _error = error;
      });
    }
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    final refreshAfter = widget.signedUrlTtl - const Duration(seconds: 30);
    _refreshTimer = Timer(
      refreshAfter.isNegative ? widget.signedUrlTtl : refreshAfter,
      _loadSignedUrl,
    );
  }

  void _clearSensitiveState() {
    _loadGeneration++;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _signedUrl = null;
    _error = null;
  }

  @override
  Widget build(BuildContext context) {
    final signedUrl = _signedUrl;
    if (signedUrl == null) {
      if (_error != null && widget.errorBuilder != null) {
        return widget.errorBuilder!(
          context,
          Object(),
          StackTrace.current,
        );
      }
      return const SizedBox.expand();
    }

    return Image.network(
      signedUrl,
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      errorBuilder: widget.errorBuilder,
    );
  }
}
