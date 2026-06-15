import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_item.dart';
import 'package:couple_product/features/wishlist/presentation/forms/wishlist_schedule_form_result.dart';
import 'package:couple_product/features/wishlist/presentation/sheets/schedule_wishlist_item_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScheduleWishlistItemSheet', () {
    testWidgets('initial values are shown', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScheduleWishlistItemSheet(
              item: _item(notes: 'Nota inicial'),
              savedLocations: const [],
            ),
          ),
        ),
      );

      expect(find.text('Plan bonito'), findsOneWidget);
      expect(find.text('Nota inicial'), findsOneWidget);
      expect(find.text('Lugar'), findsOneWidget);
      expect(find.text('Descripcion opcional'), findsOneWidget);
    });

    testWidgets('result preserves date, time and location', (tester) async {
      final before = DateUtils.dateOnly(DateTime.now());
      final result = await _openSheetAndAct<WishlistScheduleFormResult>(
        tester,
        ScheduleWishlistItemSheet(
          item: _item(notes: 'Nota inicial'),
          savedLocations: const [],
        ),
        () async {
          await tester.enterText(find.byType(TextField).first, 'Casa');
          await tester.tap(find.text('Anadir al calendario'));
        },
      );
      final after = DateUtils.dateOnly(DateTime.now());

      expect(result, isNotNull);
      expect(result!.location, 'Casa');
      expect(result.notes, 'Nota inicial');
      final resultDate = DateUtils.dateOnly(result.date);
      expect(resultDate.isBefore(before), isFalse);
      expect(resultDate.isAfter(after), isFalse);
      expect(result.eventTime.hour, inInclusiveRange(0, 23));
      expect(result.eventTime.minute, inInclusiveRange(0, 59));
    });

    testWidgets('cancel returns null', (tester) async {
      final result = await _openSheetAndAct<WishlistScheduleFormResult>(
        tester,
        ScheduleWishlistItemSheet(
          item: _item(),
          savedLocations: const [],
        ),
        () async {
          await tester.tap(find.byTooltip('Cancelar'));
        },
      );

      expect(result, isNull);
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

WishlistItem _item({String? notes}) {
  return WishlistItem(
    id: 'item-id',
    userId: 'user-id',
    category: WishlistCategory.plans,
    title: 'Plan bonito',
    notes: notes,
    plannedEventId: null,
    plannedFor: null,
    createdAt: DateTime.utc(2026, 6, 1),
  );
}
