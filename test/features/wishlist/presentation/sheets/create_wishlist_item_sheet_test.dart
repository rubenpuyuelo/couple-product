import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/presentation/forms/wishlist_item_form_result.dart';
import 'package:couple_product/features/wishlist/presentation/sheets/create_wishlist_item_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CreateWishlistItemSheet', () {
    testWidgets('cancel returns null', (tester) async {
      final result = await _openSheetAndAct<WishlistItemFormResult>(
        tester,
        const CreateWishlistItemSheet(category: WishlistCategory.food),
        () async {
          await tester.tap(find.byTooltip('Cancelar'));
        },
      );

      expect(result, isNull);
    });

    testWidgets('empty title does not confirm', (tester) async {
      var completed = false;
      await _pumpSheetHost<WishlistItemFormResult>(
        tester,
        const CreateWishlistItemSheet(category: WishlistCategory.food),
        onResult: (_) => completed = true,
      );

      await tester.tap(find.text('Guardar'));
      await tester.pump();

      expect(completed, isFalse);
      expect(find.text('El titulo es obligatorio.'), findsOneWidget);
    });

    testWidgets('valid result keeps title and category', (tester) async {
      final result = await _openSheetAndAct<WishlistItemFormResult>(
        tester,
        const CreateWishlistItemSheet(category: WishlistCategory.movies),
        () async {
          await tester.enterText(find.byType(TextField).first, '  Serie  ');
          await tester.tap(find.text('Guardar'));
        },
      );

      expect(result, isNotNull);
      expect(result!.title, 'Serie');
      expect(result.category, WishlistCategory.movies);
    });
  });
}

Future<T?> _openSheetAndAct<T>(
  WidgetTester tester,
  Widget sheet,
  Future<void> Function() act,
) async {
  Future<T?>? future;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              future = showModalBottomSheet<T>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: Colors.transparent,
                builder: (_) => sheet,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await act();
  await tester.pumpAndSettle();
  return await future!;
}

Future<void> _pumpSheetHost<T>(
  WidgetTester tester,
  Widget sheet, {
  required ValueChanged<T?> onResult,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              showModalBottomSheet<T>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: Colors.transparent,
                builder: (_) => sheet,
              ).then(onResult);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}
