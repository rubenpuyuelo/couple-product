import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;

class WhiteboardWidgetService {
  const WhiteboardWidgetService._();

  static const _qualifiedAndroidName =
      'dev.coupleproduct.app.WhiteboardHomeWidgetProvider';

  static const _titleKey = 'whiteboard_widget_title';
  static const _subtitleKey = 'whiteboard_widget_subtitle';
  static const _strokeCountKey = 'whiteboard_widget_stroke_count';
  static const _photoCountKey = 'whiteboard_widget_photo_count';
  static const _previewPathKey = 'whiteboard_widget_photo_path';
  static const previewUrlPayloadKey = 'whiteboard_widget_preview_url';
  static const emptyPayloadKey = 'whiteboard_widget_empty';
  static const layerCountPayloadKey = 'whiteboard_widget_layer_count';
  static const photoCountPayloadKey = 'whiteboard_widget_photo_count';

  static Future<void> sync({
    required int strokeCount,
    required int photoCount,
    required Uint8List? boardPreviewBytes,
    required String? latestPhotoUrl,
    String boardPreviewExtension = 'png',
  }) async {
    final title = strokeCount == 0 && photoCount == 0
        ? 'Pizarra vacia'
        : 'Pizarra compartida';
    final subtitle =
        _buildSubtitle(strokeCount: strokeCount, photoCount: photoCount);

    await HomeWidget.saveWidgetData<String>(_titleKey, title);
    await HomeWidget.saveWidgetData<String>(_subtitleKey, subtitle);
    await HomeWidget.saveWidgetData<int>(_strokeCountKey, strokeCount);
    await HomeWidget.saveWidgetData<int>(_photoCountKey, photoCount);

    if (boardPreviewBytes != null && boardPreviewBytes.isNotEmpty) {
      await HomeWidget.saveFile(
        _previewPathKey,
        boardPreviewBytes,
        extension: boardPreviewExtension,
      );
    } else if (latestPhotoUrl != null && latestPhotoUrl.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(latestPhotoUrl));
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          await HomeWidget.saveFile(
            _previewPathKey,
            response.bodyBytes,
            extension: 'jpg',
          );
        } else {
          await HomeWidget.saveWidgetData<String>(_previewPathKey, null);
        }
      } catch (_) {
        await HomeWidget.saveWidgetData<String>(_previewPathKey, null);
      }
    } else {
      await HomeWidget.saveWidgetData<String>(_previewPathKey, null);
    }

    await update();
  }

  static Future<void> syncFromRemotePayload(Map<String, dynamic> data) async {
    if (data['type'] != 'whiteboard_changed') {
      return;
    }

    final isEmpty = data[emptyPayloadKey]?.toString() == 'true';
    final previewUrl = data[previewUrlPayloadKey]?.toString().trim() ?? '';
    final layerCount =
        int.tryParse(data[layerCountPayloadKey]?.toString() ?? '') ?? 0;
    final photoCount =
        int.tryParse(data[photoCountPayloadKey]?.toString() ?? '') ?? 0;

    if (isEmpty) {
      await HomeWidget.saveWidgetData<String>(_titleKey, 'Pizarra vacia');
      await HomeWidget.saveWidgetData<String>(
        _subtitleKey,
        _buildSubtitle(strokeCount: 0, photoCount: 0),
      );
      await HomeWidget.saveWidgetData<int>(_strokeCountKey, 0);
      await HomeWidget.saveWidgetData<int>(_photoCountKey, 0);
      await HomeWidget.saveWidgetData<String>(_previewPathKey, null);
      await update();
      return;
    }

    if (previewUrl.isEmpty) {
      await HomeWidget.saveWidgetData<String>(_titleKey, 'Pizarra compartida');
      await HomeWidget.saveWidgetData<String>(
        _subtitleKey,
        _buildSubtitle(strokeCount: layerCount, photoCount: photoCount),
      );
      await HomeWidget.saveWidgetData<int>(_strokeCountKey, layerCount);
      await HomeWidget.saveWidgetData<int>(_photoCountKey, photoCount);
      await update();
      return;
    }

    try {
      final response = await http.get(Uri.parse(previewUrl));
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          response.bodyBytes.isEmpty) {
        return;
      }

      await sync(
        strokeCount: layerCount,
        photoCount: photoCount,
        boardPreviewBytes: response.bodyBytes,
        boardPreviewExtension: 'jpg',
        latestPhotoUrl: null,
      );
    } catch (_) {}
  }

  static Future<void> update() async {
    try {
      await HomeWidget.updateWidget(
        qualifiedAndroidName: _qualifiedAndroidName,
      );
    } on PlatformException {
      // Ignored when running on platforms without this widget provider.
    }
  }

  static Future<bool> requestPinOnAndroid() async {
    try {
      final isSupported = await HomeWidget.isRequestPinWidgetSupported();
      if (isSupported != true) {
        return false;
      }
      await HomeWidget.requestPinWidget(
        qualifiedAndroidName: _qualifiedAndroidName,
      );
      return true;
    } on PlatformException {
      return false;
    }
  }

  static String _buildSubtitle({
    required int strokeCount,
    required int photoCount,
  }) {
    final traces = strokeCount == 1 ? '1 capa' : '$strokeCount capas';
    final photos = photoCount == 1 ? '1 foto' : '$photoCount fotos';
    return '$traces - $photos';
  }
}
