import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:sharebill_antruc/main.dart';
import 'package:sharebill_antruc/repository.dart';
import 'package:sharebill_antruc/demo.dart';
import 'package:sharebill_antruc/forms.dart';
import 'package:sharebill_antruc/ledger.dart';
import 'package:sharebill_antruc/statement_page.dart';

void main() {
  test('Balances show full VND without rounding', () {
    for (final (amount, text) in [
      (0, '0vnd'),
      (200000, '200.000vnd'),
      (2100000, '2.100.000vnd'),
      (1360000, '1.360.000vnd'),
      (1001000, '1.001.000vnd'),
      (200001, '200.001vnd'),
      (1000001, '1.000.001vnd'),
      (500, '500vnd'),
      (-200000, '−200.000vnd'),
    ]) {
      expect(balanceMoney(amount), text);
    }
  });
  testWidgets('Group shows each member balance and fund only when enabled', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = (await tester.runAsync(
      () => databaseFactoryMemory.openDatabase('widget'),
    ))!;
    final repo = BillRepository(db);
    await tester.runAsync(() async {
      final samples = demoGroups();
      expect(samples.map((g) => g.balances.personal[g.creator]), [
        2100000,
        750000,
        1360000,
      ]);
      for (final g in samples) {
        expect(g.directTransfers.length, g.members.length - 1);
        expect(
          g.directTransfers.every(
            (t) => t.to == g.creator && t.from != g.creator && t.amount > 0,
          ),
          isTrue,
        );
        await repo.create(g);
      }
    });
    await tester.pumpWidget(ShareBillApp(repository: repo));
    await tester.pumpAndSettle();
    expect(find.text('Nhóm của bạn'), findsOneWidget);
    expect(find.text('Chuyện tiền của nhóm'), findsNothing);
    await tester.tap(find.text('Hội ăn ngon • dữ liệu mẫu'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm bill'), findsOneWidget);
    expect(find.text('Chuyện tiền của nhóm'), findsNothing);
    expect(
      tester.getTopLeft(find.byType(ExpansionTile).first).dy,
      greaterThan(
        tester.getBottomLeft(find.widgetWithText(FilledButton, 'Thêm bill')).dy,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Công nợ'), findsNothing);
    expect(find.text('Cần thu'), findsOneWidget);
    expect(find.text('2.100.000vnd'), findsOneWidget);
    expect(find.text('200.000vnd'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('2.100.000vnd')).style!.color,
      const Color(0xff168044),
    );
    expect(
      tester.widget<Text>(find.text('200.000vnd')).style!.color,
      const Color(0xff168044),
    );
    expect(
      tester.widget<Text>(find.text('Cần thu')).style!.color,
      const Color(0xff1c1c1e),
    );
    expect(tester.widget<Text>(find.text('Cần thu')).style!.fontSize, 10);
    expect(
      tester.getTopLeft(find.text('Cần thu')).dx,
      lessThan(tester.getTopLeft(find.text('2.100.000vnd')).dx),
    );
    final ownRow = find.byType(ExpansionTile).first;
    await tester.ensureVisible(ownRow);
    await tester.tap(find.descendant(of: ownRow, matching: find.text('Bạn')));
    await tester.pumpAndSettle();
    expect(find.text('Trả cho Bình'), findsNothing);
    expect(find.text('Thu từ Bình'), findsOneWidget);
    expect(find.text('Thu từ Huy'), findsOneWidget);
    await tester.ensureVisible(find.text('Vì sao có số tiền này?').first);
    await tester.tap(find.text('Vì sao có số tiền này?').first);
    await tester.pumpAndSettle();
    expect(find.text('Số dư ròng đã ghi nhận'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Nhóm của bạn'), findsOneWidget);
    final office = find.text('Ăn trưa văn phòng');
    await tester.ensureVisible(office);
    await tester.tap(office);
    await tester.pumpAndSettle();
    expect(find.text('Ăn trưa văn phòng'), findsOneWidget);
    expect(find.text('Quỹ'), findsNothing);
    expect(find.text('Quỹ chung khả dụng'), findsNothing);
    expect(find.text('150.000vnd'), findsWidgets);
    expect(find.text('750.000vnd'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Với từng người'));
    await tester.pumpAndSettle();
    expect(find.text('470.000vnd'), findsOneWidget);
    expect(find.textContaining('Bạn nợ 0 đ'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tổng quan').last);
    await tester.tap(find.text('Tổng quan').last);
    await tester.pumpAndSettle();
    final members = find.textContaining('Thành viên (');
    await tester.scrollUntilVisible(
      members,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(members);
    await tester.pumpAndSettle();
    expect(find.text('Thành viên & lời mời'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets('Member amounts and details stay relative to the viewer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = (await tester.runAsync(
      () => databaseFactoryMemory.openDatabase('bilateral'),
    ))!;
    final repo = BillRepository(db);
    final g = BillGroup(
      id: 'bilateral',
      name: 'Nhóm đối chiếu',
      treasurer: 'me',
      fundEnabled: false,
      members: [
        Member('me', 'Bạn', accountId: 'local-me'),
        Member('huy', 'Huy'),
        Member('binh', 'Bình'),
      ],
    );
    for (final (id, payer, debtor, amount) in [
      ('lunch', 'huy', 'me', 200000),
      ('coffee', 'me', 'binh', 100000),
      ('other', 'huy', 'binh', 500000),
    ]) {
      g.addExpense(
        id: id,
        actor: 'me',
        title: id,
        amount: amount,
        payer: payer,
        participants: [debtor],
      );
    }
    await tester.runAsync(() => repo.create(g));
    await tester.pumpWidget(ShareBillApp(repository: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhóm đối chiếu'));
    await tester.pumpAndSettle();
    final ownRow = find.byKey(const ValueKey('bilateral-me-balance'));
    final huyRow = find.byKey(const ValueKey('bilateral-huy-balance'));
    final binhRow = find.byKey(const ValueKey('bilateral-binh-balance'));
    expect(
      find.descendant(of: ownRow, matching: find.text('Cần thu')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ownRow, matching: find.text('Cần trả')),
      findsOneWidget,
    );
    final owed = find.descendant(
      of: huyRow,
      matching: find.text('−200.000vnd'),
    );
    expect(owed, findsOneWidget);
    expect(tester.widget<Text>(owed).style!.color, const Color(0xffc62828));
    expect(
      find.descendant(of: binhRow, matching: find.text('100.000vnd')),
      findsOneWidget,
    );
    expect(find.text('700.000vnd'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(of: huyRow, matching: find.text('Huy')));
    await tester.pumpAndSettle();
    expect(find.text('Trả cho Huy'), findsOneWidget);
    expect(find.text('Thu từ Bình'), findsNothing);
    expect(find.text('Ghi trả nợ'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vì sao có số tiền này?'));
    await tester.pumpAndSettle();
    final statement = tester.widget<StatementPage>(find.byType(StatementPage));
    expect(statement.member, 'me');
    expect(statement.counterparty, 'huy');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Đổi vai thử nghiệm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử vai Huy'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: ownRow, matching: find.text('200.000vnd')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: binhRow, matching: find.text('500.000vnd')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: huyRow, matching: find.text('700.000vnd')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets(
    'Center create button works from empty home and preserves groups',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = (await tester.runAsync(
        () => databaseFactoryMemory.openDatabase('create-group'),
      ))!;
      final repo = BillRepository(db);
      await tester.pumpWidget(ShareBillApp(repository: repo));
      await tester.pumpAndSettle();
      final center = find.text('Tạo nhóm');
      expect(tester.getCenter(center).dx, closeTo(160, 1));
      await tester.tap(center);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(repo.groups), isEmpty);
      await tester.tap(center);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Hội ăn trưa');
      await tester.tap(find.widgetWithText(FilledButton, 'Tạo nhóm'));
      await tester.pumpAndSettle();
      expect(find.text('Hội ăn trưa'), findsOneWidget);
      expect(find.text('Thêm bill'), findsOneWidget);
      expect(find.text('0Đ'), findsWidgets);
      expect(find.text('Đã cân bằng'), findsNothing);
      expect(find.text('Chuyện tiền của nhóm'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Nhóm'));
      await tester.pumpAndSettle();
      expect(find.text('Nhóm của bạn'), findsOneWidget);
      expect(find.text('Hội ăn trưa'), findsOneWidget);
      expect(find.text('Chuyện tiền của nhóm'), findsNothing);
      final saved = (await tester.runAsync(repo.groups))!;
      expect(saved.single.name, 'Hội ăn trưa');
      expect(saved.single.entries, isEmpty);
      expect(saved.single.balances.cash, 0);
      expect(saved.single.fundEnabled, isFalse);
      expect(find.text('Quỹ'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(ShareBillApp(repository: repo));
      await tester.pumpAndSettle();
      expect(find.text('Nhóm của bạn'), findsOneWidget);
      expect(find.text('Hội ăn trưa'), findsOneWidget);
      expect(find.text('Chuyện tiền của nhóm'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );
}
