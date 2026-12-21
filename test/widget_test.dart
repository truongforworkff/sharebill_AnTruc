import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:sharebill_antruc/main.dart';
import 'package:sharebill_antruc/repository.dart';
import 'package:sharebill_antruc/demo.dart';
import 'package:sharebill_antruc/forms.dart';

void main() {
  test('Compact balances preserve exact dong amounts', () {
    for (final (amount, text) in [
      (0, '0Đ'),
      (200000, '200k'),
      (2100000, '2,1tr'),
      (1360000, '1,36tr'),
      (1001000, '1,001tr'),
      (200001, '200.001 đ'),
      (1000001, '1.000.001 đ'),
      (500, '500 đ'),
      (-200000, '−200k'),
    ]) {
      expect(compactMoney(amount), text);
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
    expect(find.text('Cần thu 2,1tr'), findsOneWidget);
    expect(find.text('−200k'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Cần thu 2,1tr')).style!.color,
      const Color(0xff168044),
    );
    expect(
      tester.widget<Text>(find.text('−200k')).style!.color,
      const Color(0xffc62828),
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
    expect(find.text('−150k'), findsWidgets);
    expect(find.text('Cần thu 750k'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Tổng quan').last);
    await tester.tap(find.text('Tổng quan').last);
    await tester.pumpAndSettle();
    final members = find.textContaining('Cả nhóm ·');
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
