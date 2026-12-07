import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../core/services/image_optimization_service.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../services/whiteboard_widget_service.dart';

class _WhiteboardStyle {
  const _WhiteboardStyle._();

  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const border = Color(0xFFE5D4B8);
  static const ink = Color(0xFF2E211B);
  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const cream = paper;
  static const creamLight = paperSoft;
  static const copper = caramel;
  static const copperDark = leatherDark;

  static const copperGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      leather,
      copperDark,
      Color(0xFF2B1710),
    ],
  );

  static const softShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x385A3425),
      offset: Offset(0, 8),
      blurRadius: 16,
    ),
    BoxShadow(
      color: Color(0x66FFFFFF),
      offset: Offset(-1, -1),
      blurRadius: 2,
    ),
  ];
}

enum _WhiteboardTool {
  draw,
  eraser,
  text,
  sticker;

  IconData get icon {
    return switch (this) {
      _WhiteboardTool.draw => Icons.brush_rounded,
      _WhiteboardTool.eraser => Icons.cleaning_services_rounded,
      _WhiteboardTool.text => Icons.title_rounded,
      _WhiteboardTool.sticker => Icons.auto_awesome_rounded,
    };
  }

  String get assetIcon {
    return switch (this) {
      _WhiteboardTool.draw => AppIconAssets.pincel,
      _WhiteboardTool.eraser => AppIconAssets.goma,
      _WhiteboardTool.text => AppIconAssets.texto,
      _WhiteboardTool.sticker => AppIconAssets.sticker,
    };
  }

  String get tooltip {
    return switch (this) {
      _WhiteboardTool.draw => 'Dibujar',
      _WhiteboardTool.eraser => 'Goma',
      _WhiteboardTool.text => 'Texto',
      _WhiteboardTool.sticker => 'Stickers',
    };
  }
}

enum _WhiteboardLayerType { text, sticker }

enum _WhiteboardLayerKind { stroke, text, sticker, photo }

class _WhiteboardSelection {
  const _WhiteboardSelection({
    required this.type,
    required this.id,
  });

  final _WhiteboardLayerType type;
  final String id;

  bool isText(_WhiteboardText text) {
    return type == _WhiteboardLayerType.text && id == text.id;
  }

  bool isSticker(_WhiteboardSticker sticker) {
    return type == _WhiteboardLayerType.sticker && id == sticker.id;
  }
}

double _layerSideForCanvas(double normalizedSize, Size canvasSize) {
  final minSide = canvasSize.width < canvasSize.height
      ? canvasSize.width
      : canvasSize.height;
  return normalizedSize * minSide;
}

Map<String, dynamic> _offsetToMap(Offset offset) {
  return <String, dynamic>{
    'x': offset.dx,
    'y': offset.dy,
  };
}

Offset? _offsetFromMap(Object? raw) {
  if (raw is! Map) {
    return null;
  }

  final map = Map<String, dynamic>.from(raw);
  final x = map['x'];
  final y = map['y'];
  if (x is! num || y is! num) {
    return null;
  }

  return Offset(
    x.toDouble().clamp(0.0, 1.0).toDouble(),
    y.toDouble().clamp(0.0, 1.0).toDouble(),
  );
}

Color? _colorFromRaw(Object? raw) {
  if (raw is int) {
    return Color(raw);
  }
  if (raw is num) {
    return Color(raw.toInt());
  }
  return null;
}

DateTime _dateFromRaw(Object? raw) {
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is String) {
    return DateTime.tryParse(raw)?.toUtc() ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

class WhiteboardPage extends StatefulWidget {
  const WhiteboardPage({super.key});

  @override
  State<WhiteboardPage> createState() => _WhiteboardPageState();
}

class _WhiteboardPageState extends State<WhiteboardPage> {
  late final Future<_WhiteboardSession?> _sessionFuture;
  final TextEditingController _textController = TextEditingController();
  final List<_Stroke> _strokes = <_Stroke>[];
  final List<_WhiteboardText> _texts = <_WhiteboardText>[];
  final List<_WhiteboardSticker> _stickers = <_WhiteboardSticker>[];
  final List<_WhiteboardHistorySnapshot> _undoStack =
      <_WhiteboardHistorySnapshot>[];
  final List<_WhiteboardHistorySnapshot> _redoStack =
      <_WhiteboardHistorySnapshot>[];
  _WhiteboardPhoto? _photo;
  final ImagePicker _imagePicker = ImagePicker();
  final ImageOptimizationService _imageOptimizationService =
      const ImageOptimizationService();

  static const _boardId = 'main';
  static const _photoLayerId = 'photo-main';
  static const _widgetPreviewPath = 'whiteboard/widget-preview/latest.jpg';
  static const _palette = <Color>[
    AppColors.textPrimary,
    Colors.white,
    AppColors.accentRose,
    AppColors.danger,
    Color(0xFFEF476F),
    AppColors.accentBlue,
    Color(0xFF118AB2),
    Color(0xFF2D4558),
    AppColors.accentMint,
    AppColors.success,
    Color(0xFF06D6A0),
    AppColors.accentOrange,
    AppColors.accentAmber,
    Color(0xFFFFD166),
    AppColors.accentViolet,
    Color(0xFF7353BA),
    Color(0xFF4B3C35),
  ];
  static const _stickerChoices = <_WhiteboardStickerDefinition>[
    _WhiteboardStickerDefinition(
      key: 'corazon',
      imagePath: 'assets/images/heart_3d.png',
      label: 'Corazon',
    ),
    _WhiteboardStickerDefinition(
      key: 'nota',
      imagePath: 'assets/images/music_note_3d.png',
      label: 'Nota',
    ),
  ];

  Color _selectedColor = AppColors.textPrimary;
  _WhiteboardTool _selectedTool = _WhiteboardTool.draw;
  _WhiteboardSelection? _selectedLayer;
  double _strokeWidth = 4;
  Size _canvasSize = Size.zero;
  Timer? _saveDebounce;
  bool _saving = false;
  bool _archiving = false;
  bool _isInteracting = false;
  bool _hasLocalPendingChanges = false;
  bool _showTextComposer = false;
  final Set<String> _photosPendingDeletion = <String>{};
  final Set<String> _dirtyLayerIds = <String>{};
  final Set<String> _deletedLayerIds = <String>{};
  String? _appliedRemoteHash;
  String? _pendingRemoteHash;
  bool _clearPending = false;
  int _layerSerial = 0;
  _WhiteboardHistorySnapshot? _eraseUndoSnapshot;
  _WhiteboardHistorySnapshot? _moveUndoSnapshot;
  _WhiteboardHistorySnapshot? _sizeUndoSnapshot;
  bool _moveUndoCommitted = false;
  bool _sizeUndoCommitted = false;

  static const _maxHistoryEntries = 40;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    _textController.dispose();
    super.dispose();
  }

  Future<_WhiteboardSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _WhiteboardSession(client: client, user: user);
  }

  Offset _normalize(Offset point) {
    final width = _canvasSize.width;
    final height = _canvasSize.height;
    if (width <= 0 || height <= 0) {
      return Offset.zero;
    }

    final x = (point.dx / width).clamp(0.0, 1.0);
    final y = (point.dy / height).clamp(0.0, 1.0);
    return Offset(x, y);
  }

  String _hashFromPayload({
    required List<_Stroke> strokes,
    required _WhiteboardPhoto? photo,
    required List<_WhiteboardText> texts,
    required List<_WhiteboardSticker> stickers,
  }) {
    return jsonEncode(
      _WhiteboardPayload(
        strokes: strokes,
        photo: photo,
        texts: texts,
        stickers: stickers,
      ).toMap(),
    );
  }

  _WhiteboardHistorySnapshot _historySnapshot() {
    final strokes = _strokes.map(_cloneStroke).toList();
    final texts = List<_WhiteboardText>.from(_texts);
    final stickers = List<_WhiteboardSticker>.from(_stickers);
    final photo = _photo;

    return _WhiteboardHistorySnapshot(
      strokes: strokes,
      photo: photo,
      texts: texts,
      stickers: stickers,
      hash: _hashFromPayload(
        strokes: strokes,
        photo: photo,
        texts: texts,
        stickers: stickers,
      ),
    );
  }

  _Stroke _cloneStroke(_Stroke stroke) {
    return stroke.copyWith(points: List<Offset>.from(stroke.points));
  }

  void _pushUndoSnapshot(
    _WhiteboardHistorySnapshot snapshot, {
    bool clearRedo = true,
  }) {
    if (_undoStack.isNotEmpty && _undoStack.last.hash == snapshot.hash) {
      if (clearRedo) {
        _redoStack.clear();
      }
      return;
    }

    _undoStack.add(snapshot);
    if (_undoStack.length > _maxHistoryEntries) {
      _undoStack.removeAt(0);
    }
    if (clearRedo) {
      _redoStack.clear();
    }
  }

  void _recordUndoSnapshot() {
    _pushUndoSnapshot(_historySnapshot());
  }

  void _pushRedoSnapshot(_WhiteboardHistorySnapshot snapshot) {
    if (_redoStack.isNotEmpty && _redoStack.last.hash == snapshot.hash) {
      return;
    }

    _redoStack.add(snapshot);
    if (_redoStack.length > _maxHistoryEntries) {
      _redoStack.removeAt(0);
    }
  }

  Set<String> _currentLayerIds() {
    return <String>{
      for (final stroke in _strokes) stroke.id,
      for (final text in _texts) text.id,
      for (final sticker in _stickers) sticker.id,
      if (_photo != null) _photoLayerId,
    };
  }

  void _restoreHistorySnapshot(_WhiteboardHistorySnapshot snapshot) {
    final previousLayerIds = _currentLayerIds();
    final previousPhotoPath = _photo?.photoPath;

    _strokes
      ..clear()
      ..addAll(snapshot.strokes.map(_cloneStroke));
    _texts
      ..clear()
      ..addAll(snapshot.texts);
    _stickers
      ..clear()
      ..addAll(snapshot.stickers);
    _photo = snapshot.photo;

    final nextLayerIds = _currentLayerIds();
    for (final id in previousLayerIds.difference(nextLayerIds)) {
      _markLayerDeleted(id);
    }
    for (final id in nextLayerIds) {
      _markLayerDirty(id);
    }

    if (previousPhotoPath != null &&
        previousPhotoPath.isNotEmpty &&
        _photo?.photoPath != previousPhotoPath) {
      _photosPendingDeletion.add(previousPhotoPath);
    }
    final nextPhotoPath = _photo?.photoPath;
    if (nextPhotoPath != null && nextPhotoPath.isNotEmpty) {
      _photosPendingDeletion.remove(nextPhotoPath);
    }

    _selectedLayer = null;
    _hasLocalPendingChanges = true;
    _clearPending = false;
  }

  bool get _hasDrawableContent {
    return _strokes.isNotEmpty ||
        _texts.isNotEmpty ||
        _stickers.isNotEmpty ||
        _photo != null;
  }

  void _markLayerDirty(String id) {
    _deletedLayerIds.remove(id);
    _dirtyLayerIds.add(id);
  }

  void _markLayerDeleted(String id) {
    _dirtyLayerIds.remove(id);
    _deletedLayerIds.add(id);
  }

  Map<String, dynamic>? _rowForLayerId(String id, String userId) {
    final now = DateTime.now().toUtc().toIso8601String();

    for (final stroke in _strokes) {
      if (stroke.id == id) {
        return <String, dynamic>{
          'id': stroke.id,
          'board_id': _boardId,
          'layer_type': 'stroke',
          'payload': stroke.toMap(),
          'updated_by': userId,
          'updated_at': now,
        };
      }
    }

    for (final text in _texts) {
      if (text.id == id) {
        return <String, dynamic>{
          'id': text.id,
          'board_id': _boardId,
          'layer_type': 'text',
          'payload': text.toMap(),
          'updated_by': userId,
          'updated_at': now,
        };
      }
    }

    for (final sticker in _stickers) {
      if (sticker.id == id) {
        return <String, dynamic>{
          'id': sticker.id,
          'board_id': _boardId,
          'layer_type': 'sticker',
          'payload': sticker.toMap(),
          'updated_by': userId,
          'updated_at': now,
        };
      }
    }

    final photo = _photo;
    if (id == _photoLayerId && photo != null) {
      return <String, dynamic>{
        'id': _photoLayerId,
        'board_id': _boardId,
        'layer_type': 'photo',
        'payload': photo.toMap(),
        'updated_by': userId,
        'updated_at': now,
      };
    }

    return null;
  }

  void _setCanvasSize(Size size) {
    if (_canvasSize == size) {
      return;
    }
    _canvasSize = size;
  }

  void _startStroke(DragStartDetails details) {
    if (_canvasSize.width <= 0 || _canvasSize.height <= 0) {
      return;
    }

    switch (_selectedTool) {
      case _WhiteboardTool.draw:
        _recordUndoSnapshot();
        setState(() {
          final stroke = _Stroke(
            id: _newLayerId('stroke'),
            points: <Offset>[_normalize(details.localPosition)],
            color: _selectedColor,
            width: _strokeWidth,
            createdAt: DateTime.now().toUtc(),
          );
          _isInteracting = true;
          _hasLocalPendingChanges = true;
          _selectedLayer = null;
          _strokes.add(stroke);
          _markLayerDirty(stroke.id);
        });
      case _WhiteboardTool.eraser:
        _eraseUndoSnapshot = _historySnapshot();
        setState(() {
          _isInteracting = true;
          _selectedLayer = null;
          if (_eraseAt(details.localPosition)) {
            _pushUndoSnapshot(_eraseUndoSnapshot!);
            _eraseUndoSnapshot = null;
            _hasLocalPendingChanges = true;
          }
        });
      case _WhiteboardTool.text:
      case _WhiteboardTool.sticker:
        return;
    }
  }

  void _appendPoint(DragUpdateDetails details) {
    switch (_selectedTool) {
      case _WhiteboardTool.draw:
        if (_strokes.isEmpty) {
          return;
        }
        setState(() {
          _hasLocalPendingChanges = true;
          _strokes.last.points.add(_normalize(details.localPosition));
          _markLayerDirty(_strokes.last.id);
        });
      case _WhiteboardTool.eraser:
        setState(() {
          if (_eraseAt(details.localPosition)) {
            final snapshot = _eraseUndoSnapshot;
            if (snapshot != null) {
              _pushUndoSnapshot(snapshot);
              _eraseUndoSnapshot = null;
            }
            _hasLocalPendingChanges = true;
          }
        });
      case _WhiteboardTool.text:
      case _WhiteboardTool.sticker:
        return;
    }
  }

  void _finishStroke(_WhiteboardSession session) {
    if (!_isInteracting) {
      return;
    }
    _isInteracting = false;
    _eraseUndoSnapshot = null;
    _scheduleSave(session);
  }

  bool _eraseAt(Offset localPosition) {
    final erasedLayer = _eraseLayersAt(localPosition);
    final erasedStroke = _eraseStrokesAt(localPosition);
    return erasedLayer || erasedStroke;
  }

  bool _eraseLayersAt(Offset localPosition) {
    var changed = false;

    for (var index = _stickers.length - 1; index >= 0; index--) {
      final sticker = _stickers[index];
      final side = (_layerSideForCanvas(sticker.size, _canvasSize) * 1.18)
          .clamp(44.0, 190.0)
          .toDouble();
      final center = Offset(
        sticker.position.dx * _canvasSize.width,
        sticker.position.dy * _canvasSize.height,
      );
      final hitBox = Rect.fromCenter(
        center: center,
        width: side,
        height: side,
      ).inflate(8);
      if (hitBox.contains(localPosition)) {
        final removed = _stickers.removeAt(index);
        _markLayerDeleted(removed.id);
        changed = true;
      }
    }

    for (var index = _texts.length - 1; index >= 0; index--) {
      final text = _texts[index];
      final width = (_canvasSize.width * 0.68).clamp(120.0, 320.0).toDouble();
      final fontSize = _layerSideForCanvas(text.size, _canvasSize)
          .clamp(18.0, 72.0)
          .toDouble();
      final center = Offset(
        text.position.dx * _canvasSize.width,
        text.position.dy * _canvasSize.height,
      );
      final hitBox = Rect.fromCenter(
        center: center,
        width: width,
        height: fontSize * 2.6,
      ).inflate(8);
      if (hitBox.contains(localPosition)) {
        final removed = _texts.removeAt(index);
        _markLayerDeleted(removed.id);
        changed = true;
      }
    }

    if (changed) {
      _selectedLayer = null;
    }
    return changed;
  }

  bool _eraseStrokesAt(Offset localPosition) {
    if (_strokes.isEmpty) {
      return false;
    }

    final eraseRadius = (_strokeWidth * 1.8).clamp(12.0, 30.0).toDouble();
    final nextStrokes = <_Stroke>[];
    var changed = false;

    for (final stroke in _strokes) {
      final remaining = _remainingStrokeParts(
        stroke: stroke,
        localPosition: localPosition,
        eraseRadius: eraseRadius,
      );
      if (remaining.length != 1 || remaining.single != stroke) {
        changed = true;
        _markLayerDeleted(stroke.id);
        for (final remainingStroke in remaining) {
          _markLayerDirty(remainingStroke.id);
        }
      }
      nextStrokes.addAll(remaining);
    }

    if (!changed) {
      return false;
    }

    _strokes
      ..clear()
      ..addAll(nextStrokes);
    return true;
  }

  List<_Stroke> _remainingStrokeParts({
    required _Stroke stroke,
    required Offset localPosition,
    required double eraseRadius,
  }) {
    final hitRadius = eraseRadius + stroke.width / 2;
    final parts = <List<Offset>>[];
    var currentPart = <Offset>[];
    var changed = false;

    for (var index = 0; index < stroke.points.length; index++) {
      final point = stroke.points[index];
      final canvasPoint = _pointOnCanvas(point);
      final touchesPoint = (canvasPoint - localPosition).distance <= hitRadius;
      final touchesSegment = index > 0 &&
          _isNearSegment(
            localPosition,
            _pointOnCanvas(stroke.points[index - 1]),
            canvasPoint,
            hitRadius,
          );

      if (touchesPoint || touchesSegment) {
        changed = true;
        if (currentPart.isNotEmpty) {
          parts.add(currentPart);
          currentPart = <Offset>[];
        }
        continue;
      }

      currentPart.add(point);
    }

    if (currentPart.isNotEmpty) {
      parts.add(currentPart);
    }

    if (!changed) {
      return <_Stroke>[stroke];
    }

    return parts
        .where((points) => points.isNotEmpty)
        .map(
          (points) => stroke.copyWith(
            id: _newLayerId('stroke'),
            points: points,
          ),
        )
        .toList();
  }

  Offset _pointOnCanvas(Offset point) {
    return Offset(
      point.dx * _canvasSize.width,
      point.dy * _canvasSize.height,
    );
  }

  bool _isNearSegment(
    Offset target,
    Offset start,
    Offset end,
    double radius,
  ) {
    final segment = end - start;
    final lengthSquared = segment.dx * segment.dx + segment.dy * segment.dy;
    if (lengthSquared <= 0) {
      return (target - start).distance <= radius;
    }

    final rawT = ((target.dx - start.dx) * segment.dx +
            (target.dy - start.dy) * segment.dy) /
        lengthSquared;
    final t = rawT.clamp(0.0, 1.0).toDouble();
    final projection = Offset(
      start.dx + segment.dx * t,
      start.dy + segment.dy * t,
    );
    return (target - projection).distance <= radius;
  }

  void _scheduleSave(_WhiteboardSession session) {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(milliseconds: 500),
      () => _saveWhiteboard(session),
    );
  }

  Future<void> _saveWhiteboard(_WhiteboardSession session) async {
    if (!_hasLocalPendingChanges) {
      return;
    }

    setState(() => _saving = true);
    final hash = _hashFromPayload(
      strokes: _strokes,
      photo: _photo,
      texts: _texts,
      stickers: _stickers,
    );

    try {
      final dirtyIds = List<String>.from(_dirtyLayerIds);
      final deletedIds = List<String>.from(_deletedLayerIds);
      final shouldClear = _clearPending;
      final hadChanges =
          shouldClear || dirtyIds.isNotEmpty || deletedIds.isNotEmpty;

      if (shouldClear) {
        await session.client
            .from(SupabaseTables.sharedWhiteboardLayers)
            .delete()
            .eq('board_id', _boardId);
      } else {
        for (final id in deletedIds) {
          await session.client
              .from(SupabaseTables.sharedWhiteboardLayers)
              .delete()
              .eq('board_id', _boardId)
              .eq('id', id);
        }
      }

      final dirtyRows = dirtyIds
          .map((id) => _rowForLayerId(id, session.user.id))
          .whereType<Map<String, dynamic>>()
          .toList();
      if (dirtyRows.isNotEmpty) {
        await session.client.from(SupabaseTables.sharedWhiteboardLayers).upsert(
              dirtyRows,
              onConflict: 'id',
            );
      }

      _appliedRemoteHash = hash;
      _clearPending = false;
      _dirtyLayerIds.removeAll(dirtyIds);
      _deletedLayerIds.removeAll(deletedIds);
      _hasLocalPendingChanges =
          _dirtyLayerIds.isNotEmpty || _deletedLayerIds.isNotEmpty;
      if (_photosPendingDeletion.isNotEmpty) {
        final pending = List<String>.from(_photosPendingDeletion);
        _photosPendingDeletion.clear();
        for (final path in pending) {
          await _deletePhotoFromStorage(session, path);
        }
      }
      final widgetPreviewUrl = await _syncWidgetPreview(session);
      if (hadChanges) {
        await PushNotificationService.instance.notifyPartner(
          kind: PartnerNotificationKind.whiteboardChanged,
          title: 'Pizarra actualizada',
          body: 'Hay algo nuevo en vuestra pizarra.',
          route: AppRoutes.whiteboard,
          cooldown: const Duration(minutes: 2),
          data: _whiteboardNotificationData(previewUrl: widgetPreviewUrl),
        );
      }
      if (_hasLocalPendingChanges) {
        _scheduleSave(session);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar la pizarra: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _undo(_WhiteboardSession session) {
    if (_undoStack.isNotEmpty) {
      final current = _historySnapshot();
      final previous = _undoStack.removeLast();
      _pushRedoSnapshot(current);
      setState(() => _restoreHistorySnapshot(previous));
      _scheduleSave(session);
      return;
    }

    if (!_hasDrawableContent) {
      return;
    }

    final current = _historySnapshot();
    setState(() {
      if (_removeSelectedLayerInState()) {
        // Selection deletion is handled first for predictable editing.
      } else if (_latestLayerKind() == _WhiteboardLayerKind.text) {
        final removed = _texts.removeLast();
        _markLayerDeleted(removed.id);
      } else if (_latestLayerKind() == _WhiteboardLayerKind.sticker) {
        final removed = _stickers.removeLast();
        _markLayerDeleted(removed.id);
      } else if (_latestLayerKind() == _WhiteboardLayerKind.photo) {
        _photosPendingDeletion.add(_photo!.photoPath);
        _markLayerDeleted(_photoLayerId);
        _photo = null;
      } else if (_strokes.isNotEmpty) {
        final removed = _strokes.removeLast();
        _markLayerDeleted(removed.id);
      }
      _hasLocalPendingChanges = true;
    });
    _pushRedoSnapshot(current);
    _scheduleSave(session);
  }

  void _redo(_WhiteboardSession session) {
    if (_redoStack.isEmpty) {
      return;
    }

    final current = _historySnapshot();
    final next = _redoStack.removeLast();
    _pushUndoSnapshot(current, clearRedo: false);
    setState(() => _restoreHistorySnapshot(next));
    _scheduleSave(session);
  }

  void _clear(_WhiteboardSession session) {
    if (!_hasDrawableContent) {
      return;
    }

    _recordUndoSnapshot();
    if (_photo != null) {
      _photosPendingDeletion.add(_photo!.photoPath);
    }
    setState(() {
      for (final stroke in _strokes) {
        _markLayerDeleted(stroke.id);
      }
      for (final text in _texts) {
        _markLayerDeleted(text.id);
      }
      for (final sticker in _stickers) {
        _markLayerDeleted(sticker.id);
      }
      if (_photo != null) {
        _markLayerDeleted(_photoLayerId);
      }
      _strokes.clear();
      _texts.clear();
      _stickers.clear();
      _photo = null;
      _selectedLayer = null;
      _hasLocalPendingChanges = true;
      _clearPending = true;
    });
    _scheduleSave(session);
  }

  _WhiteboardLayerKind _latestLayerKind() {
    var latestKind = _WhiteboardLayerKind.stroke;
    DateTime? latestAt;

    void consider(_WhiteboardLayerKind kind, DateTime createdAt) {
      if (latestAt == null || !createdAt.isBefore(latestAt!)) {
        latestKind = kind;
        latestAt = createdAt;
      }
    }

    if (_strokes.isNotEmpty) {
      consider(_WhiteboardLayerKind.stroke, _strokes.last.createdAt);
    }

    if (_texts.isNotEmpty) {
      consider(_WhiteboardLayerKind.text, _texts.last.createdAt);
    }

    if (_stickers.isNotEmpty) {
      consider(_WhiteboardLayerKind.sticker, _stickers.last.createdAt);
    }

    if (_photo != null) {
      consider(_WhiteboardLayerKind.photo, _photo!.addedAt);
    }

    return latestKind;
  }

  bool _removeSelectedLayerInState() {
    final selected = _selectedLayer;
    if (selected == null) {
      return false;
    }

    final countBefore = switch (selected.type) {
      _WhiteboardLayerType.text => _texts.length,
      _WhiteboardLayerType.sticker => _stickers.length,
    };

    switch (selected.type) {
      case _WhiteboardLayerType.text:
        _texts.removeWhere((item) => item.id == selected.id);
      case _WhiteboardLayerType.sticker:
        _stickers.removeWhere((item) => item.id == selected.id);
    }

    final countAfter = switch (selected.type) {
      _WhiteboardLayerType.text => _texts.length,
      _WhiteboardLayerType.sticker => _stickers.length,
    };

    if (countAfter < countBefore) {
      _selectedLayer = null;
      _markLayerDeleted(selected.id);
      return true;
    }

    return false;
  }

  void _beginTextEntry() {
    setState(() {
      _selectedTool = _WhiteboardTool.text;
      _selectedLayer = null;
      _showTextComposer = true;
      _textController.clear();
    });
  }

  void _cancelTextEntry() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _showTextComposer = false;
      if (_selectedTool == _WhiteboardTool.text) {
        _selectedTool = _WhiteboardTool.draw;
      }
    });
  }

  void _addText(_WhiteboardSession session) {
    final trimmed = _textController.text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final body = trimmed.length > 160 ? trimmed.substring(0, 160) : trimmed;

    _recordUndoSnapshot();
    final text = _WhiteboardText(
      id: _newLayerId('text'),
      body: body,
      color: _selectedColor,
      position: const Offset(0.5, 0.5),
      size: 0.09,
      rotation: 0,
      createdAt: DateTime.now().toUtc(),
    );

    setState(() {
      _selectedTool = _WhiteboardTool.text;
      _showTextComposer = false;
      _selectedLayer = _WhiteboardSelection(
        type: _WhiteboardLayerType.text,
        id: text.id,
      );
      _texts.add(text);
      _hasLocalPendingChanges = true;
      _markLayerDirty(text.id);
    });
    FocusManager.instance.primaryFocus?.unfocus();
    _textController.clear();
    _scheduleSave(session);
  }

  void _addSticker(
    _WhiteboardSession session,
    _WhiteboardStickerDefinition sticker,
  ) {
    _recordUndoSnapshot();
    final layer = _WhiteboardSticker(
      id: _newLayerId('sticker'),
      key: sticker.key,
      imagePath: sticker.imagePath,
      storagePath: sticker.storagePath,
      position: const Offset(0.5, 0.5),
      size: 0.25,
      rotation: 0,
      createdAt: DateTime.now().toUtc(),
    );

    setState(() {
      _selectedTool = _WhiteboardTool.sticker;
      _selectedLayer = _WhiteboardSelection(
        type: _WhiteboardLayerType.sticker,
        id: layer.id,
      );
      _stickers.add(layer);
      _hasLocalPendingChanges = true;
      _markLayerDirty(layer.id);
    });
    _scheduleSave(session);
  }

  void _selectLayer(_WhiteboardSelection selection) {
    setState(() {
      _selectedLayer = selection;
      _selectedTool = selection.type == _WhiteboardLayerType.sticker
          ? _WhiteboardTool.sticker
          : _WhiteboardTool.text;
      _showTextComposer = false;
    });
  }

  void _deselectLayer() {
    if (_selectedLayer == null) {
      return;
    }
    setState(() => _selectedLayer = null);
  }

  void _moveLayer(
    _WhiteboardSession session,
    _WhiteboardSelection selection,
    Offset delta,
  ) {
    if (_canvasSize.width <= 0 || _canvasSize.height <= 0) {
      return;
    }

    final normalizedDelta = Offset(
      delta.dx / _canvasSize.width,
      delta.dy / _canvasSize.height,
    );

    _moveUndoSnapshot ??= _historySnapshot();
    setState(() {
      _selectedLayer = selection;
      var changed = false;
      switch (selection.type) {
        case _WhiteboardLayerType.text:
          final index = _texts.indexWhere((item) => item.id == selection.id);
          if (index >= 0) {
            if (!_moveUndoCommitted && _moveUndoSnapshot != null) {
              _pushUndoSnapshot(_moveUndoSnapshot!);
              _moveUndoCommitted = true;
            }
            _texts[index] = _texts[index].copyWith(
              position: _clampOffset(_texts[index].position + normalizedDelta),
            );
            _markLayerDirty(_texts[index].id);
            changed = true;
          }
        case _WhiteboardLayerType.sticker:
          final index = _stickers.indexWhere((item) => item.id == selection.id);
          if (index >= 0) {
            if (!_moveUndoCommitted && _moveUndoSnapshot != null) {
              _pushUndoSnapshot(_moveUndoSnapshot!);
              _moveUndoCommitted = true;
            }
            _stickers[index] = _stickers[index].copyWith(
              position:
                  _clampOffset(_stickers[index].position + normalizedDelta),
            );
            _markLayerDirty(_stickers[index].id);
            changed = true;
          }
      }
      if (changed) {
        _hasLocalPendingChanges = true;
      }
    });
  }

  void _finishLayerMove(_WhiteboardSession session) {
    _moveUndoSnapshot = null;
    _moveUndoCommitted = false;
    _scheduleSave(session);
  }

  void _beginSelectedLayerResize() {
    if (_selectedLayer == null) {
      return;
    }
    _sizeUndoSnapshot = _historySnapshot();
    _sizeUndoCommitted = false;
  }

  void _changeSelectedLayerSize(
    _WhiteboardSession session,
    double value,
  ) {
    final selected = _selectedLayer;
    if (selected == null) {
      return;
    }

    _sizeUndoSnapshot ??= _historySnapshot();
    setState(() {
      var changed = false;
      switch (selected.type) {
        case _WhiteboardLayerType.text:
          final index = _texts.indexWhere((item) => item.id == selected.id);
          if (index >= 0) {
            if (!_sizeUndoCommitted && _sizeUndoSnapshot != null) {
              _pushUndoSnapshot(_sizeUndoSnapshot!);
              _sizeUndoCommitted = true;
            }
            _texts[index] = _texts[index].copyWith(size: value);
            _markLayerDirty(_texts[index].id);
            changed = true;
          }
        case _WhiteboardLayerType.sticker:
          final index = _stickers.indexWhere((item) => item.id == selected.id);
          if (index >= 0) {
            if (!_sizeUndoCommitted && _sizeUndoSnapshot != null) {
              _pushUndoSnapshot(_sizeUndoSnapshot!);
              _sizeUndoCommitted = true;
            }
            _stickers[index] = _stickers[index].copyWith(size: value);
            _markLayerDirty(_stickers[index].id);
            changed = true;
          }
      }
      if (changed) {
        _hasLocalPendingChanges = true;
      }
    });
    _scheduleSave(session);
  }

  void _finishSelectedLayerResize(_WhiteboardSession session) {
    _sizeUndoSnapshot = null;
    _sizeUndoCommitted = false;
    _scheduleSave(session);
  }

  void _rotateSelectedLayer(
    _WhiteboardSession session,
    double amount,
  ) {
    final selected = _selectedLayer;
    if (selected == null) {
      return;
    }

    _recordUndoSnapshot();
    setState(() {
      _hasLocalPendingChanges = true;
      switch (selected.type) {
        case _WhiteboardLayerType.text:
          final index = _texts.indexWhere((item) => item.id == selected.id);
          if (index >= 0) {
            _texts[index] = _texts[index].copyWith(
              rotation: _texts[index].rotation + amount,
            );
            _markLayerDirty(_texts[index].id);
          }
        case _WhiteboardLayerType.sticker:
          final index = _stickers.indexWhere((item) => item.id == selected.id);
          if (index >= 0) {
            _stickers[index] = _stickers[index].copyWith(
              rotation: _stickers[index].rotation + amount,
            );
            _markLayerDirty(_stickers[index].id);
          }
      }
    });
    _scheduleSave(session);
  }

  void _deleteSelectedLayer(_WhiteboardSession session) {
    if (_selectedLayer == null) {
      return;
    }

    _recordUndoSnapshot();
    setState(() {
      _removeSelectedLayerInState();
      _hasLocalPendingChanges = true;
    });
    _scheduleSave(session);
  }

  void _setTool(_WhiteboardTool tool) {
    setState(() {
      _selectedTool = tool;
      if (tool == _WhiteboardTool.draw || tool == _WhiteboardTool.eraser) {
        _selectedLayer = null;
      }
      if (tool != _WhiteboardTool.text) {
        _showTextComposer = false;
      }
    });
  }

  double _selectedLayerSize() {
    final selected = _selectedLayer;
    if (selected == null) {
      return 0.22;
    }

    switch (selected.type) {
      case _WhiteboardLayerType.text:
        for (final text in _texts) {
          if (text.id == selected.id) {
            return text.size;
          }
        }
      case _WhiteboardLayerType.sticker:
        for (final sticker in _stickers) {
          if (sticker.id == selected.id) {
            return sticker.size;
          }
        }
    }

    return 0.22;
  }

  String _newLayerId(String prefix) {
    _layerSerial += 1;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_layerSerial';
  }

  Offset _clampOffset(Offset value) {
    return Offset(
      value.dx.clamp(0.03, 0.97).toDouble(),
      value.dy.clamp(0.03, 0.97).toDouble(),
    );
  }

  Future<void> _pinWidget() async {
    final requested = await WhiteboardWidgetService.requestPinOnAndroid();
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          requested
              ? 'Se envio la solicitud para anclar el widget en la home.'
              : 'Tu launcher no admite anclado automatico. Puedes anadirlo manualmente desde Widgets.',
        ),
      ),
    );
  }

  Future<void> _saveArchive(_WhiteboardSession session) async {
    if (_strokes.isEmpty &&
        _texts.isEmpty &&
        _stickers.isEmpty &&
        _photo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La pizarra esta vacia.')),
      );
      return;
    }

    setState(() => _archiving = true);
    String? uploadedPath;

    try {
      final previewBytes = await _renderWidgetBoardPreview(
        session: session,
        strokes: _strokes,
        photo: _photo,
        texts: _texts,
        stickers: _stickers,
      );
      if (previewBytes == null || previewBytes.isEmpty) {
        return;
      }

      final archiveId = DateTime.now().microsecondsSinceEpoch.toString();
      final objectPath =
          '${session.user.id}/whiteboard/archives/$archiveId.jpg';
      final jpegBytes = await _readOptimizedJpegBytesFromBytes(
        previewBytes,
        prefix: 'cp_whiteboard_archive',
      );

      await session.client.storage
          .from(SupabaseTables.calendarDayPhotosBucket)
          .uploadBinary(
            objectPath,
            jpegBytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              cacheControl: '3600',
            ),
          );
      uploadedPath = objectPath;

      await session.client.from(SupabaseTables.sharedWhiteboardArchives).insert(
        <String, dynamic>{
          'id': archiveId,
          'board_id': _boardId,
          'payload': _WhiteboardPayload(
            strokes: List<_Stroke>.from(_strokes),
            photo: _photo,
            texts: List<_WhiteboardText>.from(_texts),
            stickers: List<_WhiteboardSticker>.from(_stickers),
          ).toMap(),
          'preview_path': objectPath,
          'layer_count': _strokes.length +
              _texts.length +
              _stickers.length +
              (_photo == null ? 0 : 1),
          'saved_by': session.user.id,
        },
      );

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pizarra guardada.')),
      );
    } catch (error) {
      if (uploadedPath != null) {
        await _deletePhotoFromStorage(session, uploadedPath);
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar la pizarra: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _archiving = false);
      }
    }
  }

  void _openArchive(_WhiteboardSession session) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _WhiteboardArchivePage(client: session.client),
      ),
    );
  }

  List<PlatformUiSettings> _stickerCropUiSettings() {
    return <PlatformUiSettings>[
      AndroidUiSettings(
        toolbarTitle: 'Crear sticker',
        toolbarColor: _WhiteboardStyle.paperSoft,
        toolbarWidgetColor: _WhiteboardStyle.ink,
        backgroundColor: _WhiteboardStyle.paper,
        activeControlsWidgetColor: _WhiteboardStyle.copper,
        initAspectRatio: CropAspectRatioPreset.square,
        lockAspectRatio: false,
      ),
      IOSUiSettings(
        title: 'Crear sticker',
        aspectRatioLockEnabled: false,
      ),
    ];
  }

  Future<Uint8List> _readOptimizedJpegBytesFromCropped(
    CroppedFile cropped,
  ) async {
    final croppedFile = File(cropped.path);
    try {
      return await _readOptimizedJpegBytesFromFile(croppedFile);
    } finally {
      await _deleteTempFile(croppedFile);
    }
  }

  Future<void> _openStickerEditor(_WhiteboardSession session) async {
    final bytes = await showModalBottomSheet<Uint8List>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _StickerEditorSheet(
        cropUiSettings: _stickerCropUiSettings(),
        optimizeSticker: _readOptimizedJpegBytesFromCropped,
      ),
    );

    if (bytes == null || bytes.isEmpty || !mounted) {
      return;
    }

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final stickerId = 'custom-$stamp';
    final objectPath = '${session.user.id}/$stamp.jpg';
    var uploaded = false;

    try {
      await session.client.storage
          .from(SupabaseTables.whiteboardStickersBucket)
          .uploadBinary(
            objectPath,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              cacheControl: '3600',
            ),
          );
      uploaded = true;

      await session.client.from(SupabaseTables.sharedWhiteboardStickers).insert(
        <String, dynamic>{
          'id': stickerId,
          'storage_path': objectPath,
          'label': 'Sticker',
          'created_by': session.user.id,
        },
      );

      setState(() {
        _selectedTool = _WhiteboardTool.sticker;
        _selectedLayer = null;
      });
    } catch (error) {
      if (uploaded) {
        try {
          await session.client.storage
              .from(SupabaseTables.whiteboardStickersBucket)
              .remove(<String>[objectPath]);
        } catch (_) {}
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear el sticker: $error')),
      );
    }
  }

  Future<void> _confirmDeleteSticker(
    _WhiteboardSession session,
    _WhiteboardStickerDefinition sticker,
  ) async {
    if (!sticker.isCustom) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _WhiteboardStyle.creamLight,
          surfaceTintColor: Colors.transparent,
          title: const Text('Eliminar sticker'),
          content: const Text('Este sticker se quitara del selector.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const AppAssetIcon(
                AppIconAssets.eliminar,
                size: 20,
                fallback: Icon(Icons.delete_outline_rounded),
              ),
              label: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !mounted) {
      return;
    }

    try {
      await session.client
          .from(SupabaseTables.sharedWhiteboardStickers)
          .delete()
          .eq('id', sticker.key);
      final storagePath = sticker.storagePath;
      if (storagePath != null && storagePath.isNotEmpty) {
        try {
          await session.client.storage
              .from(SupabaseTables.whiteboardStickersBucket)
              .remove(<String>[storagePath]);
        } catch (_) {}
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar el sticker: $error')),
      );
    }
  }

  Future<void> _addPhoto(_WhiteboardSession session) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );
      if (picked == null) {
        return;
      }

      final bytes = await _readOptimizedJpegBytesFromPicked(picked);
      if (bytes.isEmpty) {
        return;
      }

      const extension = 'jpg';
      final objectPath =
          '${session.user.id}/whiteboard/${DateTime.now().millisecondsSinceEpoch}.$extension';

      await session.client.storage
          .from(SupabaseTables.calendarDayPhotosBucket)
          .uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(
              contentType: _contentTypeFromExtension(extension),
              cacheControl: '3600',
            ),
          );

      final previousPhotoPath = _photo?.photoPath;
      if (previousPhotoPath != null && previousPhotoPath.isNotEmpty) {
        _photosPendingDeletion.add(previousPhotoPath);
      }

      _recordUndoSnapshot();
      setState(() {
        _hasLocalPendingChanges = true;
        _photo = _WhiteboardPhoto(
          photoPath: objectPath,
          addedAt: DateTime.now().toUtc(),
        );
        _markLayerDirty(_photoLayerId);
      });
      _scheduleSave(session);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo subir la foto: $error')),
      );
    }
  }

  Future<void> _removePhoto(
    _WhiteboardSession session,
  ) async {
    final currentPhoto = _photo;
    if (currentPhoto == null) {
      return;
    }
    _recordUndoSnapshot();
    _photosPendingDeletion.add(currentPhoto.photoPath);
    setState(() {
      _hasLocalPendingChanges = true;
      _markLayerDeleted(_photoLayerId);
      _photo = null;
    });
    _scheduleSave(session);
  }

  Future<void> _deletePhotoFromStorage(
    _WhiteboardSession session,
    String photoPath,
  ) async {
    try {
      await session.client.storage
          .from(SupabaseTables.calendarDayPhotosBucket)
          .remove(<String>[photoPath]);
    } catch (_) {}
  }

  Future<Uint8List> _readOptimizedJpegBytesFromPicked(XFile picked) async {
    File? sourceTempFile;
    try {
      final sourceFile = picked.path.isNotEmpty
          ? File(picked.path)
          : await _writeTempImageFile(
              await picked.readAsBytes(),
              prefix: 'cp_whiteboard_pick',
              extension: 'jpg',
            );
      sourceTempFile = picked.path.isEmpty ? sourceFile : null;
      return _readOptimizedJpegBytesFromFile(sourceFile);
    } finally {
      if (sourceTempFile != null) {
        await _deleteTempFile(sourceTempFile);
      }
    }
  }

  Future<Uint8List> _readOptimizedJpegBytesFromBytes(
    Uint8List bytes, {
    required String prefix,
  }) async {
    final sourceFile = await _writeTempImageFile(
      bytes,
      prefix: prefix,
      extension: 'png',
    );
    try {
      return await _readOptimizedJpegBytesFromFile(sourceFile);
    } finally {
      await _deleteTempFile(sourceFile);
    }
  }

  Future<Uint8List> _readOptimizedJpegBytesFromFile(File sourceFile) async {
    File? optimizedFile;
    try {
      optimizedFile = await _imageOptimizationService.compressImage(sourceFile);
      return await optimizedFile.readAsBytes();
    } finally {
      if (optimizedFile != null && optimizedFile.path != sourceFile.path) {
        await _deleteTempFile(optimizedFile);
      }
    }
  }

  Future<File> _writeTempImageFile(
    Uint8List bytes, {
    required String prefix,
    required String extension,
  }) async {
    final tempFile = File(
      '${Directory.systemTemp.path}/${prefix}_${DateTime.now().microsecondsSinceEpoch}.$extension',
    );
    await tempFile.writeAsBytes(bytes, flush: true);
    return tempFile;
  }

  Future<void> _deleteTempFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<String?> _syncWidgetPreview(
    _WhiteboardSession session, {
    List<_Stroke>? strokes,
    _WhiteboardPhoto? photo,
    List<_WhiteboardText>? texts,
    List<_WhiteboardSticker>? stickers,
  }) async {
    final effectiveStrokes = strokes ?? _strokes;
    final effectivePhoto = photo ?? _photo;
    final effectiveTexts = texts ?? _texts;
    final effectiveStickers = stickers ?? _stickers;
    final latestUrl = effectivePhoto?.publicPhotoUrl(session.client);
    final boardPreviewBytes = await _renderWidgetBoardPreview(
      session: session,
      strokes: effectiveStrokes,
      photo: effectivePhoto,
      texts: effectiveTexts,
      stickers: effectiveStickers,
    );

    try {
      await WhiteboardWidgetService.sync(
        strokeCount: effectiveStrokes.length +
            effectiveTexts.length +
            effectiveStickers.length,
        photoCount: effectivePhoto == null ? 0 : 1,
        boardPreviewBytes: boardPreviewBytes,
        latestPhotoUrl: latestUrl,
      );
    } catch (_) {}

    try {
      return await _uploadWidgetPreview(
        session,
        previewBytes: boardPreviewBytes,
        isEmpty: effectiveStrokes.isEmpty &&
            effectiveTexts.isEmpty &&
            effectiveStickers.isEmpty &&
            effectivePhoto == null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> _uploadWidgetPreview(
    _WhiteboardSession session, {
    required Uint8List? previewBytes,
    required bool isEmpty,
  }) async {
    final objectPath = '${session.user.id}/$_widgetPreviewPath';
    if (isEmpty || previewBytes == null || previewBytes.isEmpty) {
      await _deletePhotoFromStorage(session, objectPath);
      return null;
    }

    final jpegBytes = await _readOptimizedJpegBytesFromBytes(
      previewBytes,
      prefix: 'cp_whiteboard_widget',
    );

    await session.client.storage
        .from(SupabaseTables.calendarDayPhotosBucket)
        .uploadBinary(
          objectPath,
          jpegBytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            cacheControl: '0',
            upsert: true,
          ),
        );

    final publicUrl = session.client.storage
        .from(SupabaseTables.calendarDayPhotosBucket)
        .getPublicUrl(objectPath);
    return '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, String> _whiteboardNotificationData({String? previewUrl}) {
    final layerCount = _strokes.length + _texts.length + _stickers.length;
    final photoCount = _photo == null ? 0 : 1;
    return <String, String>{
      WhiteboardWidgetService.emptyPayloadKey:
          (layerCount == 0 && photoCount == 0).toString(),
      WhiteboardWidgetService.layerCountPayloadKey: layerCount.toString(),
      WhiteboardWidgetService.photoCountPayloadKey: photoCount.toString(),
      if (previewUrl != null && previewUrl.isNotEmpty)
        WhiteboardWidgetService.previewUrlPayloadKey: previewUrl,
    };
  }

  Future<Uint8List?> _renderWidgetBoardPreview({
    required _WhiteboardSession session,
    required List<_Stroke> strokes,
    required _WhiteboardPhoto? photo,
    required List<_WhiteboardText> texts,
    required List<_WhiteboardSticker> stickers,
  }) async {
    if (strokes.isEmpty && texts.isEmpty && stickers.isEmpty && photo == null) {
      return null;
    }

    const pixelWidth = 920;
    const pixelHeight = 520;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(
        0,
        0,
        pixelWidth.toDouble(),
        pixelHeight.toDouble(),
      ),
    );

    final background = Paint()..color = AppColors.surface;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, pixelWidth.toDouble(), pixelHeight.toDouble()),
      background,
    );

    ui.Image? backgroundImage;
    ui.Codec? codec;
    try {
      final photoPath = photo?.photoPath;
      if (photoPath != null && photoPath.isNotEmpty) {
        final bytes = await session.client.storage
            .from(SupabaseTables.calendarDayPhotosBucket)
            .download(photoPath);
        if (bytes.isNotEmpty) {
          codec = await ui.instantiateImageCodec(bytes);
          final frame = await codec.getNextFrame();
          backgroundImage = frame.image;
          _paintCoverImage(
            canvas: canvas,
            image: backgroundImage,
            destination: Rect.fromLTWH(
              0,
              0,
              pixelWidth.toDouble(),
              pixelHeight.toDouble(),
            ),
          );
        }
      }
    } catch (_) {
      // If photo preview generation fails, keep going with strokes only.
    } finally {
      codec?.dispose();
    }

    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = (stroke.width * 1.7).clamp(2.5, 24.0).toDouble()
        ..style = PaintingStyle.stroke;

      if (stroke.points.length == 1) {
        final point = Offset(
          stroke.points.first.dx * pixelWidth,
          stroke.points.first.dy * pixelHeight,
        );
        canvas.drawCircle(point, paint.strokeWidth / 2, paint);
        continue;
      }

      final first = stroke.points.first;
      final path = Path()
        ..moveTo(first.dx * pixelWidth, first.dy * pixelHeight);

      for (final point in stroke.points.skip(1)) {
        path.lineTo(point.dx * pixelWidth, point.dy * pixelHeight);
      }

      canvas.drawPath(path, paint);
    }

    final previewSize = Size(pixelWidth.toDouble(), pixelHeight.toDouble());
    for (final sticker in stickers) {
      final stickerImage = await _loadStickerImage(session, sticker);
      if (stickerImage == null) {
        continue;
      }

      try {
        _paintStickerLayer(
          canvas: canvas,
          image: stickerImage,
          sticker: sticker,
          canvasSize: previewSize,
        );
      } finally {
        stickerImage.dispose();
      }
    }

    for (final text in texts) {
      _paintTextLayer(
        canvas: canvas,
        text: text,
        canvasSize: previewSize,
      );
    }

    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(pixelWidth, pixelHeight);
      try {
        final byteData = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        return byteData?.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      backgroundImage?.dispose();
      picture.dispose();
    }
  }

  void _paintCoverImage({
    required Canvas canvas,
    required ui.Image image,
    required Rect destination,
  }) {
    final srcWidth = image.width.toDouble();
    final srcHeight = image.height.toDouble();
    final dstWidth = destination.width;
    final dstHeight = destination.height;

    final srcAspect = srcWidth / srcHeight;
    final dstAspect = dstWidth / dstHeight;

    Rect sourceRect;
    if (srcAspect > dstAspect) {
      final fittedWidth = srcHeight * dstAspect;
      final left = (srcWidth - fittedWidth) / 2;
      sourceRect = Rect.fromLTWH(left, 0, fittedWidth, srcHeight);
    } else {
      final fittedHeight = srcWidth / dstAspect;
      final top = (srcHeight - fittedHeight) / 2;
      sourceRect = Rect.fromLTWH(0, top, srcWidth, fittedHeight);
    }

    canvas.drawImageRect(
      image,
      sourceRect,
      destination,
      Paint(),
    );
  }

  Future<ui.Image?> _loadStickerImage(
    _WhiteboardSession session,
    _WhiteboardSticker sticker,
  ) async {
    ui.Codec? codec;
    try {
      final bytes = sticker.isStoredImage
          ? await session.client.storage
              .from(SupabaseTables.whiteboardStickersBucket)
              .download(sticker.storagePath!)
          : (await rootBundle.load(sticker.imagePath)).buffer.asUint8List();
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    } finally {
      codec?.dispose();
    }
  }

  void _paintStickerLayer({
    required Canvas canvas,
    required ui.Image image,
    required _WhiteboardSticker sticker,
    required Size canvasSize,
  }) {
    final side = (_layerSide(sticker.size, canvasSize) * 1.18)
        .clamp(44.0, 210.0)
        .toDouble();
    final center = Offset(
      sticker.position.dx * canvasSize.width,
      sticker.position.dy * canvasSize.height,
    );
    final source = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final destination = Rect.fromCenter(
      center: Offset.zero,
      width: side,
      height: side,
    );

    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(sticker.rotation)
      ..drawImageRect(image, source, destination, Paint())
      ..restore();
  }

  void _paintTextLayer({
    required Canvas canvas,
    required _WhiteboardText text,
    required Size canvasSize,
  }) {
    final fontSize =
        _layerSide(text.size, canvasSize).clamp(18.0, 92.0).toDouble();
    final textPainter = TextPainter(
      text: TextSpan(
        text: text.body,
        style: GoogleFonts.dmSerifDisplay(
          color: text.color,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.04,
          shadows: const <Shadow>[
            Shadow(
              color: Color(0x55000000),
              offset: Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: ui.TextDirection.ltr,
    )..layout(maxWidth: canvasSize.width * 0.68);
    final center = Offset(
      text.position.dx * canvasSize.width,
      text.position.dy * canvasSize.height,
    );

    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(text.rotation);
    textPainter.paint(
      canvas,
      Offset(-textPainter.width / 2, -textPainter.height / 2),
    );
    canvas.restore();
  }

  double _layerSide(double normalizedSize, Size canvasSize) {
    final minSide = canvasSize.width < canvasSize.height
        ? canvasSize.width
        : canvasSize.height;
    return normalizedSize * minSide;
  }

  _WhiteboardPayload _readPayloadFromLayerRows(
    List<Map<String, dynamic>> rows,
  ) {
    final strokes = <_Stroke>[];
    final texts = <_WhiteboardText>[];
    final stickers = <_WhiteboardSticker>[];
    _WhiteboardPhoto? photo;

    for (final row in rows) {
      final layerType = (row['layer_type'] as String?)?.trim();
      final rowId = (row['id'] as String?)?.trim();
      final rawPayload = row['payload'];
      if (layerType == null || layerType.isEmpty || rawPayload is! Map) {
        continue;
      }

      final payload = Map<String, dynamic>.from(rawPayload);
      if (rowId != null && rowId.isNotEmpty) {
        payload.putIfAbsent('id', () => rowId);
      }

      switch (layerType) {
        case 'stroke':
          final stroke = _Stroke.fromMap(payload);
          if (stroke != null) {
            strokes.add(stroke);
          }
          break;
        case 'text':
          final text = _WhiteboardText.fromMap(payload);
          if (text != null) {
            texts.add(text);
          }
          break;
        case 'sticker':
          final sticker = _WhiteboardSticker.fromMap(payload);
          if (sticker != null) {
            stickers.add(sticker);
          }
          break;
        case 'photo':
          photo = _WhiteboardPhoto.fromMap(payload);
          break;
      }
    }

    strokes.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    texts.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    stickers.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return _WhiteboardPayload(
      strokes: strokes,
      photo: photo,
      texts: texts,
      stickers: stickers,
    );
  }

  List<_WhiteboardStickerDefinition> _readCustomStickerDefinitions(
    List<Map<String, dynamic>> rows,
  ) {
    final stickers = rows
        .map(_WhiteboardStickerDefinition.fromMap)
        .whereType<_WhiteboardStickerDefinition>()
        .toList()
      ..sort((a, b) => b.effectiveCreatedAt.compareTo(a.effectiveCreatedAt));
    return stickers;
  }

  String _contentTypeFromExtension(String extension) {
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
      case 'heif':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }

  void _syncLocalStateFromRemoteIfNeeded(
    _WhiteboardSession session,
    _WhiteboardPayload remotePayload,
  ) {
    if (_isInteracting || _hasLocalPendingChanges || _saving) {
      return;
    }

    final remoteHash = _hashFromPayload(
      strokes: remotePayload.strokes,
      photo: remotePayload.photo,
      texts: remotePayload.texts,
      stickers: remotePayload.stickers,
    );
    if (remoteHash == _appliedRemoteHash || remoteHash == _pendingRemoteHash) {
      return;
    }

    _pendingRemoteHash = remoteHash;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _strokes
          ..clear()
          ..addAll(remotePayload.strokes);
        _texts
          ..clear()
          ..addAll(remotePayload.texts);
        _stickers
          ..clear()
          ..addAll(remotePayload.stickers);
        _photo = remotePayload.photo;
        _selectedLayer = null;
        _dirtyLayerIds.clear();
        _deletedLayerIds.clear();
        _undoStack.clear();
        _redoStack.clear();
        _clearPending = false;
        _appliedRemoteHash = remoteHash;
        _pendingRemoteHash = null;
      });
      unawaited(
        _syncWidgetPreview(
          session,
          strokes: remotePayload.strokes,
          photo: remotePayload.photo,
          texts: remotePayload.texts,
          stickers: remotePayload.stickers,
        ).catchError((_) => null),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_WhiteboardSession?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _CenteredState(
            icon: Icons.sync_rounded,
            title: 'Conectando pizarra',
            message: 'Preparando sesion anonima...',
          );
        }

        if (snapshot.hasError) {
          return _CenteredState(
            icon: Icons.error_outline_rounded,
            title: 'Pizarra no disponible',
            message: '${snapshot.error}',
          );
        }

        final session = snapshot.data;
        if (session == null) {
          return const _CenteredState(
            icon: Icons.cloud_off_outlined,
            title: 'Supabase no configurado',
            message:
                'Arranca la app con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.',
          );
        }

        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: session.client
              .from(SupabaseTables.sharedWhiteboardStickers)
              .stream(primaryKey: <String>['id']).order('created_at'),
          builder: (context, stickerSnapshot) {
            if (stickerSnapshot.hasError) {
              return const _CenteredState(
                icon: Icons.table_rows_outlined,
                title: 'Falta preparar stickers',
                message:
                    'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
              );
            }

            final customStickers = _readCustomStickerDefinitions(
              stickerSnapshot.data ?? <Map<String, dynamic>>[],
            );
            final stickerChoices = <_WhiteboardStickerDefinition>[
              ..._WhiteboardPageState._stickerChoices,
              ...customStickers,
            ];

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: session.client
                  .from(SupabaseTables.sharedWhiteboardLayers)
                  .stream(primaryKey: <String>['id'])
                  .eq('board_id', _boardId)
                  .order('created_at'),
              builder: (context, boardSnapshot) {
                if (boardSnapshot.hasError) {
                  return const _CenteredState(
                    icon: Icons.table_rows_outlined,
                    title: 'Falta preparar la tabla',
                    message:
                        'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                  );
                }

                final rows = boardSnapshot.data ?? <Map<String, dynamic>>[];
                final remotePayload = _readPayloadFromLayerRows(rows);

                _syncLocalStateFromRemoteIfNeeded(session, remotePayload);
                final visibleStrokes = _hasLocalPendingChanges || _saving
                    ? _strokes
                    : (_strokes.isEmpty ? remotePayload.strokes : _strokes);
                final visiblePhoto = _hasLocalPendingChanges || _saving
                    ? _photo
                    : (_photo ?? remotePayload.photo);
                final visibleTexts = _hasLocalPendingChanges || _saving
                    ? _texts
                    : (_texts.isEmpty ? remotePayload.texts : _texts);
                final visibleStickers = _hasLocalPendingChanges || _saving
                    ? _stickers
                    : (_stickers.isEmpty ? remotePayload.stickers : _stickers);

                return _WhiteboardContent(
                  client: session.client,
                  strokes: visibleStrokes,
                  photo: visiblePhoto,
                  texts: visibleTexts,
                  stickers: visibleStickers,
                  selectedColor: _selectedColor,
                  strokeWidth: _strokeWidth,
                  selectedTool: _selectedTool,
                  selectedLayer: _selectedLayer,
                  selectedLayerSize: _selectedLayerSize(),
                  showTextComposer: _showTextComposer,
                  textController: _textController,
                  saving: _saving,
                  archiving: _archiving,
                  canUndo: _undoStack.isNotEmpty ||
                      visibleStrokes.isNotEmpty ||
                      visibleTexts.isNotEmpty ||
                      visibleStickers.isNotEmpty ||
                      visiblePhoto != null,
                  canRedo: _redoStack.isNotEmpty,
                  stickerChoices: stickerChoices,
                  onColorSelected: (color) =>
                      setState(() => _selectedColor = color),
                  onWidthChanged: (value) =>
                      setState(() => _strokeWidth = value),
                  onLayerSizeChanged: (value) =>
                      _changeSelectedLayerSize(session, value),
                  onLayerSizeChangeStart: _beginSelectedLayerResize,
                  onLayerSizeChangeEnd: () =>
                      _finishSelectedLayerResize(session),
                  onToolSelected: _setTool,
                  onBeginTextEntry: _beginTextEntry,
                  onSubmitText: () => _addText(session),
                  onCancelText: _cancelTextEntry,
                  onAddSticker: (sticker) => _addSticker(session, sticker),
                  onCreateSticker: () => _openStickerEditor(session),
                  onSelectLayer: _selectLayer,
                  onDeselectLayer: _deselectLayer,
                  onMoveLayer: (selection, delta) =>
                      _moveLayer(session, selection, delta),
                  onFinishLayerMove: () => _finishLayerMove(session),
                  onDeleteStickerChoice: (sticker) =>
                      _confirmDeleteSticker(session, sticker),
                  onRotateSelectedLeft: () =>
                      _rotateSelectedLayer(session, -0.18),
                  onRotateSelectedRight: () =>
                      _rotateSelectedLayer(session, 0.18),
                  onDeleteSelected: () => _deleteSelectedLayer(session),
                  onAddPhoto: () => _addPhoto(session),
                  onDeletePhoto: () => _removePhoto(session),
                  onPinWidget: _pinWidget,
                  onSaveArchive: () => _saveArchive(session),
                  onOpenArchive: () => _openArchive(session),
                  onUndo: () => _undo(session),
                  onRedo: () => _redo(session),
                  onClear: () => _clear(session),
                  onPanStart: _startStroke,
                  onPanUpdate: _appendPoint,
                  onPanEnd: (_) => _finishStroke(session),
                  onPanCancel: () => _finishStroke(session),
                  onCanvasSized: _setCanvasSize,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _WhiteboardUndoIntent extends Intent {
  const _WhiteboardUndoIntent();
}

class _WhiteboardRedoIntent extends Intent {
  const _WhiteboardRedoIntent();
}

class _WhiteboardContent extends StatelessWidget {
  const _WhiteboardContent({
    required this.client,
    required this.strokes,
    required this.photo,
    required this.texts,
    required this.stickers,
    required this.selectedColor,
    required this.strokeWidth,
    required this.selectedTool,
    required this.selectedLayer,
    required this.selectedLayerSize,
    required this.showTextComposer,
    required this.textController,
    required this.saving,
    required this.archiving,
    required this.canUndo,
    required this.canRedo,
    required this.stickerChoices,
    required this.onColorSelected,
    required this.onWidthChanged,
    required this.onLayerSizeChanged,
    required this.onLayerSizeChangeStart,
    required this.onLayerSizeChangeEnd,
    required this.onToolSelected,
    required this.onBeginTextEntry,
    required this.onSubmitText,
    required this.onCancelText,
    required this.onAddSticker,
    required this.onCreateSticker,
    required this.onSelectLayer,
    required this.onDeselectLayer,
    required this.onMoveLayer,
    required this.onFinishLayerMove,
    required this.onDeleteStickerChoice,
    required this.onRotateSelectedLeft,
    required this.onRotateSelectedRight,
    required this.onDeleteSelected,
    required this.onAddPhoto,
    required this.onDeletePhoto,
    required this.onPinWidget,
    required this.onSaveArchive,
    required this.onOpenArchive,
    required this.onUndo,
    required this.onRedo,
    required this.onClear,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onPanCancel,
    required this.onCanvasSized,
  });

  final SupabaseClient client;
  final List<_Stroke> strokes;
  final _WhiteboardPhoto? photo;
  final List<_WhiteboardText> texts;
  final List<_WhiteboardSticker> stickers;
  final Color selectedColor;
  final double strokeWidth;
  final _WhiteboardTool selectedTool;
  final _WhiteboardSelection? selectedLayer;
  final double selectedLayerSize;
  final bool showTextComposer;
  final TextEditingController textController;
  final bool saving;
  final bool archiving;
  final bool canUndo;
  final bool canRedo;
  final List<_WhiteboardStickerDefinition> stickerChoices;
  final ValueChanged<Color> onColorSelected;
  final ValueChanged<double> onWidthChanged;
  final ValueChanged<double> onLayerSizeChanged;
  final VoidCallback onLayerSizeChangeStart;
  final VoidCallback onLayerSizeChangeEnd;
  final ValueChanged<_WhiteboardTool> onToolSelected;
  final VoidCallback onBeginTextEntry;
  final VoidCallback onSubmitText;
  final VoidCallback onCancelText;
  final ValueChanged<_WhiteboardStickerDefinition> onAddSticker;
  final VoidCallback onCreateSticker;
  final ValueChanged<_WhiteboardSelection> onSelectLayer;
  final VoidCallback onDeselectLayer;
  final void Function(_WhiteboardSelection selection, Offset delta) onMoveLayer;
  final VoidCallback onFinishLayerMove;
  final ValueChanged<_WhiteboardStickerDefinition> onDeleteStickerChoice;
  final VoidCallback onRotateSelectedLeft;
  final VoidCallback onRotateSelectedRight;
  final VoidCallback onDeleteSelected;
  final VoidCallback onAddPhoto;
  final VoidCallback onDeletePhoto;
  final VoidCallback onPinWidget;
  final VoidCallback onSaveArchive;
  final VoidCallback onOpenArchive;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onClear;
  final GestureDragStartCallback onPanStart;
  final GestureDragUpdateCallback onPanUpdate;
  final GestureDragEndCallback onPanEnd;
  final VoidCallback onPanCancel;
  final ValueChanged<Size> onCanvasSized;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final totalLayers = strokes.length +
        texts.length +
        stickers.length +
        (photo == null ? 0 : 1);
    final statusLabel = saving
        ? 'Guardando cambios...'
        : totalLayers == 0
            ? 'Lienzo listo'
            : '$totalLayers capas sincronizadas';

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            _WhiteboardUndoIntent(),
        SingleActivator(LogicalKeyboardKey.keyY, control: true):
            _WhiteboardRedoIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _WhiteboardUndoIntent: CallbackAction<_WhiteboardUndoIntent>(
            onInvoke: (_) {
              if (canUndo) {
                onUndo();
              }
              return null;
            },
          ),
          _WhiteboardRedoIntent: CallbackAction<_WhiteboardRedoIntent>(
            onInvoke: (_) {
              if (canRedo) {
                onRedo();
              }
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: <Widget>[
              const _WhiteboardScreenBackground(),
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final controlsMaxHeight = constraints.maxHeight.isFinite
                        ? (constraints.maxHeight * .52)
                            .clamp(96.0, 360.0)
                            .toDouble()
                        : 360.0;

                    return Column(
                      children: <Widget>[
                        ConstrainedBox(
                          constraints:
                              BoxConstraints(maxHeight: controlsMaxHeight),
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _WhiteboardHeader(
                                  statusLabel: statusLabel,
                                  saving: saving,
                                  archiving: archiving,
                                  onPinWidget: onPinWidget,
                                  onSaveArchive: onSaveArchive,
                                  onOpenArchive: onOpenArchive,
                                  onAddPhoto: onAddPhoto,
                                ),
                                _WhiteboardToolbar(
                                  palette: _WhiteboardPageState._palette,
                                  selectedColor: selectedColor,
                                  strokeWidth: strokeWidth,
                                  selectedTool: selectedTool,
                                  selectedLayer: selectedLayer,
                                  selectedLayerSize: selectedLayerSize,
                                  canUndo: canUndo,
                                  canRedo: canRedo,
                                  onColorSelected: onColorSelected,
                                  onWidthChanged: onWidthChanged,
                                  onLayerSizeChanged: onLayerSizeChanged,
                                  onLayerSizeChangeStart:
                                      onLayerSizeChangeStart,
                                  onLayerSizeChangeEnd: onLayerSizeChangeEnd,
                                  onToolSelected: onToolSelected,
                                  onBeginTextEntry: onBeginTextEntry,
                                  onRotateSelectedLeft: onRotateSelectedLeft,
                                  onRotateSelectedRight: onRotateSelectedRight,
                                  onDeleteSelected: onDeleteSelected,
                                  onUndo: onUndo,
                                  onRedo: onRedo,
                                  onCreateSticker: onCreateSticker,
                                  onClear: onClear,
                                ),
                                if (selectedTool == _WhiteboardTool.sticker)
                                  _StickerShelf(
                                    client: client,
                                    stickers: stickerChoices,
                                    onStickerTap: onAddSticker,
                                    onStickerDelete: onDeleteStickerChoice,
                                  ),
                                if (showTextComposer)
                                  _TextComposer(
                                    controller: textController,
                                    selectedColor: selectedColor,
                                    onSubmit: onSubmitText,
                                    onCancel: onCancelText,
                                  ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    10,
                                    20,
                                    6,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      AppAssetIcon(
                                        selectedTool.assetIcon,
                                        size: 18,
                                        fallback: Icon(
                                          selectedTool.icon,
                                          size: 16,
                                          color: _WhiteboardStyle.copper,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _toolStatusLabel(
                                            selectedTool,
                                            selectedLayer,
                                            totalLayers,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: _WhiteboardStyle.ink
                                                .withValues(alpha: 0.72),
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (photo != null)
                                        IconButton(
                                          tooltip: 'Quitar foto base',
                                          onPressed: onDeletePhoto,
                                          icon: const AppAssetIcon(
                                            AppIconAssets.eliminar,
                                            size: 23,
                                            fallback: Icon(
                                              Icons.delete_outline_rounded,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: _WhiteboardStyle.copperGradient,
                                image: const DecorationImage(
                                  image: AssetImage(
                                    'assets/images/LeatherBackground.png',
                                  ),
                                  fit: BoxFit.cover,
                                  opacity: .68,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _WhiteboardStyle.gold
                                      .withValues(alpha: .42),
                                ),
                                boxShadow: _WhiteboardStyle.softShadow,
                              ),
                              child: Container(
                                margin: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: _WhiteboardStyle.creamLight,
                                  image: const DecorationImage(
                                    image: AssetImage(
                                        'assets/images/PaperTexture.png'),
                                    fit: BoxFit.cover,
                                    opacity: .38,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      final canvasSize = Size(
                                        constraints.maxWidth,
                                        constraints.maxHeight,
                                      );
                                      onCanvasSized(canvasSize);

                                      return Stack(
                                        fit: StackFit.expand,
                                        children: <Widget>[
                                          if (photo != null &&
                                              photo!.publicPhotoUrl(client) !=
                                                  null)
                                            Positioned.fill(
                                              child: Image.network(
                                                photo!.publicPhotoUrl(client)!,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    const SizedBox.shrink(),
                                              ),
                                            ),
                                          Positioned.fill(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: onDeselectLayer,
                                              onPanStart: onPanStart,
                                              onPanUpdate: onPanUpdate,
                                              onPanEnd: onPanEnd,
                                              onPanCancel: onPanCancel,
                                              child: CustomPaint(
                                                painter: _WhiteboardPainter(
                                                  strokes: strokes,
                                                ),
                                                child: const SizedBox.expand(),
                                              ),
                                            ),
                                          ),
                                          ...stickers.map(
                                            (sticker) => _StickerLayerWidget(
                                              client: client,
                                              sticker: sticker,
                                              canvasSize: canvasSize,
                                              isSelected: selectedLayer
                                                      ?.isSticker(sticker) ??
                                                  false,
                                              isEditable: selectedTool ==
                                                          _WhiteboardTool
                                                              .text ||
                                                      selectedTool ==
                                                          _WhiteboardTool
                                                              .sticker
                                                  ? true
                                                  : false,
                                              isInteractive: selectedTool !=
                                                  _WhiteboardTool.eraser,
                                              onSelect: () => onSelectLayer(
                                                _WhiteboardSelection(
                                                  type: _WhiteboardLayerType
                                                      .sticker,
                                                  id: sticker.id,
                                                ),
                                              ),
                                              onMove: (delta) => onMoveLayer(
                                                _WhiteboardSelection(
                                                  type: _WhiteboardLayerType
                                                      .sticker,
                                                  id: sticker.id,
                                                ),
                                                delta,
                                              ),
                                              onMoveEnd: onFinishLayerMove,
                                            ),
                                          ),
                                          ...texts.map(
                                            (text) => _TextLayerWidget(
                                              text: text,
                                              canvasSize: canvasSize,
                                              isSelected:
                                                  selectedLayer?.isText(text) ??
                                                      false,
                                              isEditable: selectedTool ==
                                                          _WhiteboardTool
                                                              .text ||
                                                      selectedTool ==
                                                          _WhiteboardTool
                                                              .sticker
                                                  ? true
                                                  : false,
                                              onSelect: () => onSelectLayer(
                                                _WhiteboardSelection(
                                                  type:
                                                      _WhiteboardLayerType.text,
                                                  id: text.id,
                                                ),
                                              ),
                                              onMove: (delta) => onMoveLayer(
                                                _WhiteboardSelection(
                                                  type:
                                                      _WhiteboardLayerType.text,
                                                  id: text.id,
                                                ),
                                                delta,
                                              ),
                                              onMoveEnd: onFinishLayerMove,
                                            ),
                                          ),
                                          if (totalLayers == 0)
                                            IgnorePointer(
                                              child: Center(
                                                child: Text(
                                                  'Pizarra',
                                                  style: GoogleFonts
                                                      .cormorantGaramond(
                                                    color: _WhiteboardStyle.ink
                                                        .withValues(
                                                            alpha: 0.25),
                                                    fontSize: 32,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _toolStatusLabel(
    _WhiteboardTool tool,
    _WhiteboardSelection? selection,
    int totalLayers,
  ) {
    if (selection != null) {
      return selection.type == _WhiteboardLayerType.text
          ? 'Texto seleccionado'
          : 'Sticker seleccionado';
    }
    if (totalLayers == 0) {
      return 'Sin capas';
    }
    return switch (tool) {
      _WhiteboardTool.draw => 'Pincel activo',
      _WhiteboardTool.eraser => 'Goma activa',
      _WhiteboardTool.text => 'Texto',
      _WhiteboardTool.sticker => 'Stickers',
    };
  }
}

class _WhiteboardArchivePage extends StatelessWidget {
  const _WhiteboardArchivePage({required this.client});

  final SupabaseClient client;

  Future<bool> _deleteArchive(
    BuildContext context,
    _WhiteboardArchive archive,
  ) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _WhiteboardStyle.creamLight,
          surfaceTintColor: Colors.transparent,
          title: const Text('Borrar pizarra guardada'),
          content: const Text('Esta pizarra se quitara del archivo.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const AppAssetIcon(
                AppIconAssets.eliminar,
                size: 20,
                fallback: Icon(Icons.delete_outline_rounded),
              ),
              label: const Text('Borrar'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !context.mounted) {
      return false;
    }

    try {
      await client
          .from(SupabaseTables.sharedWhiteboardArchives)
          .delete()
          .eq('id', archive.id);
      try {
        await client.storage
            .from(SupabaseTables.calendarDayPhotosBucket)
            .remove(<String>[archive.previewPath]);
      } catch (_) {}

      if (!context.mounted) {
        return true;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pizarra guardada eliminada.')),
      );
      return true;
    } catch (error) {
      if (!context.mounted) {
        return false;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo borrar: $error')),
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: <Widget>[
          const _WhiteboardScreenBackground(),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Guardadas',
                        style: GoogleFonts.cormorantGaramond(
                          color: _WhiteboardStyle.ink,
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          height: .94,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const _WhiteboardTitleDivider(),
                    ],
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: client
                        .from(SupabaseTables.sharedWhiteboardArchives)
                        .stream(primaryKey: <String>['id']).order('saved_at'),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const _CenteredState(
                          icon: Icons.table_rows_outlined,
                          title: 'Falta preparar el archivo',
                          message:
                              'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                        );
                      }

                      final archives = (snapshot.data ??
                              <Map<String, dynamic>>[])
                          .map(_WhiteboardArchive.fromMap)
                          .whereType<_WhiteboardArchive>()
                          .toList()
                        ..sort((a, b) => b.savedAt.compareTo(a.savedAt));

                      if (archives.isEmpty) {
                        return const _CenteredState(
                          icon: Icons.collections_bookmark_outlined,
                          assetIcon: AppIconAssets.dibujosGuardados,
                          title: 'Aun no hay pizarras guardadas',
                          message: 'Guarda la pizarra actual para verla aqui.',
                        );
                      }

                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 320,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: .86,
                        ),
                        itemCount: archives.length,
                        itemBuilder: (context, index) {
                          final archive = archives[index];
                          return _WhiteboardArchiveCard(
                            archive: archive,
                            previewUrl: archive.publicPreviewUrl(client),
                            onDelete: () {
                              unawaited(_deleteArchive(context, archive));
                            },
                            onTap: () {
                              Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (detailContext) =>
                                      _WhiteboardArchiveDetailPage(
                                    archive: archive,
                                    previewUrl:
                                        archive.publicPreviewUrl(client),
                                    onDelete: () async {
                                      final deleted = await _deleteArchive(
                                        detailContext,
                                        archive,
                                      );
                                      if (deleted && detailContext.mounted) {
                                        Navigator.of(detailContext).maybePop();
                                      }
                                    },
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhiteboardArchiveCard extends StatelessWidget {
  const _WhiteboardArchiveCard({
    required this.archive,
    required this.previewUrl,
    required this.onDelete,
    required this.onTap,
  });

  final _WhiteboardArchive archive;
  final String previewUrl;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateLabel =
        DateFormat('d MMM yyyy, HH:mm', 'es').format(archive.savedAt.toLocal());

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          color: _WhiteboardStyle.creamLight,
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .36,
          ),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _WhiteboardStyle.border),
          boxShadow: _WhiteboardStyle.softShadow,
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: _WhiteboardStyle.copperGradient,
                    image: const DecorationImage(
                      image: AssetImage('assets/images/LeatherBackground.png'),
                      fit: BoxFit.cover,
                      opacity: .62,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: ColoredBox(
                        color: _WhiteboardStyle.paperSoft,
                        child: Image.network(
                          previewUrl,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          dateLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: _WhiteboardStyle.ink,
                                    fontWeight: FontWeight.w900,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          archive.layerCount == 1
                              ? '1 capa guardada'
                              : '${archive.layerCount} capas guardadas',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color:
                                    _WhiteboardStyle.ink.withValues(alpha: .68),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _WhiteboardArchiveDeleteButton(onPressed: onDelete),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhiteboardArchiveDeleteButton extends StatelessWidget {
  const _WhiteboardArchiveDeleteButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _WhiteboardStyle.leatherDark.withValues(alpha: .95),
        borderRadius: BorderRadius.circular(8),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: _WhiteboardStyle.gold.withValues(alpha: .52)),
      ),
      child: IconButton(
        tooltip: 'Borrar guardada',
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
        icon: const AppAssetIcon(
          AppIconAssets.eliminar,
          size: 22,
          fallback: Icon(Icons.delete_outline_rounded),
        ),
      ),
    );
  }
}

class _WhiteboardArchiveDetailPage extends StatelessWidget {
  const _WhiteboardArchiveDetailPage({
    required this.archive,
    required this.previewUrl,
    required this.onDelete,
  });

  final _WhiteboardArchive archive;
  final String previewUrl;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('d MMMM yyyy, HH:mm', 'es')
        .format(archive.savedAt.toLocal());

    return Scaffold(
      body: Stack(
        children: <Widget>[
          const _WhiteboardScreenBackground(),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          dateLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: _WhiteboardStyle.ink,
                                    fontWeight: FontWeight.w900,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _WhiteboardLeatherIconButton(
                        tooltip: 'Borrar guardada',
                        icon: Icons.delete_outline_rounded,
                        assetIcon: AppIconAssets.eliminar,
                        onPressed: onDelete,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: _WhiteboardStyle.copperGradient,
                        image: const DecorationImage(
                          image:
                              AssetImage('assets/images/LeatherBackground.png'),
                          fit: BoxFit.cover,
                          opacity: .68,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _WhiteboardStyle.gold.withValues(alpha: .42),
                        ),
                        boxShadow: _WhiteboardStyle.softShadow,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: Image.network(
                            previewUrl,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: _WhiteboardStyle.paperSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhiteboardScreenBackground extends StatelessWidget {
  const _WhiteboardScreenBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/PaperTexture.png',
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation<double>(.68),
            errorBuilder: (_, __, ___) => const DecoratedBox(
              decoration: BoxDecoration(color: _WhiteboardStyle.paper),
            ),
          ),
        ),
        const CustomPaint(
          painter: _WhiteboardPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _WhiteboardPaperTexturePainter extends CustomPainter {
  const _WhiteboardPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x10A96E52);
    final linePaint = Paint()
      ..color = const Color(0x0EC9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 84; i++) {
      final dx = (i * 41.0) % size.width;
      final dy = (i * 83.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .62 : .36, speckPaint);
    }

    for (var i = 0; i < 11; i++) {
      final y = (size.height / 11) * i;
      canvas.drawLine(
        Offset(0, y + (i.isEven ? 2 : -1)),
        Offset(size.width, y + (i.isEven ? -1 : 2)),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WhiteboardHeader extends StatelessWidget {
  const _WhiteboardHeader({
    required this.statusLabel,
    required this.saving,
    required this.archiving,
    required this.onPinWidget,
    required this.onSaveArchive,
    required this.onOpenArchive,
    required this.onAddPhoto,
  });

  final String statusLabel;
  final bool saving;
  final bool archiving;
  final VoidCallback onPinWidget;
  final VoidCallback onSaveArchive;
  final VoidCallback onOpenArchive;
  final VoidCallback onAddPhoto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Pizarra',
                  style: GoogleFonts.cormorantGaramond(
                    color: _WhiteboardStyle.ink,
                    fontSize: 42,
                    fontWeight: FontWeight.w700,
                    height: .92,
                  ),
                ),
                const SizedBox(height: 7),
                const _WhiteboardTitleDivider(),
                const SizedBox(height: 5),
                Text(
                  statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: saving
                            ? _WhiteboardStyle.caramel
                            : _WhiteboardStyle.ink.withValues(alpha: .7),
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _WhiteboardLeatherIconButton(
                tooltip: 'Guardar pizarra',
                icon: archiving
                    ? Icons.hourglass_top_rounded
                    : Icons.download_rounded,
                assetIcon: archiving ? null : AppIconAssets.descargar,
                onPressed: archiving ? null : onSaveArchive,
              ),
              const SizedBox(width: 8),
              _WhiteboardLeatherIconButton(
                tooltip: 'Ver pizarras guardadas',
                icon: Icons.collections_bookmark_outlined,
                assetIcon: AppIconAssets.dibujosGuardados,
                onPressed: onOpenArchive,
              ),
              const SizedBox(width: 8),
              _WhiteboardLeatherIconButton(
                tooltip: 'Anclar widget',
                icon: Icons.widgets_outlined,
                assetIcon: AppIconAssets.anadirWidget,
                onPressed: onPinWidget,
              ),
              const SizedBox(width: 8),
              _WhiteboardLeatherIconButton(
                tooltip: 'Anadir foto',
                icon: Icons.add_photo_alternate_outlined,
                assetIcon: AppIconAssets.anadirImagen,
                onPressed: onAddPhoto,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhiteboardTitleDivider extends StatelessWidget {
  const _WhiteboardTitleDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const _WhiteboardDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _WhiteboardStyle.gold.withValues(alpha: .72),
            shape: BoxShape.circle,
          ),
        ),
        const _WhiteboardDividerLine(reversed: true),
      ],
    );
  }
}

class _WhiteboardDividerLine extends StatelessWidget {
  const _WhiteboardDividerLine({this.reversed = false});

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 92),
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: reversed
                ? <Color>[
                    _WhiteboardStyle.gold.withValues(alpha: .48),
                    _WhiteboardStyle.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _WhiteboardStyle.gold.withValues(alpha: 0),
                    _WhiteboardStyle.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _WhiteboardLeatherIconButton extends StatelessWidget {
  const _WhiteboardLeatherIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.assetIcon,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: _WhiteboardStyle.leatherDark,
        shape: BoxShape.circle,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: _WhiteboardStyle.gold.withValues(alpha: .42)),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        color: _WhiteboardStyle.paperSoft,
        disabledColor: _WhiteboardStyle.paperSoft.withValues(alpha: .42),
        icon: assetIcon == null
            ? Icon(icon, size: 21)
            : AppAssetIcon(
                assetIcon!,
                size: 24,
                opacity: onPressed == null ? .42 : 1,
                fallback: Icon(icon, size: 21),
              ),
      ),
    );
  }
}

class _WhiteboardToolbar extends StatelessWidget {
  const _WhiteboardToolbar({
    required this.palette,
    required this.selectedColor,
    required this.strokeWidth,
    required this.selectedTool,
    required this.selectedLayer,
    required this.selectedLayerSize,
    required this.canUndo,
    required this.canRedo,
    required this.onColorSelected,
    required this.onWidthChanged,
    required this.onLayerSizeChanged,
    required this.onLayerSizeChangeStart,
    required this.onLayerSizeChangeEnd,
    required this.onToolSelected,
    required this.onBeginTextEntry,
    required this.onRotateSelectedLeft,
    required this.onRotateSelectedRight,
    required this.onDeleteSelected,
    required this.onUndo,
    required this.onRedo,
    required this.onCreateSticker,
    required this.onClear,
  });

  final List<Color> palette;
  final Color selectedColor;
  final double strokeWidth;
  final _WhiteboardTool selectedTool;
  final _WhiteboardSelection? selectedLayer;
  final double selectedLayerSize;
  final bool canUndo;
  final bool canRedo;
  final ValueChanged<Color> onColorSelected;
  final ValueChanged<double> onWidthChanged;
  final ValueChanged<double> onLayerSizeChanged;
  final VoidCallback onLayerSizeChangeStart;
  final VoidCallback onLayerSizeChangeEnd;
  final ValueChanged<_WhiteboardTool> onToolSelected;
  final VoidCallback onBeginTextEntry;
  final VoidCallback onRotateSelectedLeft;
  final VoidCallback onRotateSelectedRight;
  final VoidCallback onDeleteSelected;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onCreateSticker;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 118,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: BoxDecoration(
        color: _WhiteboardStyle.creamLight,
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .38,
        ),
        border: Border.all(color: _WhiteboardStyle.border),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 9,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                _ToolButton(
                  tool: _WhiteboardTool.draw,
                  selectedTool: selectedTool,
                  onPressed: () => onToolSelected(_WhiteboardTool.draw),
                ),
                _ToolButton(
                  tool: _WhiteboardTool.eraser,
                  selectedTool: selectedTool,
                  onPressed: () => onToolSelected(_WhiteboardTool.eraser),
                ),
                _ToolButton(
                  tool: _WhiteboardTool.text,
                  selectedTool: selectedTool,
                  onPressed: onBeginTextEntry,
                ),
                _ToolButton(
                  tool: _WhiteboardTool.sticker,
                  selectedTool: selectedTool,
                  onPressed: () => onToolSelected(_WhiteboardTool.sticker),
                ),
                const SizedBox(width: 8),
                _ToolbarIconButton(
                  tooltip: 'Deshacer',
                  icon: Icons.undo_rounded,
                  assetIcon: AppIconAssets.ctrlX,
                  onPressed: canUndo ? onUndo : null,
                ),
                _ToolbarIconButton(
                  tooltip: 'Rehacer',
                  icon: Icons.redo_rounded,
                  assetIcon: AppIconAssets.ctrlY,
                  onPressed: canRedo ? onRedo : null,
                ),
                _ToolbarIconButton(
                  tooltip: 'Borrar todo',
                  icon: Icons.delete_sweep_outlined,
                  assetIcon: AppIconAssets.eliminar,
                  onPressed: canUndo ? onClear : null,
                ),
                _ToolbarIconButton(
                  tooltip: 'Crear sticker',
                  icon: Icons.add_reaction_outlined,
                  assetIcon: AppIconAssets.crearSticker,
                  onPressed: onCreateSticker,
                ),
                if (selectedLayer != null) ...<Widget>[
                  const SizedBox(width: 8),
                  _ToolbarIconButton(
                    tooltip: 'Girar izquierda',
                    icon: Icons.rotate_left_rounded,
                    onPressed: onRotateSelectedLeft,
                  ),
                  _ToolbarIconButton(
                    tooltip: 'Girar derecha',
                    icon: Icons.rotate_right_rounded,
                    onPressed: onRotateSelectedRight,
                  ),
                  _ToolbarIconButton(
                    tooltip: 'Eliminar capa',
                    icon: Icons.backspace_outlined,
                    assetIcon: AppIconAssets.eliminar,
                    onPressed: onDeleteSelected,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: palette.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final color = palette[index];
                      return Center(
                        child: _ColorDot(
                          color: color,
                          isSelected: color == selectedColor,
                          onTap: () => onColorSelected(color),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 128,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        selectedLayer == null
                            ? Icons.line_weight_rounded
                            : Icons.open_in_full_rounded,
                        size: 18,
                        color: _WhiteboardStyle.ink.withValues(alpha: 0.65),
                      ),
                      Expanded(
                        child: Slider(
                          value: selectedLayer == null
                              ? strokeWidth
                              : selectedLayerSize,
                          min: selectedLayer == null ? 2 : 0.08,
                          max: selectedLayer == null ? 16 : 0.42,
                          divisions: selectedLayer == null ? 7 : 17,
                          onChangeStart: selectedLayer == null
                              ? null
                              : (_) => onLayerSizeChangeStart(),
                          onChangeEnd: selectedLayer == null
                              ? null
                              : (_) => onLayerSizeChangeEnd(),
                          onChanged: selectedLayer == null
                              ? onWidthChanged
                              : onLayerSizeChanged,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tool,
    required this.selectedTool,
    required this.onPressed,
  });

  final _WhiteboardTool tool;
  final _WhiteboardTool selectedTool;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isSelected = tool == selectedTool;

    return Tooltip(
      message: tool.tooltip,
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            onPressed: onPressed,
            padding: EdgeInsets.zero,
            icon: Opacity(
              opacity: isSelected ? 1 : .72,
              child: AppAssetIcon(
                tool.assetIcon,
                size: isSelected ? 30 : 26,
                fallback: Icon(
                  tool.icon,
                  color: _WhiteboardStyle.leatherDark,
                  size: isSelected ? 24 : 21,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.assetIcon,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          color: _WhiteboardStyle.leatherDark,
          disabledColor: AppColors.textMuted,
          icon: assetIcon == null
              ? Icon(icon, size: 21)
              : AppAssetIcon(
                  assetIcon!,
                  size: 27,
                  opacity: onPressed == null ? .42 : 1,
                  fallback: Icon(icon, size: 21),
                ),
        ),
      ),
    );
  }
}

class _StickerShelf extends StatelessWidget {
  const _StickerShelf({
    required this.client,
    required this.stickers,
    required this.onStickerTap,
    required this.onStickerDelete,
  });

  final SupabaseClient client;
  final List<_WhiteboardStickerDefinition> stickers;
  final ValueChanged<_WhiteboardStickerDefinition> onStickerTap;
  final ValueChanged<_WhiteboardStickerDefinition> onStickerDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 94,
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _WhiteboardStyle.cream,
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .34,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _WhiteboardStyle.border),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final sticker = stickers[index];
          return Tooltip(
            message: sticker.label,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onStickerTap(sticker),
              onLongPress:
                  sticker.isCustom ? () => onStickerDelete(sticker) : null,
              child: Container(
                width: 72,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: _WhiteboardStyle.creamLight,
                  image: const DecorationImage(
                    image: AssetImage('assets/images/PaperTexture.png'),
                    fit: BoxFit.cover,
                    opacity: .28,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    _StickerDefinitionImage(
                      client: client,
                      sticker: sticker,
                    ),
                    if (sticker.isCustom)
                      Align(
                        alignment: Alignment.topRight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _WhiteboardStyle.leatherDark
                                .withValues(alpha: .88),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: AppAssetIcon(
                              AppIconAssets.eliminar,
                              size: 13,
                              fallback: Icon(
                                Icons.delete_outline_rounded,
                                size: 13,
                                color: _WhiteboardStyle.paperSoft,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemCount: stickers.length,
      ),
    );
  }
}

class _StickerDefinitionImage extends StatelessWidget {
  const _StickerDefinitionImage({
    required this.client,
    required this.sticker,
  });

  final SupabaseClient client;
  final _WhiteboardStickerDefinition sticker;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(
      Icons.auto_awesome_rounded,
      color: _WhiteboardStyle.copper,
    );

    final imageUrl = sticker.publicImageUrl(client);
    if (imageUrl != null) {
      return Image.network(
        imageUrl,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    return Image.asset(
      sticker.imagePath,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

class _StickerEditorSheet extends StatefulWidget {
  const _StickerEditorSheet({
    required this.cropUiSettings,
    required this.optimizeSticker,
  });

  final List<PlatformUiSettings> cropUiSettings;
  final Future<Uint8List> Function(CroppedFile cropped) optimizeSticker;

  @override
  State<_StickerEditorSheet> createState() => _StickerEditorSheetState();
}

class _StickerEditorSheetState extends State<_StickerEditorSheet> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _bytes;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _pickImage();
      }
    });
  }

  Future<void> _pickImage() async {
    setState(() => _picking = true);
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
        maxWidth: 1800,
      );
      if (picked == null) {
        return;
      }

      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        maxWidth: 1400,
        maxHeight: 1400,
        compressQuality: 92,
        compressFormat: ImageCompressFormat.jpg,
        uiSettings: widget.cropUiSettings,
      );
      if (cropped == null) {
        return;
      }

      final bytes = await widget.optimizeSticker(cropped);
      if (!mounted) {
        return;
      }
      setState(() => _bytes = bytes);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo preparar el sticker: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * .82;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 720, maxHeight: maxHeight),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _WhiteboardStyle.paperSoft,
              image: const DecorationImage(
                image: AssetImage('assets/images/PaperTexture.png'),
                fit: BoxFit.cover,
                opacity: .34,
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _WhiteboardStyle.border),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Crear sticker',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: _WhiteboardStyle.ink,
                                  fontWeight: FontWeight.w900,
                                ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _WhiteboardStyle.cream,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _WhiteboardStyle.border),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: _bytes == null
                            ? Center(
                                child: _picking
                                    ? const CircularProgressIndicator()
                                    : Icon(
                                        Icons.add_reaction_outlined,
                                        size: 52,
                                        color: _WhiteboardStyle.copper
                                            .withValues(alpha: .76),
                                      ),
                              )
                            : Image.memory(
                                _bytes!,
                                fit: BoxFit.contain,
                                width: double.infinity,
                                height: double.infinity,
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    TextButton.icon(
                      onPressed: _picking ? null : _pickImage,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(_bytes == null ? 'Elegir' : 'Cambiar'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _bytes == null || _picking
                          ? null
                          : () => Navigator.of(context).pop(_bytes),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Usar sticker'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TextComposer extends StatelessWidget {
  const _TextComposer({
    required this.controller,
    required this.selectedColor,
    required this.onSubmit,
    required this.onCancel,
  });

  final TextEditingController controller;
  final Color selectedColor;
  final VoidCallback onSubmit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
      decoration: BoxDecoration(
        color: _WhiteboardStyle.cream,
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .34,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _WhiteboardStyle.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Container(
            width: 18,
            height: 18,
            margin: const EdgeInsets.only(bottom: 13),
            decoration: BoxDecoration(
              color: selectedColor,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              minLines: 1,
              maxLines: 3,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(160),
              ],
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSubmit(),
              decoration: const InputDecoration(
                hintText: 'Escribe texto para la pizarra',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Cancelar texto',
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded),
          ),
          IconButton.filled(
            tooltip: 'Anadir texto',
            onPressed: onSubmit,
            icon: const Icon(Icons.check_rounded),
          ),
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? AppColors.textPrimary : AppColors.border,
            width: isSelected ? 3 : 1,
          ),
        ),
        child: Center(
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _StickerLayerWidget extends StatelessWidget {
  const _StickerLayerWidget({
    required this.client,
    required this.sticker,
    required this.canvasSize,
    required this.isSelected,
    required this.isEditable,
    required this.isInteractive,
    required this.onSelect,
    required this.onMove,
    required this.onMoveEnd,
  });

  final SupabaseClient client;
  final _WhiteboardSticker sticker;
  final Size canvasSize;
  final bool isSelected;
  final bool isEditable;
  final bool isInteractive;
  final VoidCallback onSelect;
  final ValueChanged<Offset> onMove;
  final VoidCallback onMoveEnd;

  @override
  Widget build(BuildContext context) {
    final side = (_layerSideForCanvas(sticker.size, canvasSize) * 1.18)
        .clamp(44.0, 190.0)
        .toDouble();
    final maxLeft = canvasSize.width <= side ? 0.0 : canvasSize.width - side;
    final maxTop = canvasSize.height <= side ? 0.0 : canvasSize.height - side;
    final left = (sticker.position.dx * canvasSize.width - side / 2)
        .clamp(0.0, maxLeft)
        .toDouble();
    final top = (sticker.position.dy * canvasSize.height - side / 2)
        .clamp(0.0, maxTop)
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      width: side,
      height: side,
      child: IgnorePointer(
        ignoring: !isInteractive,
        child: GestureDetector(
          onTap: onSelect,
          onPanStart: isEditable ? (_) => onSelect() : null,
          onPanUpdate: isEditable ? (details) => onMove(details.delta) : null,
          onPanEnd: isEditable ? (_) => onMoveEnd() : null,
          onPanCancel: isEditable ? onMoveEnd : null,
          child: Transform.rotate(
            angle: sticker.rotation,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      isSelected ? _WhiteboardStyle.copper : Colors.transparent,
                  width: 2,
                ),
              ),
              child: _StickerImage(
                client: client,
                sticker: sticker,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StickerImage extends StatelessWidget {
  const _StickerImage({
    required this.client,
    required this.sticker,
  });

  final SupabaseClient client;
  final _WhiteboardSticker sticker;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(
      Icons.auto_awesome_rounded,
      color: _WhiteboardStyle.copper,
    );

    final imageUrl = sticker.publicImageUrl(client);
    if (imageUrl != null) {
      return Image.network(
        imageUrl,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    return Image.asset(
      sticker.imagePath,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

class _TextLayerWidget extends StatelessWidget {
  const _TextLayerWidget({
    required this.text,
    required this.canvasSize,
    required this.isSelected,
    required this.isEditable,
    required this.onSelect,
    required this.onMove,
    required this.onMoveEnd,
  });

  final _WhiteboardText text;
  final Size canvasSize;
  final bool isSelected;
  final bool isEditable;
  final VoidCallback onSelect;
  final ValueChanged<Offset> onMove;
  final VoidCallback onMoveEnd;

  @override
  Widget build(BuildContext context) {
    final width = (canvasSize.width * 0.68).clamp(120.0, 320.0).toDouble();
    final fontSize =
        _layerSideForCanvas(text.size, canvasSize).clamp(18.0, 72.0).toDouble();
    final maxLeft = canvasSize.width <= width ? 0.0 : canvasSize.width - width;
    final maxTop = canvasSize.height <= fontSize * 2
        ? 0.0
        : canvasSize.height - fontSize * 2;
    final left = (text.position.dx * canvasSize.width - width / 2)
        .clamp(0.0, maxLeft)
        .toDouble();
    final top = (text.position.dy * canvasSize.height - fontSize)
        .clamp(0.0, maxTop)
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      width: width,
      child: IgnorePointer(
        ignoring: !isEditable,
        child: GestureDetector(
          onTap: onSelect,
          onPanStart: (_) => onSelect(),
          onPanUpdate: (details) => onMove(details.delta),
          onPanEnd: (_) => onMoveEnd(),
          onPanCancel: onMoveEnd,
          child: Transform.rotate(
            angle: text.rotation,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? _WhiteboardStyle.creamLight.withValues(alpha: 0.22)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      isSelected ? _WhiteboardStyle.copper : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Text(
                text.body,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSerifDisplay(
                  color: text.color,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  height: 1.04,
                  shadows: const <Shadow>[
                    Shadow(
                      color: Color(0x55000000),
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WhiteboardPainter extends CustomPainter {
  const _WhiteboardPainter({required this.strokes});

  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke.width
        ..style = PaintingStyle.stroke;

      if (stroke.points.length == 1) {
        final point = Offset(
          stroke.points.first.dx * size.width,
          stroke.points.first.dy * size.height,
        );
        canvas.drawCircle(point, stroke.width / 2, paint);
        continue;
      }

      final first = stroke.points.first;
      final path = Path()
        ..moveTo(first.dx * size.width, first.dy * size.height);

      for (final point in stroke.points.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WhiteboardPainter oldDelegate) {
    return true;
  }
}

class _WhiteboardArchive {
  const _WhiteboardArchive({
    required this.id,
    required this.previewPath,
    required this.savedAt,
    required this.layerCount,
  });

  final String id;
  final String previewPath;
  final DateTime savedAt;
  final int layerCount;

  String publicPreviewUrl(SupabaseClient client) {
    return client.storage
        .from(SupabaseTables.calendarDayPhotosBucket)
        .getPublicUrl(previewPath);
  }

  static _WhiteboardArchive? fromMap(Map<String, dynamic> map) {
    final id = (map['id'] as String?)?.trim() ?? '';
    final previewPath = (map['preview_path'] as String?)?.trim() ?? '';
    final savedAt = DateTime.tryParse((map['saved_at'] as String?) ?? '');
    final layerCountRaw = map['layer_count'];
    if (id.isEmpty || previewPath.isEmpty || savedAt == null) {
      return null;
    }

    return _WhiteboardArchive(
      id: id,
      previewPath: previewPath,
      savedAt: savedAt,
      layerCount: layerCountRaw is num ? layerCountRaw.toInt() : 0,
    );
  }
}

class _WhiteboardHistorySnapshot {
  const _WhiteboardHistorySnapshot({
    required this.strokes,
    required this.photo,
    required this.texts,
    required this.stickers,
    required this.hash,
  });

  final List<_Stroke> strokes;
  final _WhiteboardPhoto? photo;
  final List<_WhiteboardText> texts;
  final List<_WhiteboardSticker> stickers;
  final String hash;
}

class _WhiteboardPayload {
  const _WhiteboardPayload({
    required this.strokes,
    required this.photo,
    required this.texts,
    required this.stickers,
  });

  final List<_Stroke> strokes;
  final _WhiteboardPhoto? photo;
  final List<_WhiteboardText> texts;
  final List<_WhiteboardSticker> stickers;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'strokes': strokes.map((stroke) => stroke.toMap()).toList(),
      'photo': photo?.toMap(),
      'texts': texts.map((text) => text.toMap()).toList(),
      'stickers': stickers.map((sticker) => sticker.toMap()).toList(),
    };
  }
}

class _WhiteboardPhoto {
  const _WhiteboardPhoto({
    required this.photoPath,
    required this.addedAt,
  });

  final String photoPath;
  final DateTime addedAt;

  String? publicPhotoUrl(SupabaseClient client) {
    if (photoPath.isEmpty) {
      return null;
    }
    return client.storage
        .from(SupabaseTables.calendarDayPhotosBucket)
        .getPublicUrl(photoPath);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'path': photoPath,
      'added_at': addedAt.toUtc().toIso8601String(),
    };
  }

  static _WhiteboardPhoto? fromMap(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final map = Map<String, dynamic>.from(raw);
    final path = (map['path'] as String?)?.trim() ?? '';
    final addedAtRaw = map['added_at'] as String?;
    final parsedDate = DateTime.tryParse(addedAtRaw ?? '');
    if (path.isEmpty || parsedDate == null) {
      return null;
    }

    return _WhiteboardPhoto(
      photoPath: path,
      addedAt: parsedDate,
    );
  }
}

class _WhiteboardText {
  const _WhiteboardText({
    required this.id,
    required this.body,
    required this.color,
    required this.position,
    required this.size,
    required this.rotation,
    required this.createdAt,
  });

  final String id;
  final String body;
  final Color color;
  final Offset position;
  final double size;
  final double rotation;
  final DateTime createdAt;

  _WhiteboardText copyWith({
    String? body,
    Color? color,
    Offset? position,
    double? size,
    double? rotation,
  }) {
    return _WhiteboardText(
      id: id,
      body: body ?? this.body,
      color: color ?? this.color,
      position: position ?? this.position,
      size: size ?? this.size,
      rotation: rotation ?? this.rotation,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'body': body,
      'color': color.toARGB32(),
      'position': _offsetToMap(position),
      'size': size,
      'rotation': rotation,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  static _WhiteboardText? fromMap(Object? raw) {
    if (raw is! Map) {
      return null;
    }

    final map = Map<String, dynamic>.from(raw);
    final id = (map['id'] as String?)?.trim() ?? '';
    final body = (map['body'] as String?)?.trim() ?? '';
    final position = _offsetFromMap(map['position']);
    final color = _colorFromRaw(map['color']) ?? AppColors.textPrimary;
    final sizeValue = map['size'];
    final rotationValue = map['rotation'];
    if (id.isEmpty || body.isEmpty || position == null) {
      return null;
    }

    return _WhiteboardText(
      id: id,
      body: body,
      color: color,
      position: position,
      size: sizeValue is num
          ? sizeValue.toDouble().clamp(0.05, 0.55).toDouble()
          : 0.09,
      rotation: rotationValue is num ? rotationValue.toDouble() : 0,
      createdAt: _dateFromRaw(map['created_at']),
    );
  }
}

class _WhiteboardSticker {
  const _WhiteboardSticker({
    required this.id,
    required this.key,
    required this.imagePath,
    required this.storagePath,
    required this.position,
    required this.size,
    required this.rotation,
    required this.createdAt,
  });

  final String id;
  final String key;
  final String imagePath;
  final String? storagePath;
  final Offset position;
  final double size;
  final double rotation;
  final DateTime createdAt;

  bool get isStoredImage => storagePath != null && storagePath!.isNotEmpty;

  String? publicImageUrl(SupabaseClient client) {
    final path = storagePath;
    if (path == null || path.isEmpty) {
      return null;
    }
    return client.storage
        .from(SupabaseTables.whiteboardStickersBucket)
        .getPublicUrl(path);
  }

  _WhiteboardSticker copyWith({
    Offset? position,
    double? size,
    double? rotation,
  }) {
    return _WhiteboardSticker(
      id: id,
      key: key,
      imagePath: imagePath,
      storagePath: storagePath,
      position: position ?? this.position,
      size: size ?? this.size,
      rotation: rotation ?? this.rotation,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'key': key,
      'image_path': imagePath,
      if (storagePath != null && storagePath!.isNotEmpty)
        'storage_path': storagePath,
      'position': _offsetToMap(position),
      'size': size,
      'rotation': rotation,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  static _WhiteboardSticker? fromMap(Object? raw) {
    if (raw is! Map) {
      return null;
    }

    final map = Map<String, dynamic>.from(raw);
    final id = (map['id'] as String?)?.trim() ?? '';
    final key = (map['key'] as String?)?.trim() ?? '';
    final imagePath = (map['image_path'] as String?)?.trim() ?? '';
    final storagePath = (map['storage_path'] as String?)?.trim() ?? '';
    final position = _offsetFromMap(map['position']);
    final sizeValue = map['size'];
    final rotationValue = map['rotation'];
    if (id.isEmpty ||
        (imagePath.isEmpty && storagePath.isEmpty) ||
        position == null) {
      return null;
    }

    return _WhiteboardSticker(
      id: id,
      key: key.isEmpty ? id : key,
      imagePath: imagePath,
      storagePath: storagePath.isEmpty ? null : storagePath,
      position: position,
      size: sizeValue is num
          ? sizeValue.toDouble().clamp(0.08, 0.55).toDouble()
          : 0.25,
      rotation: rotationValue is num ? rotationValue.toDouble() : 0,
      createdAt: _dateFromRaw(map['created_at']),
    );
  }
}

class _WhiteboardStickerDefinition {
  const _WhiteboardStickerDefinition({
    required this.key,
    required this.imagePath,
    required this.label,
    this.storagePath,
    this.createdAt,
  });

  final String key;
  final String imagePath;
  final String label;
  final String? storagePath;
  final DateTime? createdAt;

  bool get isCustom => storagePath != null && storagePath!.isNotEmpty;

  DateTime get effectiveCreatedAt =>
      createdAt ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  String? publicImageUrl(SupabaseClient client) {
    final path = storagePath;
    if (path == null || path.isEmpty) {
      return null;
    }
    return client.storage
        .from(SupabaseTables.whiteboardStickersBucket)
        .getPublicUrl(path);
  }

  static _WhiteboardStickerDefinition? fromMap(Map<String, dynamic> map) {
    final id = (map['id'] as String?)?.trim() ?? '';
    final storagePath = (map['storage_path'] as String?)?.trim() ?? '';
    final label = (map['label'] as String?)?.trim() ?? '';
    if (id.isEmpty || storagePath.isEmpty) {
      return null;
    }

    return _WhiteboardStickerDefinition(
      key: id,
      imagePath: '',
      storagePath: storagePath,
      label: label.isEmpty ? 'Sticker' : label,
      createdAt: _dateFromRaw(map['created_at']),
    );
  }
}

class _Stroke {
  const _Stroke({
    required this.id,
    required this.points,
    required this.color,
    required this.width,
    required this.createdAt,
  });

  final String id;
  final List<Offset> points;
  final Color color;
  final double width;
  final DateTime createdAt;

  _Stroke copyWith({
    String? id,
    List<Offset>? points,
  }) {
    return _Stroke(
      id: id ?? this.id,
      points: points ?? this.points,
      color: color,
      width: width,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'color': color.toARGB32(),
      'width': width,
      'created_at': createdAt.toUtc().toIso8601String(),
      'points': points
          .map((point) => <String, dynamic>{
                'x': point.dx,
                'y': point.dy,
              })
          .toList(),
    };
  }

  static _Stroke? fromMap(Object? raw) {
    if (raw is! Map) {
      return null;
    }

    final map = Map<String, dynamic>.from(raw);
    final id = (map['id'] as String?)?.trim();
    final colorValue = map['color'];
    final widthValue = map['width'];
    final rawPoints = map['points'];

    final color = _colorFromRaw(colorValue);
    if (color == null || widthValue is! num || rawPoints is! List) {
      return null;
    }

    final points = <Offset>[];
    for (final rawPoint in rawPoints) {
      if (rawPoint is! Map) {
        continue;
      }
      final pointMap = Map<String, dynamic>.from(rawPoint);
      final x = pointMap['x'];
      final y = pointMap['y'];
      if (x is! num || y is! num) {
        continue;
      }
      points.add(
        Offset(
          x.toDouble().clamp(0.0, 1.0),
          y.toDouble().clamp(0.0, 1.0),
        ),
      );
    }

    if (points.isEmpty) {
      return null;
    }

    return _Stroke(
      id: id == null || id.isEmpty
          ? 'legacy-stroke-${DateTime.now().microsecondsSinceEpoch}'
          : id,
      points: points,
      color: color,
      width: widthValue.toDouble().clamp(1.0, 20.0),
      createdAt: _dateFromRaw(map['created_at']),
    );
  }
}

class _CenteredState extends StatelessWidget {
  const _CenteredState({
    required this.icon,
    required this.title,
    required this.message,
    this.assetIcon,
  });

  final IconData icon;
  final String? assetIcon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (assetIcon == null)
              Icon(icon, size: 42, color: AppColors.accentMint)
            else
              AppAssetIcon(
                assetIcon!,
                size: 42,
                fallback: Icon(icon, size: 42, color: AppColors.accentMint),
              ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            if (message.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WhiteboardSession {
  const _WhiteboardSession({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;
}
