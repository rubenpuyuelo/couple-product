import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../controllers/wishlist_controller.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../../../shared/presentation/widgets/plan_location_picker.dart';
import '../forms/wishlist_item_form_result.dart';
import '../forms/wishlist_schedule_form_result.dart';
import '../mappers/wishlist_calendar_description.dart';
import '../mappers/wishlist_saved_locations_mapper.dart';
import '../theme/wishlist_visual_tokens.dart';
import '../widgets/wishlist_background.dart';
import '../widgets/wishlist_content_widgets.dart';
import '../widgets/wishlist_plan_jar.dart';
import '../sheets/create_wishlist_item_sheet.dart';
import '../sheets/schedule_wishlist_item_sheet.dart';

class WishlistPage extends ConsumerStatefulWidget {
  const WishlistPage({super.key});

  @override
  ConsumerState<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends ConsumerState<WishlistPage> {
  Future<void> _openAddSheet(WishlistCategory category) async {
    final draft = await showModalBottomSheet<WishlistItemFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CreateWishlistItemSheet(category: category),
    );

    if (draft == null) {
      return;
    }

    await _createWishlistItem(draft);
  }

  Future<void> _createWishlistItem(WishlistItemFormResult draft) async {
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
    final draft = await showModalBottomSheet<WishlistScheduleFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ScheduleWishlistItemSheet(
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
    WishlistScheduleFormResult draft,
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
    final savedLocations = planSavedLocationsFromWishlist(planningState);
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
