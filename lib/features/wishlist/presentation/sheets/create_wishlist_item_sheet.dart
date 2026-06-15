import 'package:flutter/material.dart';

import '../../domain/entities/wishlist_category.dart';
import '../forms/wishlist_item_form_result.dart';
import '../theme/wishlist_visual_tokens.dart';
import '../widgets/wishlist_form_components.dart';

class CreateWishlistItemSheet extends StatefulWidget {
  const CreateWishlistItemSheet({required this.category, super.key});

  final WishlistCategory category;

  @override
  State<CreateWishlistItemSheet> createState() =>
      _CreateWishlistItemSheetState();
}

class _CreateWishlistItemSheetState extends State<CreateWishlistItemSheet> {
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
      WishlistItemFormResult(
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
