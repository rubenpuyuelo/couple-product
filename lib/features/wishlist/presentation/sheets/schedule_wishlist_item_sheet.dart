import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_icon_assets.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../../shared/presentation/widgets/plan_location_picker.dart';
import '../forms/wishlist_schedule_form_result.dart';
import '../widgets/wishlist_form_components.dart';

class ScheduleWishlistItemSheet extends StatefulWidget {
  const ScheduleWishlistItemSheet({
    required this.item,
    required this.savedLocations,
    super.key,
  });

  final WishlistItem item;
  final List<PlanSavedLocation> savedLocations;

  @override
  State<ScheduleWishlistItemSheet> createState() =>
      _ScheduleWishlistItemSheetState();
}

class _ScheduleWishlistItemSheetState extends State<ScheduleWishlistItemSheet> {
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
      WishlistScheduleFormResult(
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
