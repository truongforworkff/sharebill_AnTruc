import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sharebill_antruc/forms.dart';
import 'package:sharebill_antruc/ledger.dart';

void main() {
  final sizes = <(double, double, double)>[
    (320, 568, 1),
    (375, 667, 1),
    (390, 844, 1),
    (402, 874, 1),
    (430, 932, 1),
    (440, 956, 1),
    (844, 390, 1),
    (320, 568, 2),
  ];
  for (final (width, height, scale) in sizes) {
    testWidgets(
      'Bill ${width}x$height text $scale: safe area, keyboard, equal/manual',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, height);
        tester.view.padding = FakeViewPadding(
          top: height > width ? 44 : 0,
          bottom: 34,
          left: height < width ? 44 : 0,
          right: height < width ? 44 : 0,
        );
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewInsets);
        final group = BillGroup(
          id: 'responsive',
          name: 'Nhóm ăn uống và đi chơi cuối tuần',
          creator: 'me',
          treasurer: 'me',
          fundEnabled: false,
          members: [
            const Member('me', 'Bạn'),
            for (var i = 1; i < 10; i++)
              Member('member-$i', 'Nguyễn Hoàng Thành Viên $i'),
          ],
        );
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: ExpensePage(
              group: group,
              actor: 'me',
              save: (change) async => change(group),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final save = find.widgetWithText(FilledButton, 'Thêm bill');
        void checkFooter(double keyboard) {
          expect(save, findsOneWidget);
          final rect = tester.getRect(save);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(width));
          expect(rect.bottom, lessThanOrEqualTo(height - keyboard));
          expect(rect.top, greaterThan(0));
          expect(rect.height, greaterThanOrEqualTo(44));
          expect(tester.takeException(), isNull);
        }

        Future<void> reveal(Finder target, [double delta = 240]) async {
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              target,
              delta,
              scrollable: find.byType(Scrollable).first,
              maxScrolls: 80,
            );
          }
          await Scrollable.ensureVisible(tester.element(target), alignment: .5);
          await tester.pumpAndSettle();
        }

        checkFooter(0);
        final amount = find.byKey(const ValueKey('bill-amount'));
        await reveal(amount);
        await tester.enterText(amount, '100000000');
        await tester.pumpAndSettle();
        checkFooter(0);
        final summary = find.text('10.000.000 đ / người');
        await reveal(summary);
        checkFooter(0);
        final manual = find.text('Tự nhập');
        await reveal(manual, -240);
        await tester.tap(manual);
        await tester.pumpAndSettle();
        final last = find.byKey(const ValueKey('share-member-9'));
        await reveal(last);
        await tester.enterText(last, '12345678');
        final keyboard = height < 500 ? 140.0 : 260.0;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        await reveal(last, -150);
        checkFooter(keyboard);
        final body = find.byType(ListView).first;
        final fieldRect = tester.getRect(last);
        final bodyRect = tester.getRect(body);
        expect(fieldRect.top, greaterThanOrEqualTo(bodyRect.top - 1));
        expect(fieldRect.bottom, lessThanOrEqualTo(bodyRect.bottom + 1));
        expect(tester.widget<TextField>(last).controller!.text, '12345678');
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        checkFooter(0);
        // Invalid input must report an error beside the fixed action, even at the top.
        await reveal(find.byKey(const ValueKey('bill-amount')), -240);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
          tester.widget<MobileFormBody>(find.byType(MobileFormBody)).error,
          isNotNull,
        );
        checkFooter(0);
        expect(group.entries, isEmpty);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('Create and payment actions remain above the keyboard on SE', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final group = BillGroup(
      id: 'g',
      name: 'Nhóm',
      treasurer: 'me',
      members: const [Member('me', 'Bạn'), Member('h', 'Huy')],
    );
    for (final (page, label) in <(Widget, String)>[
      (const CreateGroupPage(), 'Tạo nhóm'),
      (
        PaymentPage(
          group: group,
          actor: 'me',
          receiver: 'h',
          kind: EntryKind.payment,
          save: (change) async => change(group),
        ),
        'Gửi để xác nhận',
      ),
    ]) {
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pumpAndSettle();
      final button = find.widgetWithText(FilledButton, label);
      expect(button, findsOneWidget);
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(308));
      expect(tester.takeException(), isNull);
    }
  });
}
