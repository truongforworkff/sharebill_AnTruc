import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:sharebill_antruc/chat_page.dart';
import 'package:sharebill_antruc/ledger.dart';
import 'package:sharebill_antruc/repository.dart';

BillGroup group(String id) => BillGroup(
  id: id,
  name: 'Nhóm $id',
  treasurer: 'me',
  members: const [
    Member('me', 'Bạn', accountId: 'local-me'),
    Member('huy', 'Huy', accountId: 'huy-account'),
    Member('guest', 'Huy'),
  ],
);

class FailingRepository extends BillRepository {
  bool failNext = true;
  FailingRepository(super.database);
  @override
  Future<void> update(String id, void Function(BillGroup) change) {
    if (failNext) {
      failNext = false;
      return Future.error(Exception('Disk unavailable'));
    }
    return super.update(id, change);
  }
}

void main() {
  test(
    'Chat validates sender, keeps membership identity and reads old data',
    () {
      final g = group('a'), old = g.toJson()..remove('messages');
      expect(BillGroup.fromJson(old).messages, isEmpty);
      expect(
        () => g.sendMessage(id: 'x', actor: 'outsider', text: 'Hello'),
        throwsA(isA<RuleError>()),
      );
      expect(
        () => g.sendMessage(id: 'x', actor: 'guest', text: 'Hello'),
        throwsA(isA<RuleError>()),
      );
      expect(
        () => g.sendMessage(id: 'x', actor: 'me', text: '  \n '),
        throwsA(isA<RuleError>()),
      );
      expect(
        () => g.sendMessage(id: 'x', actor: 'me', text: 'a' * 2001),
        throwsA(isA<RuleError>()),
      );
      g.sendMessage(id: 'x', actor: 'huy', text: '  Đi ăn nhé 😄\nLúc 7h  ');
      g.sendMessage(id: 'x', actor: 'huy', text: 'Đi ăn nhé 😄\nLúc 7h');
      expect(g.messages.length, 1);
      expect(
        () => g.sendMessage(id: 'x', actor: 'me', text: 'Khác'),
        throwsA(isA<RuleError>()),
      );
      final token = g.createInvite('me', memberId: 'guest');
      expect(g.guestMember(token).id, 'guest');
      g.claimProfile(token, 'other-huy');
      g.sendMessage(id: 'y', actor: 'guest', text: 'Mình là Huy mới');
      final saved = BillGroup.fromJson(g.toJson());
      expect(saved.messages.map((m) => m.senderId), ['huy', 'guest']);
      expect(saved.messages.first.text, 'Đi ăn nhé 😄\nLúc 7h');
      expect(saved.entries, isEmpty);
      expect(saved.balances.cash, 0);
    },
  );

  test(
    'Chat persists per group, retry does not duplicate or alter money',
    () async {
      final db = await databaseFactoryMemory.openDatabase('chat-store');
      final repo = BillRepository(db);
      await repo.create(group('a'));
      await repo.create(group('b'));
      await Future.wait(
        List.generate(
          2,
          (_) => repo.update(
            'a',
            (g) => g.sendMessage(id: 'same', actor: 'me', text: 'Chốt 7h nhé'),
          ),
        ),
      );
      final loaded = await BillRepository(db).groups();
      expect(loaded.firstWhere((g) => g.id == 'a').messages.length, 1);
      expect(loaded.firstWhere((g) => g.id == 'b').messages, isEmpty);
      expect(
        loaded.every((g) => g.entries.isEmpty && g.balances.cash == 0),
        isTrue,
      );
      await db.close();
    },
  );

  testWidgets(
    'Chat sends, changes demo role and stays usable above keyboard at 320px',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final db = (await tester.runAsync(
        () => databaseFactoryMemory.openDatabase('chat-ui'),
      ))!;
      final repo = BillRepository(db);
      await tester.runAsync(() async {
        await repo.create(group('a'));
        await repo.create(group('b'));
      });
      Widget screen(String id) => MaterialApp(
        home: ChatPage(
          key: ValueKey(id),
          repository: repo,
          groupId: id,
          actor: 'me',
        ),
      );
      await tester.pumpWidget(screen('a'));
      await tester.pumpAndSettle();
      expect(find.text('Hẹn kèo đầu tiên nhé!'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Tối nay đi ăn nhé 😄');
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byTooltip('Gửi tin nhắn')).bottom,
        lessThanOrEqualTo(480),
      );
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(find.text('Tối nay đi ăn nhé 😄'), findsOneWidget);
      expect(
        find.byType(TextField).evaluate().single.widget,
        isA<TextField>().having((x) => x.controller!.text, 'cleared draft', ''),
      );
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Đổi vai thử nghiệm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thử vai Huy').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Có mình nha');
      await tester.pump();
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(find.text('Có mình nha'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(screen('b'));
      await tester.pumpAndSettle();
      expect(find.text('Có mình nha'), findsNothing);
      await tester.pumpWidget(screen('a'));
      await tester.pumpAndSettle();
      expect(find.text('Có mình nha'), findsOneWidget);
      expect(find.text('Tối nay đi ăn nhé 😄'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );

  testWidgets('Failed save preserves draft and retry stores one message', (
    tester,
  ) async {
    final db = (await tester.runAsync(
      () => databaseFactoryMemory.openDatabase('chat-retry'),
    ))!;
    final repo = FailingRepository(db);
    await tester.runAsync(() => repo.create(group('a')));
    await tester.pumpWidget(
      MaterialApp(
        home: ChatPage(repository: repo, groupId: 'a', actor: 'me'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Tin nhắn cần giữ');
    await tester.pump();
    await tester.tap(find.byTooltip('Gửi tin nhắn'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa lưu được tin nhắn.'), findsOneWidget);
    expect(
      (tester.widget<TextField>(find.byType(TextField))).controller!.text,
      'Tin nhắn cần giữ',
    );
    await tester.tap(find.byTooltip('Gửi tin nhắn'));
    await tester.pumpAndSettle();
    final saved = (await tester.runAsync(repo.groups))!.single;
    expect(saved.messages.single.text, 'Tin nhắn cần giữ');
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}
