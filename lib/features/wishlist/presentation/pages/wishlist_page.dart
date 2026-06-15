import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../controllers/wishlist_controller.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../../../shared/presentation/widgets/plan_location_picker.dart';
import '../mappers/wishlist_calendar_description.dart';
import '../theme/wishlist_visual_tokens.dart';
import '../widgets/wishlist_background.dart';
import '../widgets/wishlist_content_widgets.dart';
import '../widgets/wishlist_form_components.dart';
import '../widgets/wishlist_plan_jar.dart';

class WishlistPage extends ConsumerStatefulWidget {
  const WishlistPage({super.key});

  @override
  ConsumerState<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends ConsumerState<WishlistPage> {
  Future<void> _openAddSheet(WishlistCategory category) async {
    final draft = await showModalBottomSheet<_WishlistDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _WishlistItemSheet(category: category),
    );

    if (draft == null) {
      return;
    }

    await _createWishlistItem(draft);
  }

  Future<void> _createWishlistItem(_WishlistDraft draft) async {
    final title = draft.title.trim();
    if (title.isEmpty) {
      return;
    }

    try {
      await ref.read(wishlistControllerProvider.notifier).createItem(
            category: draft.category,
            title: title,
            notes: draft.notes,
          );
    } catch (error) {
      _showError('No se pudo guardar: $error');
    }
  }

  Future<void> _deleteWishlistItem(WishlistItem item) async {
    try {
      await ref.read(wishlistControllerProvider.notifier).deleteItem(item);
    } catch (error) {
      _showError('No se pudo borrar: $error');
    }
  }

  Future<void> _openScheduleSheet(
    WishlistItem item,
    List<PlanSavedLocation> savedLocations,
  ) async {
    final draft = await showModalBottomSheet<_WishlistScheduleDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ScheduleWishlistSheet(
        item: item,
        savedLocations: savedLocations,
      ),
    );

    if (draft == null) {
      return;
    }

    await _scheduleWishlistItem(item, draft);
  }

  Future<void> _scheduleWishlistItem(
    WishlistItem item,
    _WishlistScheduleDraft draft,
  ) async {
    final description = wishlistCalendarDescriptionFor(
      item: item,
      draftNotes: draft.notes,
    );

    try {
      await ref.read(wishlistControllerProvider.notifier).scheduleItem(
            item: item,
            schedule: WishlistSchedule(
              date: draft.date,
              hour: draft.eventTime.hour,
              minute: draft.eventTime.minute,
              location: draft.location,
              notes: draft.notes,
              description: description,
              latitude: draft.mapSelection?.latitude,
              longitude: draft.mapSelection?.longitude,
            ),
          );

      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.planCreated,
        title: 'Nuevo plan',
        body: '${item.title} - ${DateFormat('d MMM', 'es').format(draft.date)}',
        route: AppRoutes.calendar,
      );
    } catch (error) {
      _showError('No se pudo anadir al calendario: $error');
    }
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wishlistState = ref.watch(wishlistControllerProvider);
    if (wishlistState.isInitialLoading) {
      return const SharedLoadingState(
        title: 'Cargando wishlist',
        message: 'Preparando vuestras ideas...',
        icon: Icons.favorite_border_rounded,
        accentColor: WishlistPalette.caramel,
      );
    }

    final loadError = wishlistState.loadError;
    if (loadError != null) {
      return WishlistCenteredState(
        icon: Icons.error_outline_rounded,
        title: 'Wishlist no disponible',
        message: '$loadError',
      );
    }

    if (!wishlistState.isRepositoryAvailable) {
      return const WishlistCenteredState(
        icon: Icons.cloud_off_outlined,
        title: 'Supabase no configurado',
        message: 'Arranca la app con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.',
      );
    }

    if (wishlistState.streamError != null) {
      return const WishlistCenteredState(
        icon: Icons.table_rows_outlined,
        title: 'Falta preparar la wishlist',
        message: 'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
      );
    }

    if (wishlistState.isItemsLoading) {
      return const SharedLoadingState(
        title: 'Cargando wishlist',
        message: 'Ordenando comidas, pelis y planes...',
        icon: Icons.playlist_add_rounded,
        accentColor: WishlistPalette.caramel,
      );
    }

    final planningState = wishlistState.planningState;
    final savedLocations = _planSavedLocationsFromWishlist(planningState);
    final items = wishlistState.items;

    return Stack(
      children: <Widget>[
        const WishlistBackground(),
        SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const WishlistHeader(),
                    const SizedBox(height: 22),
                    WishlistPlanJar(items: items),
                    const SizedBox(height: 18),
                    for (final category in WishlistCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: WishlistSection(
                          category: category,
                          isSaving: wishlistState.isSaving,
                          isPlanned: planningState.isPlanned,
                          items: items
                              .where((item) => item.category == category)
                              .toList(),
                          onAdd: () => _openAddSheet(category),
                          onSchedule: (item) => _openScheduleSheet(
                            item,
                            savedLocations,
                          ),
                          onDelete: _deleteWishlistItem,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WishlistItemSheet extends StatefulWidget {
  const _WishlistItemSheet({required this.category});

  final WishlistCategory category;

  @override
  State<_WishlistItemSheet> createState() => _WishlistItemSheetState();
}

class _WishlistItemSheetState extends State<_WishlistItemSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    if (_submitting) {
      return;
    }
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El titulo es obligatorio.')),
      );
      return;
    }

    setState(() => _submitting = true);
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _WishlistDraft(
        category: widget.category,
        title: title,
        notes: _notesController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LeatherPaperSheet(
      title: widget.category.addLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WishlistTextField(
            controller: _titleController,
            label: 'Titulo',
            icon: widget.category.icon,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 12),
          WishlistTextField(
            controller: _notesController,
            label: 'Notas opcionales',
            icon: Icons.notes_rounded,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 18),
          LeatherWideButton(
            onPressed: _submitting ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

class _ScheduleWishlistSheet extends StatefulWidget {
  const _ScheduleWishlistSheet({
    required this.item,
    required this.savedLocations,
  });

  final WishlistItem item;
  final List<PlanSavedLocation> savedLocations;

  @override
  State<_ScheduleWishlistSheet> createState() => _ScheduleWishlistSheetState();
}

class _ScheduleWishlistSheetState extends State<_ScheduleWishlistSheet> {
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  PlanMapSelection? _mapSelection;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _locationController = TextEditingController();
    _notesController = TextEditingController(text: widget.item.notes ?? '');
    _selectedDate = DateTime.now();
    final now = TimeOfDay.now();
    _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
  }

  @override
  void dispose() {
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025, 12),
      lastDate: DateTime(DateTime.now().year + 10, 12, 31),
      builder: (context, child) => WishlistPickerTheme(child: child),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) => WishlistPickerTheme(child: child),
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
    if (_locationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El lugar es obligatorio.')),
      );
      return;
    }

    setState(() => _submitting = true);
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _WishlistScheduleDraft(
        date: _selectedDate,
        eventTime: _selectedTime,
        location: _locationController.text,
        notes: _notesController.text,
        mapSelection: _mapSelection,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LeatherPaperSheet(
      title: widget.item.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: PickerButton(
                  icon: Icons.date_range_outlined,
                  assetIcon: AppIconAssets.elegirFecha,
                  label: DateFormat('dd/MM/yyyy').format(_selectedDate),
                  onPressed: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PickerButton(
                  icon: Icons.schedule_rounded,
                  label: _selectedTime.format(context),
                  onPressed: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          WishlistTextField(
            controller: _locationController,
            label: 'Lugar',
            icon: Icons.place_outlined,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          PickerButton(
            icon: Icons.add_location_alt_outlined,
            assetIcon: AppIconAssets.precisionUbicacion,
            label: _mapSelection == null
                ? 'Elegir posicion en mapa'
                : 'Posicion guardada',
            onPressed: _pickMapPosition,
          ),
          const SizedBox(height: 12),
          WishlistTextField(
            controller: _notesController,
            label: 'Descripcion opcional',
            icon: Icons.notes_outlined,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 18),
          LeatherWideButton(
            onPressed: _submitting ? null : _save,
            icon: const Icon(Icons.event_available_rounded),
            label: const Text('Anadir al calendario'),
          ),
        ],
      ),
    );
  }
}

List<PlanSavedLocation> _planSavedLocationsFromWishlist(
  WishlistPlanningState planningState,
) {
  return planningState.savedLocations
      .map(
        (location) => PlanSavedLocation(
          label: location.label,
          detail: location.detail,
          selection: PlanMapSelection(
            latitude: location.latitude,
            longitude: location.longitude,
          ),
        ),
      )
      .toList(growable: false);
}

class _WishlistDraft {
  const _WishlistDraft({
    required this.category,
    required this.title,
    required this.notes,
  });

  final WishlistCategory category;
  final String title;
  final String notes;
}

class _WishlistScheduleDraft {
  const _WishlistScheduleDraft({
    required this.date,
    required this.eventTime,
    required this.location,
    required this.notes,
    required this.mapSelection,
  });

  final DateTime date;
  final TimeOfDay eventTime;
  final String location;
  final String notes;
  final PlanMapSelection? mapSelection;
}
