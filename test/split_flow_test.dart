import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sharebill_antruc/forms.dart';
import 'package:sharebill_antruc/ledger.dart';

void main() {
  testWidgets(
    'Manual bill keeps typed amounts, rejects mismatch and saves exact shares at 320px',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final group = BillGroup(
        id: 'drinks',
        name: 'Nước uống',
        treasurer: 'b',
        creator: 'me',
        fundEnabled: false,
        members: const [
          Member('me', 'Bạn'),
          Member('h', 'Huy'),
          Member('b', 'Bình'),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ExpensePage(
            group: group,
            actor: 'h',
            save: (change) async => change(group),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> reveal(Finder target, [double delta = 250]) async {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            target,
            delta,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
        await tester.pumpAndSettle();
      }

      final amount = find.widgetWithText(TextField, 'Số tiền (VND)');
      await reveal(amount);
      await tester.enterText(amount, '135000');
      final mode = find.widgetWithText(ChoiceChip, 'Nhập tiền từng người');
      await reveal(mode);
      await tester.tap(mode);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(mode).selected, isTrue);
      final title = find.widgetWithText(TextField, 'Ăn gì, chơi ở đâu?');
      await reveal(title);
      await tester.enterText(title, 'Trà sữa');
      for (final (id, value) in [
        ('me', '30000'),
        ('h', '45000'),
        ('b', '50000'),
      ]) {
        final field = find.byKey(ValueKey('share-$id'));
        await reveal(field);
        await tester.enterText(field, value);
      }
      await tester.pumpAndSettle();
      await reveal(find.textContaining('Còn thiếu 10.000 đ'));
      expect(find.textContaining('Còn thiếu 10.000 đ'), findsOneWidget);
      final save = find.text('Chốt khoản chi');
      await reveal(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(group.entries, isEmpty);
      expect(
        find.text('Tổng phần chia phải bằng tổng tiền bill.'),
        findsOneWidget,
      );
      final last = find.byKey(const ValueKey('share-b'));
      await reveal(last, -250);
      await tester.enterText(last, '60000');
      final equal = find.widgetWithText(ChoiceChip, 'Chia đều');
      await reveal(equal, -250);
      await tester.tap(equal);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(equal).selected, isTrue);
      await tester.tap(mode);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(mode).selected, isTrue);
      await reveal(last);
      expect(tester.widget<TextField>(last).controller!.text, '60000');
      await reveal(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(group.entries.single.actor, 'h');
      expect(group.entries.single.payer, 'me');
      expect(group.entries.single.shares, {
        'me': 30000,
        'h': 45000,
        'b': 60000,
      });
      expect(group.balances.personal['h'], -45000);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
