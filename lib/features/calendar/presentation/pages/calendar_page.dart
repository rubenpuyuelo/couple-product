import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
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
import '../../data/calendar_storage_paths.dart';
import '../widgets/calendar_private_image.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../../../shared/presentation/widgets/plan_location_picker.dart';
import 'calendar_album_page.dart';
import 'calendar_recap_page.dart';

class _CalendarPalette {
  const _CalendarPalette._();

  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const background = paper;
  static const border = Color(0xFFE5D4B8);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const textPrimary = Color(0xFF2E211B);
  static const textSecondary = Color(0xFF8A7B70);
}

const Object _copySentinel = Object();

class _CalendarPickerTheme extends StatelessWidget {
  const _CalendarPickerTheme({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: _CalendarPalette.caramel,
          onPrimary: Colors.white,
          secondary: _CalendarPalette.gold,
          surface: _CalendarPalette.paper,
          onSurface: _CalendarPalette.textPrimary,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: _CalendarPalette.leather,
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  static final DateTime _firstAvailableMonth = DateTime(2025, 12);
  static const _weekdayLabels = <String>['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  final CalendarStoragePaths _storagePaths = CalendarStoragePaths();

  late final Future<_CalendarSession?> _sessionFuture;
  final ImagePicker _imagePicker = ImagePicker();
  final ImageOptimizationService _imageOptimizationService =
      const ImageOptimizationService();
  late DateTime _visibleMonth;
  DateTime? _selectedDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
    _visibleMonth = _normalizeMonth(DateTime.now());
    if (_visibleMonth.isBefore(_firstAvailableMonth)) {
      _visibleMonth = _firstAvailableMonth;
    }
  }

  DateTime _normalizeMonth(DateTime value) {
    return DateTime(value.year, value.month);
  }

  DateTime _shiftMonth(DateTime value, int amount) {
    return DateTime(value.year, value.month + amount);
  }

  bool get _canGoPreviousMonth => _visibleMonth.isAfter(_firstAvailableMonth);

  bool get _canGoNextMonth => true;

  void _goToPreviousMonth() {
    if (!_canGoPreviousMonth) {
      return;
    }
    setState(() => _visibleMonth = _shiftMonth(_visibleMonth, -1));
  }

  void _goToNextMonth() {
    setState(() => _visibleMonth = _shiftMonth(_visibleMonth, 1));
  }

  Future<_CalendarSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    final rawCoupleId = await client.rpc('current_couple_id');
    if (rawCoupleId is! String || rawCoupleId.trim().isEmpty) {
      throw StateError('Calendar requires an active couple.');
    }
    return _CalendarSession(
      client: client,
      user: user,
      coupleId: rawCoupleId.trim(),
    );
  }

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  String _formatDateKey(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  bool _isSameMonth(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month;
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String _monthTitle(DateTime month) {
    final label = DateFormat('MMMM yyyy', 'es').format(month);
    if (label.isEmpty) {
      return '';
    }
    return '${label[0].toUpperCase()}${label.substring(1)}';
  }

  List<_CalendarEvent> _dedupeAutoEvents(List<_CalendarEvent> events) {
    final autoEventsBySource = <String, _CalendarEvent>{};
    final regularEventsById = <String, _CalendarEvent>{};

    for (final event in events) {
      if (!event.isAutoSynced) {
        final key = event.id.isEmpty
            ? '${event.userId}-${event.title}-${event.startDate.toIso8601String()}'
            : event.id;
        regularEventsById[key] = event;
        continue;
      }

      final sourceKey = event.sourceKey!;
      final previous = autoEventsBySource[sourceKey];
      if (previous == null || event.updatedAt.isAfter(previous.updatedAt)) {
        autoEventsBySource[sourceKey] = event;
      }
    }

    return <_CalendarEvent>[
      ...regularEventsById.values,
      ...autoEventsBySource.values,
    ];
  }

  List<PlatformUiSettings> _cropUiSettings() {
    return <PlatformUiSettings>[
      AndroidUiSettings(
        toolbarTitle: 'Ajustar encuadre',
        toolbarColor: AppColors.surface,
        toolbarWidgetColor: AppColors.textPrimary,
        backgroundColor: AppColors.background,
        activeControlsWidgetColor: _CalendarPalette.caramel,
        initAspectRatio: CropAspectRatioPreset.original,
        lockAspectRatio: false,
      ),
      IOSUiSettings(
        title: 'Ajustar encuadre',
        aspectRatioLockEnabled: false,
      ),
    ];
  }

  Future<void> _openAlbum() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CalendarAlbumPage(),
      ),
    );
  }

  Future<void> _openRecapPicker(
    _CalendarSession session, {
    required List<Map<String, dynamic>> memoryRows,
    required List<Map<String, dynamic>> eventRows,
  }) async {
    final scope = await showModalBottomSheet<CalendarRecapScope>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _RecapScopeSheet(visibleMonth: _visibleMonth);
      },
    );

    if (scope == null || !mounted) {
      return;
    }

    final interactionRows = await _fetchInteractionRows(session);
    final eventPhotoRows = await _fetchEventPhotoRows(session);
    if (!mounted) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CalendarRecapPage(
          client: session.client,
          visibleMonth: _visibleMonth,
          scope: scope,
          memoryRows: memoryRows,
          eventRows: eventRows,
          interactionRows: interactionRows,
          eventPhotoRows: eventPhotoRows,
        ),
      ),
    );
  }

  Future<void> _openEventSheet(
    _CalendarSession session, {
    DateTime? initialDate,
    _CalendarEvent? initialEvent,
    List<PlanSavedLocation> savedLocations = const <PlanSavedLocation>[],
  }) async {
    final result = await showModalBottomSheet<_EventDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _CreateEventSheet(
          initialDate: initialDate ?? DateTime.now(),
          initialEvent: initialEvent,
          savedLocations: savedLocations,
          firstDate: _firstAvailableMonth,
          lastDate: DateTime(DateTime.now().year + 10, 12, 31),
        );
      },
    );

    if (result == null) {
      return;
    }

    final title = result.title.trim();
    final location = result.location.trim();
    final description = result.description.trim();

    if (title.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El titulo es obligatorio.')),
      );
      return;
    }

    if (location.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El lugar es obligatorio.')),
      );
      return;
    }

    await _createEvent(
      session,
      title: title,
      description: description,
      location: location,
      eventTime: result.eventTime,
      startDate: result.startDate,
      endDate: result.endDate,
      mapSelection: result.mapSelection,
    );
  }

  Future<void> _openEventDetails(
    _CalendarSession session,
    _CalendarEvent event,
    List<PlanSavedLocation> savedLocations,
  ) async {
    unawaited(
      _incrementCalendarInteraction(
        session,
        targetType: 'plan_detail',
        targetId: event.id,
      ),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CalendarEventDetailPage(
          session: session,
          event: event,
          savedLocations: savedLocations,
        ),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchInteractionRows(
    _CalendarSession session,
  ) async {
    try {
      final rows = await session.client
          .from(SupabaseTables.calendarInteractions)
          .select('target_type,target_id,interaction_count');
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  Future<List<Map<String, dynamic>>> _fetchEventPhotoRows(
    _CalendarSession session,
  ) async {
    try {
      final rows = await session.client
          .from(SupabaseTables.calendarEventPhotos)
          .select('event_id,photo_bucket_id,photo_path,photo_date,created_at');
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  Future<void> _incrementCalendarInteraction(
    _CalendarSession session, {
    required String targetType,
    required String targetId,
  }) async {
    final cleanTargetId = targetId.trim();
    if (cleanTargetId.isEmpty) {
      return;
    }

    try {
      final existing = await session.client
          .from(SupabaseTables.calendarInteractions)
          .select('id,interaction_count')
          .eq('user_id', session.user.id)
          .eq('target_type', targetType)
          .eq('target_id', cleanTargetId)
          .maybeSingle();
      final existingId = existing?['id'] as String?;
      final currentCount = _intOrZero(existing?['interaction_count']);
      if (existingId == null || existingId.isEmpty) {
        await session.client.from(SupabaseTables.calendarInteractions).insert(
          <String, dynamic>{
            'user_id': session.user.id,
            'target_type': targetType,
            'target_id': cleanTargetId,
            'interaction_count': 1,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
        );
      } else {
        await session.client.from(SupabaseTables.calendarInteractions).update(
          <String, dynamic>{
            'interaction_count': currentCount + 1,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
        ).eq('id', existingId);
      }
    } catch (_) {
      // Interaction ranking is optional until the Supabase migration is applied.
    }
  }

  Future<void> _createEvent(
    _CalendarSession session, {
    required String title,
    required String description,
    required String location,
    required TimeOfDay eventTime,
    required DateTime startDate,
    required DateTime endDate,
    required PlanMapSelection? mapSelection,
  }) async {
    setState(() => _saving = true);

    try {
      final payload = <String, dynamic>{
        'user_id': session.user.id,
        'title': title,
        'notes': description.isEmpty ? null : description,
        'event_time': _formatEventTimeKey(eventTime),
        'location': location.isEmpty ? null : location,
        'latitude': mapSelection?.latitude,
        'longitude': mapSelection?.longitude,
        'event_date': _formatDateKey(startDate),
        'end_date': _formatDateKey(endDate),
      };

      try {
        await session.client
            .from(SupabaseTables.calendarEvents)
            .insert(payload);
      } catch (error) {
        final errorText = error.toString().toLowerCase();
        final missingEndDateColumn = errorText.contains('end_date');
        final missingEventTimeColumn = errorText.contains('event_time');
        final missingLocationColumn = errorText.contains('location');
        final missingLatitudeColumn = errorText.contains('latitude');
        final missingLongitudeColumn = errorText.contains('longitude');
        if (!missingEndDateColumn &&
            !missingEventTimeColumn &&
            !missingLocationColumn &&
            !missingLatitudeColumn &&
            !missingLongitudeColumn) {
          rethrow;
        }

        if (!_isSameCalendarDay(startDate, endDate)) {
          throw Exception(
            'Ejecuta supabase/schema.sql en Supabase para activar eventos de varios dias.',
          );
        }

        final fallbackPayload = Map<String, dynamic>.from(payload);
        if (missingEndDateColumn) {
          fallbackPayload.remove('end_date');
        }
        if (missingEventTimeColumn || missingLocationColumn) {
          fallbackPayload
            ..remove('event_time')
            ..remove('location');
          fallbackPayload['notes'] = _legacyEventNotes(
            timeLabel: _formatEventTimeKey(eventTime),
            location: location,
            description: description,
          );
        }
        if (missingLatitudeColumn || missingLongitudeColumn) {
          fallbackPayload
            ..remove('latitude')
            ..remove('longitude');
        }

        await session.client
            .from(SupabaseTables.calendarEvents)
            .insert(fallbackPayload);
      }

      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.planCreated,
        title: 'Nuevo plan',
        body: '$title · ${DateFormat('d MMM', 'es').format(startDate)}',
        route: AppRoutes.calendar,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _deleteEvent(
    _CalendarSession session,
    _CalendarEvent event,
  ) async {
    try {
      await session.client.from(SupabaseTables.calendarEvents).delete().eq(
            'id',
            event.id,
          );
      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.planDeleted,
        title: 'Plan borrado',
        body: event.title,
        route: AppRoutes.calendar,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo borrar: $error')),
      );
    }
  }

  Future<void> _openDayEditor(
    _CalendarSession session, {
    required DateTime date,
    required _CalendarMemory? userMemory,
    bool reframeOnOpen = false,
    bool pickOnOpen = false,
  }) async {
    final result = await showModalBottomSheet<_DayEditorResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        Uint8List? pickedBytes;
        String? pickedExtension;
        var removingCurrentPhoto = false;
        var pickingImage = false;
        var autoActionScheduled = false;

        final currentPhotoPath = userMemory?.photoPath;
        final currentPhotoBucket = userMemory?.photoBucketId;
        final hasCurrentPhoto =
            currentPhotoPath != null && currentPhotoPath.isNotEmpty;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pickImage() async {
              setSheetState(() => pickingImage = true);
              try {
                final pickedFile = await _imagePicker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 84,
                  maxWidth: 1800,
                );
                if (pickedFile == null) {
                  return;
                }

                final croppedFile = await ImageCropper().cropImage(
                  sourcePath: pickedFile.path,
                  maxWidth: 2000,
                  maxHeight: 2000,
                  compressQuality: 88,
                  compressFormat: ImageCompressFormat.jpg,
                  uiSettings: _cropUiSettings(),
                );

                if (croppedFile == null) {
                  return;
                }

                final bytes = await _readOptimizedJpegBytes(croppedFile);
                if (!sheetContext.mounted) {
                  return;
                }

                setSheetState(() {
                  pickedBytes = bytes;
                  pickedExtension = 'jpg';
                  removingCurrentPhoto = false;
                });
              } catch (error) {
                if (!sheetContext.mounted) {
                  return;
                }
                ScaffoldMessenger.of(sheetContext).showSnackBar(
                  SnackBar(
                      content: Text('No se pudo recortar la foto: $error')),
                );
              } finally {
                if (sheetContext.mounted) {
                  setSheetState(() => pickingImage = false);
                }
              }
            }

            Future<void> recropCurrentPhoto() async {
              if (currentPhotoPath == null || currentPhotoPath.isEmpty) {
                return;
              }

              setSheetState(() => pickingImage = true);
              File? tempFile;
              try {
                final downloadedBytes = await session.client.storage
                    .from(SupabaseTables.calendarDayPhotosBucket)
                    .download(currentPhotoPath);
                if (downloadedBytes.isEmpty) {
                  return;
                }

                final extension = _pickExtension(currentPhotoPath);
                tempFile = File(
                  '${Directory.systemTemp.path}/om_reframe_${DateTime.now().millisecondsSinceEpoch}.$extension',
                );
                await tempFile.writeAsBytes(downloadedBytes, flush: true);

                final croppedFile = await ImageCropper().cropImage(
                  sourcePath: tempFile.path,
                  maxWidth: 2000,
                  maxHeight: 2000,
                  compressQuality: 88,
                  compressFormat: ImageCompressFormat.jpg,
                  uiSettings: _cropUiSettings(),
                );
                if (croppedFile == null) {
                  return;
                }

                final bytes = await _readOptimizedJpegBytes(croppedFile);
                if (!sheetContext.mounted) {
                  return;
                }

                setSheetState(() {
                  pickedBytes = bytes;
                  pickedExtension = 'jpg';
                  removingCurrentPhoto = false;
                });
              } catch (error) {
                if (!sheetContext.mounted) {
                  return;
                }
                ScaffoldMessenger.of(sheetContext).showSnackBar(
                  SnackBar(content: Text('No se pudo reencuadrar: $error')),
                );
              } finally {
                if (tempFile != null && await tempFile.exists()) {
                  try {
                    await tempFile.delete();
                  } catch (_) {}
                }

                if (sheetContext.mounted) {
                  setSheetState(() => pickingImage = false);
                }
              }
            }

            final showingCurrentPhoto =
                hasCurrentPhoto && !removingCurrentPhoto;
            final showingNewPhoto = pickedBytes != null;
            final canSave =
                showingNewPhoto || (hasCurrentPhoto && removingCurrentPhoto);

            Future<void> confirmDeleteCurrentPhoto() async {
              if (!showingCurrentPhoto || pickingImage) {
                return;
              }
              final shouldDelete = await _confirmPhotoDeletion(
                sheetContext,
                title: 'Eliminar foto',
                message: 'Esta foto se quitara del calendario.',
              );
              if (!shouldDelete || !sheetContext.mounted) {
                return;
              }
              setSheetState(() {
                pickedBytes = null;
                pickedExtension = null;
                removingCurrentPhoto = true;
              });
            }

            Widget preview;
            if (showingNewPhoto) {
              preview = Image.memory(
                pickedBytes!,
                fit: BoxFit.cover,
                width: double.infinity,
              );
            } else if (showingCurrentPhoto) {
              preview = CalendarPrivateImage(
                client: session.client,
                bucketId: currentPhotoBucket ??
                    SupabaseTables.calendarDayPhotosBucket,
                objectPath: currentPhotoPath,
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (_, __, ___) => _PhotoPlaceholder(
                  label: 'No se pudo cargar la foto',
                ),
              );
            } else {
              preview = const _PhotoPlaceholder(
                label: 'Aun no hay foto para este dia',
              );
            }

            if (!autoActionScheduled && !pickingImage) {
              autoActionScheduled = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!sheetContext.mounted) {
                  return;
                }

                if (reframeOnOpen && showingCurrentPhoto && !showingNewPhoto) {
                  recropCurrentPhoto();
                } else if (pickOnOpen &&
                    !showingCurrentPhoto &&
                    !showingNewPhoto) {
                  pickImage();
                }
              });
            }

            final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
            final maxHeight = MediaQuery.sizeOf(sheetContext).height * .86;

            return Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(maxWidth: 760, maxHeight: maxHeight),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _CalendarPalette.paper,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _CalendarPalette.border,
                        width: 1.2,
                      ),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x59000000),
                          blurRadius: 20,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: Image.asset(
                              'assets/images/PaperTexture.png',
                              fit: BoxFit.cover,
                              opacity: const AlwaysStoppedAnimation<double>(.5),
                              errorBuilder: (_, __, ___) =>
                                  const _CalendarScreenBackground(),
                            ),
                          ),
                          SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Center(
                                  child: Container(
                                    width: 42,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: _CalendarPalette.border,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  DateFormat('EEEE d MMMM yyyy', 'es')
                                      .format(date),
                                  style: GoogleFonts.cormorantGaramond(
                                    color: _CalendarPalette.textPrimary,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                GestureDetector(
                                  onLongPress: (showingCurrentPhoto &&
                                          !showingNewPhoto &&
                                          !pickingImage)
                                      ? confirmDeleteCurrentPhoto
                                      : null,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      height: 170,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: _CalendarPalette.paperSoft,
                                        border: Border.all(
                                          color: _CalendarPalette.border,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: preview,
                                    ),
                                  ),
                                ),
                                if (showingCurrentPhoto &&
                                    !showingNewPhoto) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Mantener pulsada la foto para eliminarla.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: _CalendarPalette.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed:
                                            pickingImage ? null : pickImage,
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              _CalendarPalette.caramel,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 46),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        icon: pickingImage
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const AppAssetIcon(
                                                AppIconAssets.anadirImagen,
                                                size: 22,
                                                fallback: Icon(
                                                  Icons.photo_library_outlined,
                                                ),
                                              ),
                                        label: Text(
                                          hasCurrentPhoto || showingNewPhoto
                                              ? 'Cambiar foto'
                                              : 'Subir foto',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            Navigator.of(sheetContext).pop(),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              _CalendarPalette.leather,
                                          side: const BorderSide(
                                            color: _CalendarPalette.border,
                                          ),
                                          minimumSize: const Size(0, 44),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        child: const Text('Cancelar'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: canSave
                                            ? () =>
                                                Navigator.of(sheetContext).pop(
                                                  _DayEditorResult(
                                                    photoBytes: pickedBytes,
                                                    fileExtension:
                                                        pickedExtension,
                                                    removeCurrentPhoto:
                                                        removingCurrentPhoto,
                                                  ),
                                                )
                                            : null,
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              _CalendarPalette.caramel,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 44),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        child: const Text('Guardar'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null || !result.hasChanges) {
      return;
    }

    await _saveDayPhoto(
      session,
      date: date,
      existingMemory: userMemory,
      result: result,
    );
  }

  Future<void> _saveDayPhoto(
    _CalendarSession session, {
    required DateTime date,
    required _CalendarMemory? existingMemory,
    required _DayEditorResult result,
  }) async {
    setState(() => _saving = true);

    String? uploadedPath;
    String? createdMemoryId;
    try {
      final dateKey = _formatDateKey(date);
      var nextPhotoPath = existingMemory?.photoPath;
      var nextPhotoBucketId = existingMemory?.photoBucketId;

      if (result.removeCurrentPhoto) {
        nextPhotoPath = null;
        nextPhotoBucketId = null;
      }

      if (result.hasNewPhoto) {
        final memoryId = existingMemory?.id ??
            await _createEmptyDayMemory(
              session,
              dateKey: dateKey,
            );
        if (existingMemory == null) {
          createdMemoryId = memoryId;
        }
        final reference = _storagePaths.dayPhoto(
          coupleId: session.coupleId,
          memoryId: memoryId,
          extension: result.fileExtension ?? 'jpg',
        );
        await session.client.storage.from(reference.bucketId).uploadBinary(
              reference.objectPath,
              result.photoBytes!,
              fileOptions: FileOptions(
                contentType: _contentTypeFromExtension(
                  CalendarStoragePaths.normalizeExtension(
                    result.fileExtension ?? 'jpg',
                  ),
                ),
                cacheControl: '3600',
              ),
            );
        uploadedPath = reference.objectPath;
        nextPhotoPath = reference.objectPath;
        nextPhotoBucketId = reference.bucketId;
      }

      if (nextPhotoPath == null || nextPhotoPath.isEmpty) {
        final previousPhoto = existingMemory?.photoPath;
        if (previousPhoto != null && previousPhoto.isNotEmpty) {
          await _deletePhotoFromStorage(session, previousPhoto);
        }
        final existingId = existingMemory?.id;
        if (existingId != null && existingId.isNotEmpty) {
          await session.client
              .from(SupabaseTables.calendarDayMemories)
              .delete()
              .eq('id', existingId);
        } else {
          await session.client
              .from(SupabaseTables.calendarDayMemories)
              .delete()
              .eq('user_id', session.user.id)
              .eq('memory_date', dateKey);
        }
      } else {
        final existingId = existingMemory?.id;
        if (existingId != null && existingId.isNotEmpty) {
          await session.client.from(SupabaseTables.calendarDayMemories).update(
            <String, dynamic>{
              'photo_bucket_id': nextPhotoBucketId,
              'photo_path': nextPhotoPath,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ).eq('id', existingId);
        } else {
          await session.client.from(SupabaseTables.calendarDayMemories).update(
            <String, dynamic>{
              'photo_bucket_id': nextPhotoBucketId,
              'photo_path': nextPhotoPath,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ).eq('id', createdMemoryId!);
        }
      }

      final previousPhoto = existingMemory?.photoPath;
      if (previousPhoto != null &&
          previousPhoto.isNotEmpty &&
          previousPhoto != nextPhotoPath &&
          nextPhotoPath != null &&
          nextPhotoPath.isNotEmpty) {
        await _deletePhotoFromStorage(session, previousPhoto);
      }
      if (result.hasNewPhoto) {
        await PushNotificationService.instance.notifyPartner(
          kind: PartnerNotificationKind.photoUploaded,
          title: 'Foto nueva',
          body:
              'Hay una foto nueva del ${DateFormat('d MMM', 'es').format(date)}',
          route: AppRoutes.calendar,
        );
      }
    } catch (error) {
      if (uploadedPath != null) {
        await _deletePhotoFromStorage(session, uploadedPath);
      }
      if (createdMemoryId != null) {
        await _deleteEmptyDayMemory(session, createdMemoryId);
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<String> _createEmptyDayMemory(
    _CalendarSession session, {
    required String dateKey,
  }) async {
    final rows = await session.client
        .from(SupabaseTables.calendarDayMemories)
        .insert(
          <String, dynamic>{
            'user_id': session.user.id,
            'memory_date': dateKey,
            'photo_bucket_id': null,
            'photo_path': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
        )
        .select('id')
        .limit(1);
    final firstRow = rows.first;
    return firstRow['id'] as String;
  }

  Future<void> _deleteEmptyDayMemory(
    _CalendarSession session,
    String memoryId,
  ) async {
    try {
      await session.client
          .from(SupabaseTables.calendarDayMemories)
          .delete()
          .eq('id', memoryId);
    } catch (_) {}
  }

  Future<void> _deletePhotoFromStorage(
    _CalendarSession session,
    String photoPath,
  ) async {
    try {
      await session.client.storage
          .from(SupabaseTables.calendarDayPhotosBucket)
          .remove(<String>[photoPath]);
    } catch (_) {}
  }

  Future<Uint8List> _readOptimizedJpegBytes(CroppedFile croppedFile) async {
    File? sourceFile;
    File? sourceTempFile;
    File? optimizedFile;

    try {
      sourceFile = croppedFile.path.isNotEmpty
          ? File(croppedFile.path)
          : await _writeTempCroppedFile(croppedFile);
      sourceTempFile = croppedFile.path.isEmpty ? sourceFile : null;

      optimizedFile = await _imageOptimizationService.compressImage(sourceFile);
      return await optimizedFile.readAsBytes();
    } finally {
      if (optimizedFile != null && optimizedFile.path != sourceFile?.path) {
        try {
          if (await optimizedFile.exists()) {
            await optimizedFile.delete();
          }
        } catch (_) {}
      }

      if (sourceTempFile != null) {
        try {
          if (await sourceTempFile.exists()) {
            await sourceTempFile.delete();
          }
        } catch (_) {}
      }
    }
  }

  Future<File> _writeTempCroppedFile(CroppedFile croppedFile) async {
    final tempFile = File(
      '${Directory.systemTemp.path}/om_crop_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await tempFile.writeAsBytes(await croppedFile.readAsBytes(), flush: true);
    return tempFile;
  }

  String _pickExtension(String source) {
    final dotIndex = source.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex >= source.length - 1) {
      return 'jpg';
    }
    return _normalizeExtension(source.substring(dotIndex + 1));
  }

  String _normalizeExtension(String rawExtension) {
    final extension = rawExtension.toLowerCase();
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'jpg';
      case 'png':
      case 'webp':
      case 'heic':
      case 'heif':
        return extension;
      default:
        return 'jpg';
    }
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_CalendarSession?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SharedLoadingState(
            title: 'Conectando calendario',
            message: 'Preparando vuestros recuerdos...',
            icon: Icons.calendar_month_rounded,
            accentColor: _CalendarPalette.caramel,
          );
        }

        if (snapshot.hasError) {
          return _CenteredState(
            icon: Icons.error_outline_rounded,
            title: 'Calendario no disponible',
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
              .from(SupabaseTables.calendarDayMemories)
              .stream(primaryKey: <String>['id']).order('memory_date'),
          builder: (context, calendarSnapshot) {
            if (calendarSnapshot.hasError) {
              return const _CenteredState(
                icon: Icons.table_rows_outlined,
                title: 'Falta preparar la tabla',
                message:
                    'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
              );
            }

            if (!calendarSnapshot.hasData) {
              return const SharedLoadingState(
                title: 'Cargando calendario',
                message: 'Revisando fotos y momentos del mes...',
                icon: Icons.photo_library_rounded,
                accentColor: _CalendarPalette.caramel,
              );
            }

            final memoryRows = calendarSnapshot.data!;
            final allMemories = memoryRows
                .map((row) => _CalendarMemory.fromMap(row, _parseDate))
                .where((memory) => memory.memoryDate != null)
                .toList();

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: session.client
                  .from(SupabaseTables.calendarEvents)
                  .stream(primaryKey: <String>['id'])
                  .order('event_date')
                  .order('created_at'),
              builder: (context, eventsSnapshot) {
                if (eventsSnapshot.hasError) {
                  return const _CenteredState(
                    icon: Icons.table_rows_outlined,
                    title: 'Falta preparar la tabla',
                    message:
                        'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                  );
                }

                if (!eventsSnapshot.hasData) {
                  return const SharedLoadingState(
                    title: 'Cargando eventos',
                    message: 'Preparando vuestros planes...',
                    icon: Icons.event_note_rounded,
                    accentColor: _CalendarPalette.caramel,
                  );
                }

                final eventRows = eventsSnapshot.data!;
                final allEvents = _dedupeAutoEvents(
                  eventRows
                      .map((row) => _CalendarEvent.fromMap(row, _parseDate))
                      .where((event) => event.eventDate != null)
                      .toList(),
                );

                final firstDay =
                    DateTime(_visibleMonth.year, _visibleMonth.month, 1);
                final lastDay =
                    DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0);
                final daysInMonth = lastDay.day;
                final monthMemories = allMemories
                    .where((memory) =>
                        _isSameMonth(memory.memoryDate!, _visibleMonth))
                    .toList();
                final monthEvents = allEvents
                    .where((event) =>
                        !event.startDate.isAfter(lastDay) &&
                        !event.effectiveEndDate.isBefore(firstDay))
                    .toList()
                  ..sort((a, b) {
                    final dateCompare = a.startDate.compareTo(b.startDate);
                    if (dateCompare != 0) {
                      return dateCompare;
                    }
                    return a.createdAt.compareTo(b.createdAt);
                  });
                final savedLocations = _savedLocationsFromEvents(allEvents);

                final memoriesByDay = <int, List<_CalendarMemory>>{};
                for (final memory in monthMemories) {
                  final day = memory.memoryDate!.day;
                  (memoriesByDay[day] ??= <_CalendarMemory>[]).add(memory);
                }

                final eventsByDay = <int, List<_CalendarEvent>>{};
                for (final event in monthEvents) {
                  var cursor = event.startDate.isBefore(firstDay)
                      ? firstDay
                      : event.startDate;
                  final lastEventDate = event.effectiveEndDate.isAfter(lastDay)
                      ? lastDay
                      : event.effectiveEndDate;

                  while (!cursor.isAfter(lastEventDate)) {
                    final day = cursor.day;
                    (eventsByDay[day] ??= <_CalendarEvent>[]).add(event);
                    cursor = cursor.add(const Duration(days: 1));
                  }
                }

                final monthPhotoMemories = monthMemories
                    .where((memory) => memory.hasPhoto)
                    .toList()
                  ..sort((a, b) => b.memoryDate!.compareTo(a.memoryDate!));
                final monthTitle = _monthTitle(_visibleMonth);

                final leadingSlots = firstDay.weekday - 1;
                final totalSlots = leadingSlots + daysInMonth;
                final trailingSlots = (7 - (totalSlots % 7)) % 7;

                return Stack(
                  children: <Widget>[
                    const _CalendarScreenBackground(),
                    SafeArea(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final contentPadding = constraints.maxWidth < 380
                              ? const EdgeInsets.fromLTRB(16, 18, 16, 28)
                              : const EdgeInsets.fromLTRB(24, 22, 24, 32);

                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            padding: contentPadding,
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 760),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _CalendarHeader(
                                      isSaving: _saving,
                                      onOpenAlbum: _openAlbum,
                                      onOpenRecap: () => _openRecapPicker(
                                        session,
                                        memoryRows: memoryRows,
                                        eventRows: eventRows,
                                      ),
                                    ),
                                    const SizedBox(height: 22),
                                    _MonthSelector(
                                      monthTitle: monthTitle,
                                      memoryCount: monthMemories.length,
                                      onPrevious: _goToPreviousMonth,
                                      onNext: _goToNextMonth,
                                      canGoPrevious: _canGoPreviousMonth,
                                      canGoNext: _canGoNextMonth,
                                    ),
                                    const SizedBox(height: 20),
                                    _FeaturedMemoryCard(
                                      memories: monthPhotoMemories,
                                      client: session.client,
                                    ),
                                    const SizedBox(height: 24),
                                    _MemoryCalendarGrid(
                                      weekdayLabels: _weekdayLabels,
                                      visibleMonth: _visibleMonth,
                                      daysInMonth: daysInMonth,
                                      leadingSlots: leadingSlots,
                                      trailingSlots: trailingSlots,
                                      memoriesByDay: memoriesByDay,
                                      eventsByDay: eventsByDay,
                                      currentUserId: session.user.id,
                                      selectedDate: _selectedDate,
                                      client: session.client,
                                      isToday: _isToday,
                                      onDayTap: (date, userMemory) {
                                        setState(() => _selectedDate = date);
                                        if (userMemory?.hasPhoto == true) {
                                          unawaited(
                                            _incrementCalendarInteraction(
                                              session,
                                              targetType: 'day_photo',
                                              targetId: _formatDateKey(date),
                                            ),
                                          );
                                        }
                                        _openDayEditor(
                                          session,
                                          date: date,
                                          userMemory: userMemory,
                                        );
                                      },
                                      onDayLongPress: (date) {
                                        setState(() => _selectedDate = date);
                                        _openEventSheet(
                                          session,
                                          initialDate: date,
                                          savedLocations: savedLocations,
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 28),
                                    _UpcomingPlansSection(
                                      events: monthEvents,
                                      onOpenEvent: (event) => _openEventDetails(
                                        session,
                                        event,
                                        savedLocations,
                                      ),
                                      onDeleteEvent: (event) =>
                                          _deleteEvent(session, event),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.isSaving,
    required this.onOpenAlbum,
    required this.onOpenRecap,
  });

  final bool isSaving;
  final VoidCallback onOpenAlbum;
  final VoidCallback onOpenRecap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Calendario',
                  maxLines: 1,
                  style: GoogleFonts.cormorantGaramond(
                    color: _CalendarPalette.textPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const SizedBox(
                width: 212,
                child: _CalendarMemoryDivider(),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Abrir album',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onOpenAlbum,
              child: const SizedBox(
                width: 38,
                height: 38,
                child: AlbumFotosIcono(size: 36),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _CalendarRecapIconButton(
          isSaving: isSaving,
          onPressed: onOpenRecap,
        ),
      ],
    );
  }
}

class AlbumFotosIcono extends StatelessWidget {
  const AlbumFotosIcono({
    this.size = 46,
    super.key,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Image.asset(
        AppIconAssets.album,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => DecoratedBox(
          decoration: BoxDecoration(
            color: _CalendarPalette.caramel,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _CalendarPalette.leatherDark),
          ),
          child: const Icon(
            Icons.menu_book_rounded,
            color: _CalendarPalette.paper,
          ),
        ),
      ),
    );
  }
}

class _CalendarRecapIconButton extends StatelessWidget {
  const _CalendarRecapIconButton({
    required this.isSaving,
    required this.onPressed,
  });

  final bool isSaving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Abrir recap',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: isSaving ? null : onPressed,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: isSaving
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        color: _CalendarPalette.caramel,
                        strokeWidth: 2,
                      ),
                    )
                  : const AppAssetIcon(
                      AppIconAssets.recap,
                      size: 34,
                      fallback: Icon(
                        Icons.auto_graph_rounded,
                        color: _CalendarPalette.caramel,
                        size: 28,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> _confirmPhotoDeletion(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: _CalendarPalette.paper,
        surfaceTintColor: Colors.transparent,
        title: Text(
          title,
          style: GoogleFonts.cormorantGaramond(
            color: _CalendarPalette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: _CalendarPalette.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _CalendarPalette.caramel,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const AppAssetIcon(
              AppIconAssets.eliminar,
              size: 18,
              fallback: Icon(Icons.delete_outline_rounded, size: 18),
            ),
            label: const Text('Eliminar'),
          ),
        ],
      );
    },
  );
  return result == true;
}

class _RecapScopeSheet extends StatelessWidget {
  const _RecapScopeSheet({required this.visibleMonth});

  final DateTime visibleMonth;

  bool get _isCurrentYear => visibleMonth.year == DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy', 'es').format(visibleMonth);
    final yearLabel = _isCurrentYear
        ? 'Recap del año hasta ahora'
        : 'Recap del año ${visibleMonth.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _CalendarPalette.paper,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _CalendarPalette.border, width: 1.2),
              image: const DecorationImage(
                image: AssetImage('assets/images/PaperTexture.png'),
                fit: BoxFit.cover,
                opacity: .44,
              ),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 22,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _CalendarPalette.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Elige recap',
                    style: GoogleFonts.cormorantGaramond(
                      color: _CalendarPalette.textPrimary,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _RecapScopeButton(
                    icon: Icons.calendar_month_rounded,
                    assetIcon: AppIconAssets.elegirFecha,
                    title: 'Recap del mes',
                    subtitle: monthLabel,
                    onTap: () => Navigator.of(context).pop(
                      CalendarRecapScope.month,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _RecapScopeButton(
                    icon: Icons.auto_awesome_rounded,
                    assetIcon: AppIconAssets.recap,
                    title: 'Recap general',
                    subtitle: 'Todo lo que habeis guardado',
                    onTap: () => Navigator.of(context).pop(
                      CalendarRecapScope.allTime,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _RecapScopeButton(
                    icon: Icons.event_available_rounded,
                    assetIcon: AppIconAssets.eventoProgramado,
                    title: yearLabel,
                    subtitle: 'Planes, fotos y canciones del ano',
                    onTap: () => Navigator.of(context).pop(
                      CalendarRecapScope.year,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecapScopeButton extends StatelessWidget {
  const _RecapScopeButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.assetIcon,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _CalendarPalette.paperSoft.withValues(alpha: .78),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _CalendarPalette.border),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _CalendarPalette.leatherDark,
                  borderRadius: BorderRadius.circular(8),
                  image: const DecorationImage(
                    image: AssetImage('assets/images/LeatherBackground.png'),
                    fit: BoxFit.cover,
                    opacity: .72,
                  ),
                ),
                child: assetIcon == null
                    ? Icon(
                        icon,
                        color: _CalendarPalette.paperSoft,
                        size: 21,
                      )
                    : AppAssetIcon(
                        assetIcon!,
                        size: 25,
                        fallback: Icon(
                          icon,
                          color: _CalendarPalette.paperSoft,
                          size: 21,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: _CalendarPalette.textPrimary,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _CalendarPalette.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              const AppAssetIcon(
                AppIconAssets.flechaMenuHome,
                size: 20,
                fallback: Icon(
                  Icons.chevron_right_rounded,
                  color: _CalendarPalette.caramel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthSelector extends StatelessWidget {
  const _MonthSelector({
    required this.monthTitle,
    required this.memoryCount,
    required this.onPrevious,
    required this.onNext,
    required this.canGoPrevious,
    required this.canGoNext,
  });

  final String monthTitle;
  final int memoryCount;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool canGoPrevious;
  final bool canGoNext;

  @override
  Widget build(BuildContext context) {
    final memoryLabel = memoryCount == 1
        ? '1 recuerdo guardado'
        : '$memoryCount recuerdos guardados';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _CalendarRoundIconButton(
          tooltip: 'Mes anterior',
          icon: Icons.chevron_left_rounded,
          assetIcon: AppIconAssets.moverIzq,
          onPressed: canGoPrevious ? onPrevious : null,
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  monthTitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: GoogleFonts.cormorantGaramond(
                    color: _CalendarPalette.textPrimary,
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    height: .95,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                memoryLabel,
                textAlign: TextAlign.center,
                style: GoogleFonts.cormorantGaramond(
                  color: _CalendarPalette.caramel,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1,
                ),
              ),
              const SizedBox(height: 12),
              const _CalendarMemoryDivider(),
            ],
          ),
        ),
        _CalendarRoundIconButton(
          tooltip: 'Mes siguiente',
          icon: Icons.chevron_right_rounded,
          assetIcon: AppIconAssets.moverDcha,
          onPressed: canGoNext ? onNext : null,
        ),
      ],
    );
  }
}

class _CalendarRoundIconButton extends StatelessWidget {
  const _CalendarRoundIconButton({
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
    final enabled = onPressed != null;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: _CalendarPalette.leatherDark,
        shape: BoxShape.circle,
        border: Border.all(
          color: enabled
              ? _CalendarPalette.gold.withValues(alpha: .42)
              : _CalendarPalette.border.withValues(alpha: .32),
          width: .9,
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .7,
        ),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        color: _CalendarPalette.paperSoft,
        disabledColor: _CalendarPalette.paperSoft.withValues(alpha: .42),
        icon: assetIcon == null
            ? Icon(icon, size: 22)
            : AppAssetIcon(
                assetIcon!,
                size: 24,
                opacity: enabled ? 1 : .42,
                fallback: Icon(icon, size: 22),
              ),
      ),
    );
  }
}

class _CalendarMemoryDivider extends StatelessWidget {
  const _CalendarMemoryDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const _CalendarDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _CalendarPalette.gold.withValues(alpha: .7),
            shape: BoxShape.circle,
          ),
        ),
        const _CalendarDividerLine(reversed: true),
      ],
    );
  }
}

class _CalendarDividerLine extends StatelessWidget {
  const _CalendarDividerLine({this.reversed = false});

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 104),
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: reversed
                ? <Color>[
                    _CalendarPalette.gold.withValues(alpha: .48),
                    _CalendarPalette.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _CalendarPalette.gold.withValues(alpha: 0),
                    _CalendarPalette.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedMemoryCard extends StatefulWidget {
  const _FeaturedMemoryCard({
    required this.memories,
    required this.client,
  });

  final List<_CalendarMemory> memories;
  final SupabaseClient client;

  @override
  State<_FeaturedMemoryCard> createState() => _FeaturedMemoryCardState();
}

class _FeaturedMemoryCardState extends State<_FeaturedMemoryCard> {
  late final PageController _pageController;
  Timer? _coverTimer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _syncCoverTimer();
  }

  @override
  void dispose() {
    _coverTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _FeaturedMemoryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memories != widget.memories &&
        _currentIndex >= widget.memories.length) {
      _currentIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
    _syncCoverTimer();
  }

  void _syncCoverTimer() {
    _coverTimer?.cancel();
    if (widget.memories.length <= 1) {
      return;
    }

    _coverTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.memories.length <= 1) {
        return;
      }

      final nextIndex = (_currentIndex + 1) % widget.memories.length;
      if (!_pageController.hasClients) {
        setState(() => _currentIndex = nextIndex);
        return;
      }

      _pageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasPhotos = widget.memories.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: _CalendarPalette.leatherDark,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _CalendarPalette.leatherDark, width: 1.2),
            image: const DecorationImage(
              image: AssetImage('assets/images/LeatherBackground.png'),
              fit: BoxFit.cover,
              opacity: .72,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x245A3425),
                blurRadius: 11,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: AspectRatio(
            aspectRatio: 16 / 8,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (hasPhotos)
                    PageView.builder(
                      controller: _pageController,
                      key: ValueKey<String>(
                        widget.memories.map((memory) => memory.id).join('|'),
                      ),
                      itemCount: widget.memories.length,
                      onPageChanged: (index) {
                        setState(() => _currentIndex = index);
                      },
                      itemBuilder: (context, index) {
                        final memory = widget.memories[index];
                        return CalendarPrivateImage(
                          client: widget.client,
                          bucketId: memory.photoBucketId ??
                              SupabaseTables.calendarDayPhotosBucket,
                          objectPath: memory.photoPath ?? '',
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          errorBuilder: (_, __, ___) =>
                              const _FeaturedMemoryPlaceholder(
                            label: 'No se pudo cargar la foto del mes',
                          ),
                        );
                      },
                    )
                  else
                    const _FeaturedMemoryPlaceholder(
                      label: 'Este mes aun no tiene fotos',
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0x00FFF8EA),
                          Color(0x04FFF8EA),
                          Color(0x332E211B),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FeaturedMemoryPlaceholder extends StatelessWidget {
  const _FeaturedMemoryPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFFFF3DF),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const AppAssetIcon(
            AppIconAssets.esImagen,
            size: 28,
            padding: EdgeInsets.all(3),
            fallback: Icon(
              Icons.photo_outlined,
              color: _CalendarPalette.caramel,
              size: 28,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _CalendarPalette.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const AppAssetIcon(
            AppIconAssets.esImagen,
            size: 26,
            padding: EdgeInsets.all(3),
            fallback: Icon(
              Icons.photo_outlined,
              color: AppColors.textSecondary,
              size: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _WeekdayStrip extends StatelessWidget {
  const _WeekdayStrip({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: labels.map((label) {
        return Expanded(
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _CalendarPalette.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _MemoryCalendarGrid extends StatelessWidget {
  const _MemoryCalendarGrid({
    required this.weekdayLabels,
    required this.visibleMonth,
    required this.daysInMonth,
    required this.leadingSlots,
    required this.trailingSlots,
    required this.memoriesByDay,
    required this.eventsByDay,
    required this.currentUserId,
    required this.selectedDate,
    required this.client,
    required this.isToday,
    required this.onDayTap,
    required this.onDayLongPress,
  });

  final List<String> weekdayLabels;
  final DateTime visibleMonth;
  final int daysInMonth;
  final int leadingSlots;
  final int trailingSlots;
  final Map<int, List<_CalendarMemory>> memoriesByDay;
  final Map<int, List<_CalendarEvent>> eventsByDay;
  final String currentUserId;
  final DateTime? selectedDate;
  final SupabaseClient client;
  final bool Function(DateTime date) isToday;
  final void Function(DateTime date, _CalendarMemory? userMemory) onDayTap;
  final ValueChanged<DateTime> onDayLongPress;

  @override
  Widget build(BuildContext context) {
    final totalSlots = leadingSlots + daysInMonth + trailingSlots;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = math.max(0, constraints.maxWidth);
        final gridWidth = math.min(availableWidth, 500.0);

        return Container(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
          decoration: BoxDecoration(
            color: _CalendarPalette.paperSoft.withValues(alpha: .64),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _CalendarPalette.border),
            image: const DecorationImage(
              image: AssetImage('assets/images/PaperTexture.png'),
              fit: BoxFit.cover,
              opacity: .28,
            ),
          ),
          child: Center(
            child: SizedBox(
              width: gridWidth.toDouble(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _WeekdayStrip(labels: weekdayLabels),
                  const SizedBox(height: 8),
                  GridView.builder(
                    itemCount: totalSlots,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      childAspectRatio: 1.08,
                    ),
                    itemBuilder: (context, index) {
                      if (index < leadingSlots) {
                        return const SizedBox.shrink();
                      }

                      final dayNumber = index - leadingSlots + 1;
                      if (dayNumber > daysInMonth) {
                        return const SizedBox.shrink();
                      }

                      final date = DateTime(
                        visibleMonth.year,
                        visibleMonth.month,
                        dayNumber,
                      );
                      final dayMemories =
                          memoriesByDay[dayNumber] ?? const <_CalendarMemory>[];
                      final dayEvents =
                          eventsByDay[dayNumber] ?? const <_CalendarEvent>[];

                      _CalendarMemory? editableMemory;
                      for (final memory in dayMemories) {
                        if (memory.userId == currentUserId) {
                          editableMemory = memory;
                          break;
                        }
                      }
                      if (editableMemory == null) {
                        for (final memory in dayMemories) {
                          if (memory.hasPhoto) {
                            editableMemory = memory;
                            break;
                          }
                        }
                      }
                      editableMemory ??=
                          dayMemories.isEmpty ? null : dayMemories.first;

                      _CalendarMemory? thumbnailMemory;
                      if (editableMemory?.hasPhoto ?? false) {
                        thumbnailMemory = editableMemory;
                      } else {
                        for (final memory in dayMemories) {
                          if (memory.hasPhoto) {
                            thumbnailMemory = memory;
                            break;
                          }
                        }
                      }

                      final isSelected = selectedDate != null &&
                          _isSameCalendarDay(date, selectedDate!);

                      return _CalendarDayCell(
                        date: date,
                        dayNumber: dayNumber,
                        isToday: isToday(date),
                        isSelected: isSelected,
                        client: client,
                        photoBucketId: thumbnailMemory?.photoBucketId,
                        photoPath: thumbnailMemory?.photoPath,
                        events: dayEvents,
                        onTap: () => onDayTap(date, editableMemory),
                        onLongPress: () => onDayLongPress(date),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.date,
    required this.dayNumber,
    required this.isToday,
    required this.isSelected,
    required this.photoBucketId,
    required this.photoPath,
    required this.client,
    required this.events,
    required this.onTap,
    required this.onLongPress,
  });

  final DateTime date;
  final int dayNumber;
  final bool isToday;
  final bool isSelected;
  final String? photoBucketId;
  final String? photoPath;
  final SupabaseClient client;
  final List<_CalendarEvent> events;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final hasEvents = events.isNotEmpty;
    final eventColor = hasEvents ? _eventMarkerColor(events.first) : null;
    final borderColor = isSelected
        ? _CalendarPalette.leather
        : hasEvents
            ? eventColor!.withValues(alpha: .9)
            : isToday
                ? _CalendarPalette.gold
                : _CalendarPalette.border.withValues(alpha: .78);
    final borderWidth = isSelected ? 1.8 : 1.0;
    final dayTextColor = isToday || isSelected
        ? _CalendarPalette.leather
        : _CalendarPalette.textPrimary;
    final hasThumbnail = photoPath != null && photoPath!.isNotEmpty;
    const radius = BorderRadius.zero;

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Ink(
          decoration: BoxDecoration(
            color: hasThumbnail
                ? _CalendarPalette.paperSoft
                : hasEvents
                    ? eventColor!.withValues(alpha: .12)
                    : _CalendarPalette.paper.withValues(alpha: .18),
            borderRadius: radius,
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (hasThumbnail)
                CalendarPrivateImage(
                  client: client,
                  bucketId:
                      photoBucketId ?? SupabaseTables.calendarDayPhotosBucket,
                  objectPath: photoPath!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              if (hasThumbnail)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Color(0x1C2E211B),
                        Color(0x062E211B),
                        Color(0x4C2E211B),
                      ],
                    ),
                  ),
                ),
              if (hasThumbnail && hasEvents)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: eventColor!.withValues(alpha: .08),
                  ),
                )
              else if (!hasThumbnail)
                Center(
                  child: Text(
                    '$dayNumber',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cormorantGaramond(
                      color: dayTextColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 18,
                      height: 1,
                    ),
                  ),
                ),
              if (hasThumbnail)
                Positioned(
                  top: 5,
                  left: 7,
                  child: Text(
                    '$dayNumber',
                    style: GoogleFonts.cormorantGaramond(
                      color: _CalendarPalette.paperSoft,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      height: 1,
                      shadows: const <Shadow>[
                        Shadow(
                          color: Color(0x99000000),
                          blurRadius: 5,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarScreenBackground extends StatelessWidget {
  const _CalendarScreenBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/PaperTexture.png',
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation<double>(.62),
            errorBuilder: (_, __, ___) => const DecoratedBox(
              decoration: BoxDecoration(color: _CalendarPalette.paperSoft),
            ),
          ),
        ),
        const CustomPaint(
          painter: _CalendarPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _CalendarPaperTexturePainter extends CustomPainter {
  const _CalendarPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x0FA96E52);
    final linePaint = Paint()
      ..color = const Color(0x10C9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 90; i++) {
      final dx = (i * 47.0) % size.width;
      final dy = (i * 89.0) % size.height;
      final radius = i.isEven ? .65 : .38;
      canvas.drawCircle(Offset(dx, dy), radius, speckPaint);
    }

    for (var i = 0; i < 12; i++) {
      final y = (size.height / 12) * i;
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

bool _isSameCalendarDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String _formatEventTimeKey(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

TimeOfDay? _timeOfDayFromLabel(String? value) {
  final normalized = _normalizedEventTimeLabel(value);
  if (normalized == null) {
    return null;
  }
  final parts = normalized.split(':');
  if (parts.length < 2) {
    return null;
  }
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null || hour > 23 || minute > 59) {
    return null;
  }
  return TimeOfDay(hour: hour, minute: minute);
}

String? _normalizedEventTimeLabel(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }

  final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(trimmed);
  if (match == null) {
    return trimmed;
  }

  final hour = int.tryParse(match.group(1) ?? '');
  final minute = int.tryParse(match.group(2) ?? '');
  if (hour == null || minute == null) {
    return trimmed;
  }

  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

int _intOrZero(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? 0;
  }
  return 0;
}

double? _doubleOrNull(Object? value) {
  if (value is double) {
    return value;
  }
  if (value is int) {
    return value.toDouble();
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim());
  }
  return null;
}

List<PlanSavedLocation> _savedLocationsFromEvents(
  List<_CalendarEvent> events, {
  String? excludingEventId,
}) {
  final byKey = <String, PlanSavedLocation>{};
  for (final event in events) {
    if (event.id == excludingEventId) {
      continue;
    }
    final latitude = event.latitude;
    final longitude = event.longitude;
    if (latitude == null || longitude == null) {
      continue;
    }

    final label = _trimmedOrNull(event.location) ?? event.title.trim();
    if (label.isEmpty) {
      continue;
    }
    final normalizedLabel = label.toLowerCase();
    final coordinateKey =
        '${latitude.toStringAsFixed(5)},${longitude.toStringAsFixed(5)}';
    final key = normalizedLabel.isEmpty ? coordinateKey : normalizedLabel;
    byKey.putIfAbsent(
      key,
      () => PlanSavedLocation(
        label: label,
        detail: event.title == label ? null : event.title,
        selection: PlanMapSelection(
          latitude: latitude,
          longitude: longitude,
        ),
      ),
    );
  }

  final locations = byKey.values.toList()
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  return locations;
}

String _legacyEventNotes({
  required String timeLabel,
  required String location,
  required String description,
}) {
  final lines = <String>[
    'Hora: $timeLabel',
    'Lugar: ${location.trim()}',
  ];
  final trimmedDescription = description.trim();
  if (trimmedDescription.isNotEmpty) {
    lines.add('Notas: $trimmedDescription');
  }
  return lines.join('\n');
}

_ParsedEventDetails _parseEventDetails({
  required String? rawNotes,
  required String? rawTime,
  required String? rawLocation,
}) {
  var timeLabel = _normalizedEventTimeLabel(rawTime);
  var location = _trimmedOrNull(rawLocation);
  String? description = _trimmedOrNull(rawNotes);

  final notes = rawNotes?.trim();
  if (notes != null && notes.isNotEmpty) {
    final legacyLines = notes.split(RegExp(r'\r?\n'));
    var foundLegacyField = false;
    final descriptionLines = <String>[];

    for (final line in legacyLines) {
      final separator = line.indexOf(':');
      if (separator <= 0) {
        descriptionLines.add(line);
        continue;
      }

      final key = line.substring(0, separator).trim().toLowerCase();
      final value = line.substring(separator + 1).trim();
      switch (key) {
        case 'hora':
          timeLabel ??= _normalizedEventTimeLabel(value);
          foundLegacyField = true;
        case 'lugar':
          location ??= _trimmedOrNull(value);
          foundLegacyField = true;
        case 'nota':
        case 'notas':
        case 'descripcion':
        case 'descripción':
          if (value.isNotEmpty) {
            descriptionLines.add(value);
          }
          foundLegacyField = true;
        default:
          descriptionLines.add(line);
      }
    }

    if (foundLegacyField) {
      description = _trimmedOrNull(descriptionLines.join('\n'));
    }
  }

  return _ParsedEventDetails(
    timeLabel: timeLabel,
    location: location,
    description: description,
  );
}

class _ParsedEventDetails {
  const _ParsedEventDetails({
    required this.timeLabel,
    required this.location,
    required this.description,
  });

  final String? timeLabel;
  final String? location;
  final String? description;
}

Color _eventMarkerColor(_CalendarEvent event) {
  const colors = <Color>[
    _CalendarPalette.caramel,
    _CalendarPalette.leather,
    _CalendarPalette.gold,
    Color(0xFF8A6B54),
  ];

  final hash = event.id.codeUnits.fold<int>(
    0,
    (value, unit) => value + unit,
  );
  return colors[hash % colors.length];
}

String _eventDateRangeLabel(_CalendarEvent event) {
  final start = event.startDate;
  final end = event.effectiveEndDate;
  if (_isSameCalendarDay(start, end)) {
    return DateFormat('dd MMM', 'es').format(start);
  }

  if (start.year == end.year && start.month == end.month) {
    return '${DateFormat('dd', 'es').format(start)} - ${DateFormat('dd MMM', 'es').format(end)}';
  }

  return '${DateFormat('dd MMM', 'es').format(start)} - ${DateFormat('dd MMM', 'es').format(end)}';
}

class _UpcomingPlansSection extends StatelessWidget {
  const _UpcomingPlansSection({
    required this.events,
    required this.onOpenEvent,
    required this.onDeleteEvent,
  });

  final List<_CalendarEvent> events;
  final ValueChanged<_CalendarEvent> onOpenEvent;
  final ValueChanged<_CalendarEvent> onDeleteEvent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Planes',
          style: GoogleFonts.cormorantGaramond(
            color: _CalendarPalette.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        const SizedBox(height: 8),
        const Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 190, child: _CalendarMemoryDivider()),
        ),
        const SizedBox(height: 12),
        if (events.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
            decoration: BoxDecoration(
              color: _CalendarPalette.paperSoft.withValues(alpha: .68),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _CalendarPalette.border),
              image: const DecorationImage(
                image: AssetImage('assets/images/PaperTexture.png'),
                fit: BoxFit.cover,
                opacity: .2,
              ),
            ),
            child: Text(
              'No hay eventos este mes.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _CalendarPalette.textSecondary,
                    letterSpacing: 0,
                  ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 12.0;
              final useTwoColumns = constraints.maxWidth >= 620;
              final cardWidth = useTwoColumns
                  ? (constraints.maxWidth - spacing) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: events.map((event) {
                  return SizedBox(
                    width: cardWidth,
                    child: _UpcomingPlanCard(
                      event: event,
                      canDelete: true,
                      onTap: () => onOpenEvent(event),
                      onDelete: () => onDeleteEvent(event),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }
}

class _UpcomingPlanCard extends StatelessWidget {
  const _UpcomingPlanCard({
    required this.event,
    required this.canDelete,
    required this.onTap,
    required this.onDelete,
  });

  final _CalendarEvent event;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final descriptionLabel = event.notes;
    final timeLabel = event.eventTimeLabel;
    final locationLabel = event.location;
    final rangeLabel = _eventDateRangeLabel(event);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: _CalendarPalette.paperSoft.withValues(alpha: .76),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _CalendarPalette.border),
            image: const DecorationImage(
              image: AssetImage('assets/images/PaperTexture.png'),
              fit: BoxFit.cover,
              opacity: .22,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _EventDateBadge(date: event.startDate),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: _CalendarPalette.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        const AppAssetIcon(
                          AppIconAssets.fecha,
                          size: 16,
                          fallback: Icon(
                            Icons.calendar_today_rounded,
                            color: _CalendarPalette.caramel,
                            size: 14,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            rangeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: _CalendarPalette.textSecondary,
                                      fontSize: 13,
                                      letterSpacing: 0,
                                    ),
                          ),
                        ),
                      ],
                    ),
                    if (timeLabel != null && timeLabel.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Row(
                        children: <Widget>[
                          const AppAssetIcon(
                            AppIconAssets.hora,
                            size: 16,
                            fallback: Icon(
                              Icons.schedule_rounded,
                              color: _CalendarPalette.caramel,
                              size: 15,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              timeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: _CalendarPalette.textSecondary,
                                    fontSize: 13,
                                    letterSpacing: 0,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (locationLabel != null &&
                        locationLabel.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Row(
                        children: <Widget>[
                          const AppAssetIcon(
                            AppIconAssets.precisionUbicacion,
                            size: 16,
                            fallback: Icon(
                              Icons.place_rounded,
                              color: _CalendarPalette.caramel,
                              size: 15,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              locationLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: _CalendarPalette.textSecondary,
                                    fontSize: 13,
                                    letterSpacing: 0,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (descriptionLabel != null &&
                        descriptionLabel.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Row(
                        children: <Widget>[
                          const AppAssetIcon(
                            AppIconAssets.descripcion,
                            size: 16,
                            fallback: Icon(
                              Icons.notes_outlined,
                              color: _CalendarPalette.caramel,
                              size: 15,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              descriptionLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: _CalendarPalette.textSecondary
                                        .withValues(alpha: .9),
                                    fontSize: 12,
                                    letterSpacing: 0,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  const AppAssetIcon(
                    AppIconAssets.flechaMenuHome,
                    size: 22,
                    padding: EdgeInsets.all(4),
                    fallback: Icon(
                      Icons.chevron_right_rounded,
                      color: _CalendarPalette.caramel,
                      size: 22,
                    ),
                  ),
                  if (canDelete) ...<Widget>[
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 30,
                      height: 30,
                      child: IconButton(
                        tooltip: 'Borrar plan',
                        padding: EdgeInsets.zero,
                        onPressed: onDelete,
                        color: _CalendarPalette.caramel,
                        icon: const AppAssetIcon(
                          AppIconAssets.eliminar,
                          size: 18,
                          fallback: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventDateBadge extends StatelessWidget {
  const _EventDateBadge({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final monthLabel =
        DateFormat('MMM', 'es').format(date).replaceAll('.', '').toUpperCase();

    return Container(
      width: 48,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: _CalendarPalette.leatherDark,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF8E583C),
            _CalendarPalette.leather,
            _CalendarPalette.leatherDark,
          ],
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .68,
        ),
        border: Border.all(color: _CalendarPalette.gold.withValues(alpha: .36)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x245A3425),
            blurRadius: 7,
            offset: Offset(0, 4),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const IgnorePointer(
            child: CustomPaint(painter: _CalendarLeatherStitchPainter()),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  DateFormat('dd').format(date),
                  style: GoogleFonts.cormorantGaramond(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  monthLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        letterSpacing: 0,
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

class _CalendarLeatherStitchPainter extends CustomPainter {
  const _CalendarLeatherStitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 14 || size.height <= 14) {
      return;
    }

    final stitchPaint = Paint()
      ..color = _CalendarPalette.gold.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(3, 3, size.width - 6, size.height - 6),
          const Radius.circular(7),
        ),
      );

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + 5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), stitchPaint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CalendarEventDetailPage extends StatefulWidget {
  const _CalendarEventDetailPage({
    required this.session,
    required this.event,
    required this.savedLocations,
  });

  final _CalendarSession session;
  final _CalendarEvent event;
  final List<PlanSavedLocation> savedLocations;

  @override
  State<_CalendarEventDetailPage> createState() =>
      _CalendarEventDetailPageState();
}

class _CalendarEventDetailPageState extends State<_CalendarEventDetailPage> {
  final ImagePicker _imagePicker = ImagePicker();
  final ImageOptimizationService _imageOptimizationService =
      const ImageOptimizationService();
  late _CalendarEvent _event;
  bool _addingPhotos = false;

  @override
  void initState() {
    super.initState();
    _event = widget.event;
  }

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  DateTime _parseCreatedAt(Object? value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _dateKey(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  Future<void> _pickAndUploadPhotos() async {
    if (_addingPhotos) {
      return;
    }

    late final List<XFile> pickedFiles;
    try {
      pickedFiles = await _imagePicker.pickMultiImage(
        imageQuality: 84,
        maxWidth: 1800,
        limit: 12,
        requestFullMetadata: false,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudieron elegir las fotos: $error')),
      );
      return;
    }

    if (pickedFiles.isEmpty) {
      return;
    }

    setState(() => _addingPhotos = true);
    final uploadedPaths = <String>[];

    try {
      final rows = <Map<String, dynamic>>[];
      for (final pickedFile in pickedFiles) {
        final bytes = await _readOptimizedPickedImageBytes(pickedFile);
        final reference = CalendarStoragePaths().eventPhoto(
          coupleId: widget.session.coupleId,
          eventId: _event.id,
        );
        await widget.session.client.storage
            .from(reference.bucketId)
            .uploadBinary(
              reference.objectPath,
              bytes,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                cacheControl: '3600',
              ),
            );
        uploadedPaths.add(reference.objectPath);
        rows.add(
          <String, dynamic>{
            'event_id': _event.id,
            'user_id': widget.session.user.id,
            'photo_bucket_id': reference.bucketId,
            'photo_path': reference.objectPath,
            'photo_date': _dateKey(_event.startDate),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
        );
      }

      if (rows.isNotEmpty) {
        await widget.session.client
            .from(SupabaseTables.calendarEventPhotos)
            .insert(rows);
        await PushNotificationService.instance.notifyPartner(
          kind: PartnerNotificationKind.photoUploaded,
          title: 'Fotos nuevas',
          body: _event.title,
          route: AppRoutes.calendar,
        );
      }
    } catch (error) {
      await _deleteUploadedEventPhotos(uploadedPaths);
      if (!mounted) {
        return;
      }
      final message = error.toString().contains('calendar_event_photos')
          ? 'Ejecuta supabase/schema.sql para activar fotos en eventos.'
          : 'No se pudieron guardar las fotos: $error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _addingPhotos = false);
      }
    }
  }

  Future<Uint8List> _readOptimizedPickedImageBytes(XFile pickedFile) async {
    File? sourceFile;
    File? sourceTempFile;
    File? optimizedFile;

    try {
      sourceFile = pickedFile.path.isNotEmpty
          ? File(pickedFile.path)
          : await _writeTempPickedFile(pickedFile);
      sourceTempFile = pickedFile.path.isEmpty ? sourceFile : null;
      optimizedFile = await _imageOptimizationService.compressImage(sourceFile);
      return await optimizedFile.readAsBytes();
    } finally {
      if (optimizedFile != null && optimizedFile.path != sourceFile?.path) {
        try {
          if (await optimizedFile.exists()) {
            await optimizedFile.delete();
          }
        } catch (_) {}
      }
      if (sourceTempFile != null) {
        try {
          if (await sourceTempFile.exists()) {
            await sourceTempFile.delete();
          }
        } catch (_) {}
      }
    }
  }

  Future<File> _writeTempPickedFile(XFile pickedFile) async {
    final tempFile = File(
      '${Directory.systemTemp.path}/om_event_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await tempFile.writeAsBytes(await pickedFile.readAsBytes(), flush: true);
    return tempFile;
  }

  Future<void> _deleteUploadedEventPhotos(List<String> paths) async {
    if (paths.isEmpty) {
      return;
    }

    try {
      await widget.session.client.storage
          .from(SupabaseTables.calendarEventPhotosBucket)
          .remove(paths);
    } catch (_) {}
  }

  Future<void> _deleteEventPhoto(_CalendarEventPhoto photo) async {
    try {
      await widget.session.client
          .from(SupabaseTables.calendarEventPhotos)
          .delete()
          .eq('id', photo.id);
      await _deleteUploadedEventPhotos(<String>[photo.photoPath]);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo borrar la foto: $error')),
      );
    }
  }

  Future<void> _openEditEventSheet() async {
    final result = await showModalBottomSheet<_EventDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _CreateEventSheet(
          initialDate: _event.startDate,
          initialEvent: _event,
          savedLocations: widget.savedLocations,
          firstDate: _CalendarPageState._firstAvailableMonth,
          lastDate: DateTime(DateTime.now().year + 10, 12, 31),
        );
      },
    );

    if (result == null) {
      return;
    }

    final title = result.title.trim();
    final location = result.location.trim();
    if (title.isEmpty || location.isEmpty) {
      return;
    }

    await _updateEvent(
      title: title,
      description: result.description.trim(),
      location: location,
      eventTime: result.eventTime,
      startDate: result.startDate,
      endDate: result.endDate,
      mapSelection: result.mapSelection,
    );
  }

  Future<void> _updateEvent({
    required String title,
    required String description,
    required String location,
    required TimeOfDay eventTime,
    required DateTime startDate,
    required DateTime endDate,
    required PlanMapSelection? mapSelection,
  }) async {
    final payload = <String, dynamic>{
      'title': title,
      'notes': description.isEmpty ? null : description,
      'event_time': _formatEventTimeKey(eventTime),
      'location': location.isEmpty ? null : location,
      'latitude': mapSelection?.latitude,
      'longitude': mapSelection?.longitude,
      'event_date': _dateKey(startDate),
      'end_date': _dateKey(endDate),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    try {
      try {
        await widget.session.client
            .from(SupabaseTables.calendarEvents)
            .update(payload)
            .eq('id', _event.id);
      } catch (error) {
        final errorText = error.toString().toLowerCase();
        final missingEndDateColumn = errorText.contains('end_date');
        final missingEventTimeColumn = errorText.contains('event_time');
        final missingLocationColumn = errorText.contains('location');
        final missingLatitudeColumn = errorText.contains('latitude');
        final missingLongitudeColumn = errorText.contains('longitude');
        if (!missingEndDateColumn &&
            !missingEventTimeColumn &&
            !missingLocationColumn &&
            !missingLatitudeColumn &&
            !missingLongitudeColumn) {
          rethrow;
        }

        final fallbackPayload = Map<String, dynamic>.from(payload);
        if (missingEndDateColumn) {
          fallbackPayload.remove('end_date');
        }
        if (missingEventTimeColumn || missingLocationColumn) {
          fallbackPayload
            ..remove('event_time')
            ..remove('location');
          fallbackPayload['notes'] = _legacyEventNotes(
            timeLabel: _formatEventTimeKey(eventTime),
            location: location,
            description: description,
          );
        }
        if (missingLatitudeColumn || missingLongitudeColumn) {
          fallbackPayload
            ..remove('latitude')
            ..remove('longitude');
        }

        await widget.session.client
            .from(SupabaseTables.calendarEvents)
            .update(fallbackPayload)
            .eq('id', _event.id);
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _event = _event.copyWith(
          title: title,
          notes: description.isEmpty ? null : description,
          eventTimeLabel: _formatEventTimeKey(eventTime),
          location: location.isEmpty ? null : location,
          latitude: mapSelection?.latitude,
          longitude: mapSelection?.longitude,
          eventDate: startDate,
          endDate: endDate,
          updatedAt: DateTime.now(),
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plan actualizado.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo actualizar: $error')),
      );
    }
  }

  void _openPhotoPreview(_CalendarEventPhoto photo) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .86),
      builder: (context) {
        return Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: .8,
                  maxScale: 4,
                  child: Center(
                    child: CalendarPrivateImage(
                      client: widget.session.client,
                      bucketId: photo.photoBucketId,
                      objectPath: photo.photoPath,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.image_not_supported_outlined,
                        color: Colors.white,
                        size: 42,
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    color: Colors.white,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final fullDateLabel = event.spansMultipleDays
        ? 'Del ${DateFormat('EEEE d MMMM yyyy', 'es').format(event.startDate)} al ${DateFormat('EEEE d MMMM yyyy', 'es').format(event.effectiveEndDate)}'
        : DateFormat('EEEE d MMMM yyyy', 'es').format(event.startDate);

    return Scaffold(
      backgroundColor: _CalendarPalette.paper,
      body: Stack(
        children: <Widget>[
          const _CalendarScreenBackground(),
          SafeArea(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: widget.session.client
                  .from(SupabaseTables.calendarEventPhotos)
                  .stream(primaryKey: <String>['id'])
                  .eq('event_id', event.id)
                  .order('created_at'),
              builder: (context, snapshot) {
                final photos = (snapshot.data ?? const <Map<String, dynamic>>[])
                    .map(
                      (row) => _CalendarEventPhoto.fromMap(
                        row,
                        parseDate: _parseDate,
                        parseCreatedAt: _parseCreatedAt,
                      ),
                    )
                    .where((photo) => photo.photoPath.isNotEmpty)
                    .toList()
                  ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

                return ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: _CalendarEventDetailHeader(event: event),
                        ),
                        const SizedBox(width: 12),
                        _CalendarRoundIconButton(
                          tooltip: 'Editar plan',
                          icon: Icons.edit_calendar_outlined,
                          assetIcon: AppIconAssets.eventoProgramado,
                          onPressed: _openEditEventSheet,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _EventDetailPlainRow(
                      icon: Icons.date_range_outlined,
                      assetIcon: AppIconAssets.fecha,
                      label: 'Fecha',
                      value: fullDateLabel,
                    ),
                    if (event.location != null &&
                        event.location!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      _EventDetailPlainRow(
                        icon: Icons.place_outlined,
                        assetIcon: AppIconAssets.precisionUbicacion,
                        label: 'Ubicacion',
                        value: event.location!,
                      ),
                    ],
                    if (event.eventTimeLabel != null &&
                        event.eventTimeLabel!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      _EventDetailPlainRow(
                        icon: Icons.schedule_rounded,
                        assetIcon: AppIconAssets.hora,
                        label: 'Hora',
                        value: event.eventTimeLabel!,
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (event.notes != null && event.notes!.isNotEmpty)
                      _EventDetailDescription(text: event.notes!),
                    const SizedBox(height: 22),
                    _EventGalleryHeader(
                      photoCount: photos.length,
                      addingPhotos: _addingPhotos,
                      onAddPhotos: _pickAndUploadPhotos,
                    ),
                    const SizedBox(height: 12),
                    if (snapshot.hasError)
                      const _EventGalleryMessage(
                        icon: Icons.table_rows_outlined,
                        title: 'Falta preparar la galeria',
                        message:
                            'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                      )
                    else if (!snapshot.hasData)
                      const _EventGalleryMessage(
                        icon: Icons.more_horiz_rounded,
                        title: 'Cargando fotos',
                        message: '',
                      )
                    else if (photos.isEmpty)
                      const _EventGalleryMessage(
                        icon: Icons.photo_library_outlined,
                        title: 'Sin fotos del evento',
                        message:
                            'Las fotos que anadas aqui apareceran en el timeline, no en el album.',
                      )
                    else
                      _EventPhotoGrid(
                        photos: photos,
                        client: widget.session.client,
                        onOpenPhoto: _openPhotoPreview,
                        onDeletePhoto: _deleteEventPhoto,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarEventDetailHeader extends StatelessWidget {
  const _CalendarEventDetailHeader({
    required this.event,
  });

  final _CalendarEvent event;

  @override
  Widget build(BuildContext context) {
    return Text(
      event.title,
      style: GoogleFonts.cormorantGaramond(
        color: _CalendarPalette.textPrimary,
        fontSize: 36,
        fontWeight: FontWeight.w700,
        height: .96,
      ),
    );
  }
}

class _EventDetailPlainRow extends StatelessWidget {
  const _EventDetailPlainRow({
    required this.icon,
    required this.label,
    required this.value,
    this.assetIcon,
  });

  final IconData icon;
  final String label;
  final String? assetIcon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CalendarPlainAssetIcon(icon, assetIcon: assetIcon),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: _CalendarPalette.textSecondary,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _CalendarPalette.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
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

class _CalendarEventAddPhotosButton extends StatelessWidget {
  const _CalendarEventAddPhotosButton({
    required this.addingPhotos,
    required this.onPressed,
  });

  final bool addingPhotos;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: _CalendarPalette.leatherDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _CalendarPalette.gold.withValues(alpha: .42)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
      ),
      child: TextButton.icon(
        onPressed: addingPhotos ? null : onPressed,
        style: TextButton.styleFrom(
          foregroundColor: _CalendarPalette.paperSoft,
          disabledForegroundColor:
              _CalendarPalette.paperSoft.withValues(alpha: .48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: addingPhotos
            ? const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  color: _CalendarPalette.paperSoft,
                  strokeWidth: 2,
                ),
              )
            : const AppAssetIcon(
                AppIconAssets.anadirImagen,
                size: 20,
                fallback: Icon(Icons.add_photo_alternate_outlined, size: 19),
              ),
        label: const Text('Anadir'),
      ),
    );
  }
}

class _CalendarPlainAssetIcon extends StatelessWidget {
  const _CalendarPlainAssetIcon(this.icon, {this.assetIcon});

  final IconData icon;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return assetIcon == null
        ? Icon(icon, color: _CalendarPalette.caramel, size: 22)
        : AppAssetIcon(
            assetIcon!,
            size: 24,
            fallback: Icon(icon, color: _CalendarPalette.caramel, size: 22),
          );
  }
}

class _EventDetailDescription extends StatelessWidget {
  const _EventDetailDescription({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _CalendarPlainAssetIcon(
            Icons.notes_outlined,
            assetIcon: AppIconAssets.descripcion,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Descripcion',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: _CalendarPalette.textSecondary,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _CalendarPalette.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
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

class _EventGalleryHeader extends StatelessWidget {
  const _EventGalleryHeader({
    required this.photoCount,
    required this.addingPhotos,
    required this.onAddPhotos,
  });

  final int photoCount;
  final bool addingPhotos;
  final VoidCallback onAddPhotos;

  @override
  Widget build(BuildContext context) {
    final label = photoCount == 1 ? '1 foto' : '$photoCount fotos';
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Fotos del evento',
                style: GoogleFonts.cormorantGaramond(
                  color: _CalendarPalette.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _CalendarPalette.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
        ),
        _CalendarEventAddPhotosButton(
          addingPhotos: addingPhotos,
          onPressed: onAddPhotos,
        ),
      ],
    );
  }
}

class _EventGalleryMessage extends StatelessWidget {
  const _EventGalleryMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CalendarPalette.paperSoft.withValues(alpha: .68),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _CalendarPalette.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .22,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Row(
          children: <Widget>[
            Icon(icon, color: _CalendarPalette.caramel, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _CalendarPalette.textPrimary,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  if (message.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _CalendarPalette.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventPhotoGrid extends StatelessWidget {
  const _EventPhotoGrid({
    required this.photos,
    required this.client,
    required this.onOpenPhoto,
    required this.onDeletePhoto,
  });

  final List<_CalendarEventPhoto> photos;
  final SupabaseClient client;
  final ValueChanged<_CalendarEventPhoto> onOpenPhoto;
  final ValueChanged<_CalendarEventPhoto> onDeletePhoto;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        return GridView.builder(
          itemCount: photos.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final photo = photos[index];
            return _EventPhotoTile(
              client: client,
              bucketId: photo.photoBucketId,
              photoPath: photo.photoPath,
              onTap: () => onOpenPhoto(photo),
              onDelete: () => onDeletePhoto(photo),
            );
          },
        );
      },
    );
  }
}

class _EventPhotoTile extends StatelessWidget {
  const _EventPhotoTile({
    required this.client,
    required this.bucketId,
    required this.photoPath,
    required this.onTap,
    required this.onDelete,
  });

  final SupabaseClient client;
  final String bucketId;
  final String photoPath;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: () async {
          final shouldDelete = await _confirmPhotoDeletion(
            context,
            title: 'Eliminar foto',
            message: 'Esta foto se quitara del plan.',
          );
          if (shouldDelete) {
            onDelete();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CalendarPrivateImage(
              client: client,
              bucketId: bucketId,
              objectPath: photoPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => DecoratedBox(
                decoration: BoxDecoration(
                  color: _CalendarPalette.leather.withValues(alpha: .12),
                ),
                child: const Icon(
                  Icons.image_not_supported_outlined,
                  color: _CalendarPalette.caramel,
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x00000000),
                    Color(0x08000000),
                    Color(0x3A000000),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventDraft {
  const _EventDraft({
    required this.title,
    required this.description,
    required this.location,
    required this.eventTime,
    required this.startDate,
    required this.endDate,
    required this.mapSelection,
  });

  final String title;
  final String description;
  final String location;
  final TimeOfDay eventTime;
  final DateTime startDate;
  final DateTime endDate;
  final PlanMapSelection? mapSelection;
}

class _CreateEventSheet extends StatefulWidget {
  const _CreateEventSheet({
    required this.initialDate,
    required this.initialEvent,
    required this.savedLocations,
    required this.firstDate,
    required this.lastDate,
  });

  final DateTime initialDate;
  final _CalendarEvent? initialEvent;
  final List<PlanSavedLocation> savedLocations;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_CreateEventSheet> createState() => _CreateEventSheetState();
}

class _CreateEventSheetState extends State<_CreateEventSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _descriptionController;
  late DateTime _selectedStartDate;
  late DateTime _selectedEndDate;
  late TimeOfDay _selectedTime;
  PlanMapSelection? _mapSelection;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final event = widget.initialEvent;
    _titleController = TextEditingController(text: event?.title ?? '');
    _locationController = TextEditingController(text: event?.location ?? '');
    _descriptionController = TextEditingController(text: event?.notes ?? '');
    _selectedStartDate = event?.startDate ?? widget.initialDate;
    _selectedEndDate = event?.effectiveEndDate ?? widget.initialDate;
    final now = TimeOfDay.now();
    _selectedTime = _timeOfDayFromLabel(event?.eventTimeLabel) ??
        TimeOfDay(hour: now.hour, minute: now.minute);
    if (event?.latitude != null && event?.longitude != null) {
      _mapSelection = PlanMapSelection(
        latitude: event!.latitude!,
        longitude: event.longitude!,
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(
        start: _selectedStartDate,
        end: _selectedEndDate,
      ),
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      builder: (context, child) => _CalendarPickerTheme(child: child),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _selectedStartDate = picked.start;
      _selectedEndDate = picked.end;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) => _CalendarPickerTheme(child: child),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() => _selectedTime = picked);
  }

  Future<void> _pickMapPosition() async {
    final picked = await showModalBottomSheet<PlanMapSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return PlanLocationPickerSheet(
          title: 'Posicion del plan',
          initialSelection: _mapSelection,
          savedLocations: widget.savedLocations,
        );
      },
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _mapSelection = picked;
      final label = picked.label;
      if (label != null && label.isNotEmpty) {
        _locationController.text = label;
      }
    });
  }

  void _save() {
    if (_submitting) {
      return;
    }
    final title = _titleController.text.trim();
    final location = _locationController.text.trim();
    if (title.isEmpty || location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            title.isEmpty
                ? 'El titulo es obligatorio.'
                : 'El lugar es obligatorio.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _EventDraft(
        title: _titleController.text,
        description: _descriptionController.text,
        location: _locationController.text,
        eventTime: _selectedTime,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        mapSelection: _mapSelection,
      ),
    );
  }

  String _dateRangeLabel() {
    final formatter = DateFormat('dd/MM/yyyy');
    if (_isSameCalendarDay(_selectedStartDate, _selectedEndDate)) {
      return formatter.format(_selectedStartDate);
    }

    return '${formatter.format(_selectedStartDate)} - ${formatter.format(_selectedEndDate)}';
  }

  String _timeLabel() {
    return _selectedTime.format(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * .88;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 760, maxHeight: maxHeight),
          child: Container(
            decoration: BoxDecoration(
              color: _CalendarPalette.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _CalendarPalette.border, width: 1.2),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/PaperTexture.png',
                      fit: BoxFit.cover,
                      opacity: const AlwaysStoppedAnimation<double>(.5),
                      errorBuilder: (_, __, ___) =>
                          const _CalendarScreenBackground(),
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: _CalendarPalette.border,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                widget.initialEvent == null
                                    ? 'Nuevo plan'
                                    : 'Editar plan',
                                style: GoogleFonts.cormorantGaramond(
                                  color: _CalendarPalette.textPrimary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cancelar',
                              onPressed: () => Navigator.of(context).pop(),
                              color: _CalendarPalette.caramel,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _CalendarTextField(
                          controller: _titleController,
                          label: 'Titulo',
                          icon: Icons.edit_calendar_outlined,
                          assetIcon: AppIconAssets.eventoProgramado,
                          textCapitalization: TextCapitalization.sentences,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _EventPickerButton(
                                icon: Icons.date_range_outlined,
                                assetIcon: AppIconAssets.elegirFecha,
                                label: _dateRangeLabel(),
                                onPressed: _pickDateRange,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _EventPickerButton(
                                icon: Icons.schedule_rounded,
                                label: _timeLabel(),
                                onPressed: _pickTime,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _CalendarTextField(
                          controller: _locationController,
                          label: 'Lugar',
                          icon: Icons.place_outlined,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                        _EventPickerButton(
                          icon: Icons.add_location_alt_outlined,
                          assetIcon: AppIconAssets.precisionUbicacion,
                          label: _mapSelection == null
                              ? 'Elegir posicion en mapa'
                              : 'Posicion guardada',
                          onPressed: _pickMapPosition,
                        ),
                        const SizedBox(height: 12),
                        _CalendarTextField(
                          controller: _descriptionController,
                          label: 'Descripcion opcional',
                          icon: Icons.notes_outlined,
                          minLines: 3,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _submitting ? null : _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: _CalendarPalette.caramel,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.save_outlined),
                          label: Text(
                            widget.initialEvent == null
                                ? 'Guardar plan'
                                : 'Guardar cambios',
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _CalendarPalette.leather,
                            side: const BorderSide(
                              color: _CalendarPalette.border,
                            ),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarTextField extends StatelessWidget {
  const _CalendarTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.assetIcon,
    this.minLines,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? assetIcon;
  final int? minLines;
  final int maxLines;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
      cursorColor: _CalendarPalette.caramel,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: assetIcon == null
            ? Icon(icon, color: _CalendarPalette.caramel)
            : Padding(
                padding: const EdgeInsets.all(13),
                child: AppAssetIcon(
                  assetIcon!,
                  size: 20,
                  fallback: Icon(icon, color: _CalendarPalette.caramel),
                ),
              ),
        filled: true,
        fillColor: _CalendarPalette.background.withValues(alpha: .45),
        labelStyle: const TextStyle(color: _CalendarPalette.textSecondary),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _CalendarPalette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: _CalendarPalette.caramel,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

class _EventPickerButton extends StatelessWidget {
  const _EventPickerButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.assetIcon,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: assetIcon == null
          ? Icon(icon, size: 17)
          : AppAssetIcon(
              assetIcon!,
              size: 19,
              fallback: Icon(icon, size: 17),
            ),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: _CalendarPalette.leather,
        side: const BorderSide(color: _CalendarPalette.border),
        minimumSize: const Size(0, 45),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class _CenteredState extends StatelessWidget {
  const _CenteredState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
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
            Icon(icon, size: 42, color: _CalendarPalette.caramel),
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

class _CalendarMemory {
  const _CalendarMemory({
    required this.id,
    required this.userId,
    required this.memoryDate,
    required this.photoBucketId,
    required this.photoPath,
    required this.memoryNote,
  });

  final String id;
  final String userId;
  final DateTime? memoryDate;
  final String? photoBucketId;
  final String? photoPath;
  final String? memoryNote;

  bool get hasPhoto => photoPath != null && photoPath!.isNotEmpty;

  factory _CalendarMemory.fromMap(
    Map<String, dynamic> row,
    DateTime? Function(Object?) parseDate,
  ) {
    final rawPhotoPath = (row['photo_path'] as String?)?.trim();
    final rawMemoryNote = (row['memory_note'] as String?)?.trim();
    return _CalendarMemory(
      id: row['id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      memoryDate: parseDate(row['memory_date']),
      photoBucketId: (row['photo_bucket_id'] as String?)?.trim(),
      photoPath:
          rawPhotoPath == null || rawPhotoPath.isEmpty ? null : rawPhotoPath,
      memoryNote:
          rawMemoryNote == null || rawMemoryNote.isEmpty ? null : rawMemoryNote,
    );
  }
}

class _CalendarEvent {
  const _CalendarEvent({
    required this.id,
    required this.userId,
    required this.title,
    required this.notes,
    required this.eventTimeLabel,
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.eventDate,
    required this.endDate,
    required this.sourceKey,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String? notes;
  final String? eventTimeLabel;
  final String? location;
  final double? latitude;
  final double? longitude;
  final DateTime? eventDate;
  final DateTime? endDate;
  final String? sourceKey;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime get startDate => eventDate!;

  DateTime get effectiveEndDate {
    final parsedEndDate = endDate;
    if (parsedEndDate == null || parsedEndDate.isBefore(startDate)) {
      return startDate;
    }

    return parsedEndDate;
  }

  bool get spansMultipleDays =>
      !_isSameCalendarDay(startDate, effectiveEndDate);

  bool get isAutoSynced => sourceKey != null && sourceKey!.isNotEmpty;

  bool get isCountdownEvent =>
      sourceKey != null && sourceKey!.startsWith('countdown_');

  _CalendarEvent copyWith({
    String? title,
    Object? notes = _copySentinel,
    Object? eventTimeLabel = _copySentinel,
    Object? location = _copySentinel,
    Object? latitude = _copySentinel,
    Object? longitude = _copySentinel,
    DateTime? eventDate,
    Object? endDate = _copySentinel,
    DateTime? updatedAt,
  }) {
    return _CalendarEvent(
      id: id,
      userId: userId,
      title: title ?? this.title,
      notes: identical(notes, _copySentinel) ? this.notes : notes as String?,
      eventTimeLabel: identical(eventTimeLabel, _copySentinel)
          ? this.eventTimeLabel
          : eventTimeLabel as String?,
      location: identical(location, _copySentinel)
          ? this.location
          : location as String?,
      latitude: identical(latitude, _copySentinel)
          ? this.latitude
          : latitude as double?,
      longitude: identical(longitude, _copySentinel)
          ? this.longitude
          : longitude as double?,
      eventDate: eventDate ?? this.eventDate,
      endDate: identical(endDate, _copySentinel)
          ? this.endDate
          : endDate as DateTime?,
      sourceKey: sourceKey,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory _CalendarEvent.fromMap(
    Map<String, dynamic> row,
    DateTime? Function(Object?) parseDate,
  ) {
    final createdAtRaw = row['created_at'] as String?;
    final createdAt = DateTime.tryParse(createdAtRaw ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final updatedAtRaw = row['updated_at'] as String?;
    final updatedAt = DateTime.tryParse(updatedAtRaw ?? '') ?? createdAt;
    final sourceKey = (row['source_key'] as String?)?.trim();
    final rawNotes = (row['notes'] as String?)?.trim();
    final details = _parseEventDetails(
      rawNotes: rawNotes,
      rawTime: row['event_time'] as String?,
      rawLocation: row['location'] as String?,
    );

    return _CalendarEvent(
      id: row['id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      title: row['title'] as String? ?? 'Evento',
      notes: details.description,
      eventTimeLabel: details.timeLabel,
      location: details.location,
      latitude: _doubleOrNull(row['latitude']),
      longitude: _doubleOrNull(row['longitude']),
      eventDate: parseDate(row['event_date']),
      endDate: parseDate(row['end_date']),
      sourceKey: sourceKey == null || sourceKey.isEmpty ? null : sourceKey,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class _CalendarEventPhoto {
  const _CalendarEventPhoto({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.photoBucketId,
    required this.photoPath,
    required this.photoDate,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String userId;
  final String photoBucketId;
  final String photoPath;
  final DateTime? photoDate;
  final DateTime createdAt;

  factory _CalendarEventPhoto.fromMap(
    Map<String, dynamic> row, {
    required DateTime? Function(Object?) parseDate,
    required DateTime Function(Object?) parseCreatedAt,
  }) {
    return _CalendarEventPhoto(
      id: row['id'] as String? ?? '',
      eventId: row['event_id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      photoBucketId: (row['photo_bucket_id'] as String?)?.trim() ??
          SupabaseTables.calendarEventPhotosBucket,
      photoPath: (row['photo_path'] as String?)?.trim() ?? '',
      photoDate: parseDate(row['photo_date']),
      createdAt: parseCreatedAt(row['created_at']),
    );
  }
}

class _DayEditorResult {
  const _DayEditorResult({
    required this.photoBytes,
    required this.fileExtension,
    required this.removeCurrentPhoto,
  });

  final Uint8List? photoBytes;
  final String? fileExtension;
  final bool removeCurrentPhoto;

  bool get hasNewPhoto => photoBytes != null && photoBytes!.isNotEmpty;

  bool get hasChanges => removeCurrentPhoto || hasNewPhoto;
}

class _CalendarSession {
  const _CalendarSession({
    required this.client,
    required this.user,
    required this.coupleId,
  });

  final SupabaseClient client;
  final User user;
  final String coupleId;
}
