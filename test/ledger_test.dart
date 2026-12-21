import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sharebill_antruc/ledger.dart';

BillGroup fixture() => BillGroup(
  id: 'g',
  name: 'Nhóm',
  treasurer: 'me',
  members: const [
    Member('me', 'Bạn', accountId: 'me-account'),
    Member('h1', 'Huy'),
    Member('h2', 'Huy'),
  ],
);
void main() {
  test(
    'Creator collects repeated meals and preserves identity across storage',
    () {
      final g = BillGroup(
        id: 'shared-meals',
        name: 'Ăn chung',
        creator: 'm0',
        treasurer: 'm5',
        fundEnabled: false,
        members: List.generate(6, (i) => Member('m$i', 'Người $i')),
      );
      for (final (id, amount) in [('lunch', 600000), ('dinner', 300000)]) {
        g.addExpense(
          id: id,
          actor: 'm2',
          title: id,
          amount: amount,
          payer: g.creator,
          participants: g.members.map((m) => m.id).toList(),
        );
      }
      expect(g.directTransfers.length, 5);
      expect(
        g.directTransfers.every((t) => t.to == 'm0' && t.amount == 150000),
        isTrue,
      );
      expect(g.balances.personal['m0'], 750000);
      final saved = BillGroup.fromJson(
        jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
      );
      expect(saved.creator, 'm0');
      expect(saved.treasurer, 'm5');
      saved.request(
        id: 'part',
        kind: EntryKind.payment,
        actor: 'm1',
        receiver: 'm0',
        amount: 50000,
      );
      expect(saved.balances.personal['m0'], 750000);
      saved.review('part', 'm0', accept: true);
      expect(
        saved.directTransfers.firstWhere((t) => t.from == 'm1').amount,
        100000,
      );
      expect(saved.balances.personal['m0'], 700000);
      saved.request(
        id: 'full',
        kind: EntryKind.payment,
        actor: 'm2',
        receiver: 'm0',
        amount: 150000,
      );
      saved.review('full', 'm0', accept: true);
      expect(saved.balances.personal['m2'], 0);
      expect(saved.directTransfers.any((t) => t.from == 'm2'), isFalse);
      saved.addExpense(
        id: 'other',
        actor: 'm2',
        title: 'Người khác ứng',
        amount: 600000,
        payer: 'm3',
        participants: saved.members.map((m) => m.id).toList(),
      );
      expect(
        saved.directTransfers.firstWhere((t) => t.from == 'm3').amount,
        50000,
      );
      expect(
        saved.directTransfers
            .where((t) => t.to == 'm3')
            .fold<int>(0, (s, t) => s + t.amount),
        400000,
      );
      final legacy = g.toJson()..remove('creator');
      expect(BillGroup.fromJson(legacy).creator, 'm5');
      expect(
        () => BillGroup.fromJson({...legacy, 'creator': 'missing'}),
        throwsA(isA<RuleError>()),
      );
    },
  );
  test(
    'Custom shares persist and drive balances, statements, offsets and payments',
    () {
      final g = BillGroup(
        id: 'custom',
        name: 'Nước uống',
        treasurer: 'me',
        members: fixture().members,
        fundEnabled: false,
      );
      final custom = {'me': 30000, 'h1': 45000, 'h2': 60000};
      g.addExpense(
        id: 'a',
        actor: 'me',
        title: 'Trà sữa',
        amount: 135000,
        payer: 'me',
        participants: ['me', 'h1', 'h2'],
        customShares: custom,
      );
      custom['h1'] = 1;
      expect(g.entries.single.shares, {'me': 30000, 'h1': 45000, 'h2': 60000});
      expect(g.balances.personal, {'me': 105000, 'h1': -45000, 'h2': -60000});
      expect(g.statement('h1').single.delta, -45000);
      final copy = BillGroup.fromJson(
        jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
      );
      expect(copy.entries.single.customShares, g.entries.single.customShares);
      copy.request(
        id: 'pay',
        kind: EntryKind.payment,
        actor: 'h1',
        receiver: 'me',
        amount: 15000,
      );
      expect(
        copy.directTransfers.firstWhere((t) => t.from == 'h1').amount,
        45000,
      );
      copy.review('pay', 'me', accept: true);
      expect(
        copy.directTransfers.firstWhere((t) => t.from == 'h1').amount,
        30000,
      );
      copy.addExpense(
        id: 'opposite',
        actor: 'h1',
        title: 'Trả hộ',
        amount: 10000,
        payer: 'h1',
        participants: ['me'],
      );
      expect(
        copy.directTransfers.firstWhere((t) => t.from == 'h1').amount,
        20000,
      );
      expect(copy.statement('h1').last.balance, -20000);
      expect(allocateShares(1, ['a', 'b'], {'a': 0, 'b': 1}), {'a': 0, 'b': 1});
      expect(allocateShares(5, ['a', 'b']), {'a': 3, 'b': 2});
      for (final bad in <Map<String, int>>[
        {},
        {'me': 135000},
        {'me': 30000, 'h1': 45000, 'h2': 60000, 'other': 0},
        {'me': -1, 'h1': 45001, 'h2': 90000},
        {'me': 30000, 'h1': 45000, 'h2': 50000},
      ]) {
        expect(
          () => g.addExpense(
            id: 'invalid',
            actor: 'me',
            title: 'Không hợp lệ',
            amount: 135000,
            payer: 'me',
            participants: ['me', 'h1', 'h2'],
            customShares: bad,
          ),
          throwsA(isA<RuleError>()),
        );
      }
      expect(g.entries.length, 1);
      final old = fixture().toJson();
      expect(BillGroup.fromJson(old).entries, isEmpty);
    },
  );
  test('Review retains custom distribution and full-group fund rule', () {
    final g = fixture();
    g.request(
      id: 'deposit',
      kind: EntryKind.deposit,
      actor: 'me',
      receiver: fundId,
      amount: 200000,
    );
    g.review('deposit', 'me', accept: true);
    g.addExpense(
      id: 'fund-expense',
      actor: 'h1',
      title: 'Nước cả nhóm',
      amount: 135000,
      payer: fundId,
      participants: ['me', 'h1', 'h2'],
      customShares: {'me': 30000, 'h1': 45000, 'h2': 60000},
    );
    expect(g.entries.last.status, EntryStatus.pending);
    g.review('fund-expense', 'me', accept: true);
    expect(g.entries.last.shares['h1'], 45000);
    expect(g.balances.cash, 65000);
    expect(g.directTransfers, isEmpty);
  });

  test(
    'No-fund full-group bills accumulate, offset and subtract confirmed payments',
    () {
      final g = BillGroup(
        id: 'no-fund',
        name: 'Ăn trưa',
        treasurer: 'me',
        members: fixture().members,
        fundEnabled: false,
      );
      void meal(String id, String payer, int amount) => g.addExpense(
        id: id,
        actor: 'me',
        title: 'Bữa ăn',
        amount: amount,
        payer: payer,
        participants: ['me', 'h1', 'h2'],
      );
      meal('a', 'h1', 300000);
      meal('b', 'h1', 150000);
      expect(g.entries.every((e) => !e.fundExpense), isTrue);
      expect(
        g.directTransfers.firstWhere((t) => t.from == 'me').amount,
        150000,
      );
      meal('c', 'me', 60000);
      expect(
        g.directTransfers.firstWhere((t) => t.from == 'me').amount,
        130000,
      );
      g.request(
        id: 'pay',
        kind: EntryKind.payment,
        actor: 'me',
        receiver: 'h1',
        amount: 30000,
      );
      expect(
        g.directTransfers.firstWhere((t) => t.from == 'me').amount,
        130000,
      );
      g.review('pay', 'h1', accept: true);
      expect(
        g.directTransfers.firstWhere((t) => t.from == 'me').amount,
        100000,
      );
      expect(g.balances.cash, 0);
      expect(g.balances.liability, 0);
      expect(() => meal('invalid', fundId, 100000), throwsA(isA<RuleError>()));
      expect(
        () => g.request(
          id: 'deposit',
          kind: EntryKind.deposit,
          actor: 'me',
          receiver: fundId,
          amount: 1000,
        ),
        throwsA(isA<RuleError>()),
      );
      expect(
        () => g.request(
          id: 'refund',
          kind: EntryKind.refund,
          actor: 'me',
          receiver: 'h1',
          amount: 1000,
        ),
        throwsA(isA<RuleError>()),
      );
      final reopened = BillGroup.fromJson(
        jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
      );
      expect(reopened.fundEnabled, isFalse);
      expect(
        reopened.directTransfers.firstWhere((t) => t.from == 'me').amount,
        100000,
      );
      final old = fixture().toJson()..remove('fundEnabled');
      expect(BillGroup.fromJson(old).fundEnabled, isTrue);
    },
  );
  test('IDs can be created without platform-specific shift overflow', () {
    expect(newId(), isNotEmpty);
    expect(newId(), isNot(newId()));
  });
  test('Integer split preserves total and rejects duplicates', () {
    expect(splitEqually(100000, ['a', 'b', 'c']), {
      'a': 33334,
      'b': 33333,
      'c': 33333,
    });
    expect(() => splitEqually(1, ['a', 'a']), throwsA(isA<RuleError>()));
  });
  test('Both directions stay separate; pending/confirmed partial payments', () {
    final g = fixture();
    g.addExpense(
      id: 'a',
      actor: 'me',
      title: 'Meal',
      amount: 200000,
      payer: 'h1',
      participants: ['me'],
    );
    g.addExpense(
      id: 'b',
      actor: 'me',
      title: 'Meal 2',
      amount: 150000,
      payer: 'me',
      participants: ['h2'],
    );
    expect(g.directTransfers.length, 2);
    expect(g.balances.personal['me'], -50000);
    g.request(
      id: 'pay',
      kind: EntryKind.payment,
      actor: 'me',
      receiver: 'h1',
      amount: 100000,
    );
    expect(g.directTransfers.firstWhere((t) => t.from == 'me').amount, 200000);
    expect(
      () => g.review('pay', 'me', accept: true),
      throwsA(isA<RuleError>()),
    );
    g.review('pay', 'h1', accept: true);
    expect(g.directTransfers.firstWhere((t) => t.from == 'me').amount, 100000);
    expect(g.directTransfers.firstWhere((t) => t.from == 'h2').amount, 150000);
    expect(
      () => g.review('pay', 'h1', accept: true),
      throwsA(isA<RuleError>()),
    );
  });
  test('Fund only for all; advances reserve money; reject overdraw', () {
    final g = fixture();
    g.request(
      id: 'd',
      kind: EntryKind.deposit,
      actor: 'me',
      receiver: fundId,
      amount: 600000,
    );
    expect(g.balances.cash, 0);
    g.review('d', 'me', accept: true);
    expect(
      () => g.addExpense(
        id: 'bad',
        actor: 'me',
        title: 'Bad',
        amount: 100,
        payer: fundId,
        participants: ['me'],
      ),
      throwsA(isA<RuleError>()),
    );
    g.addExpense(
      id: 'all',
      actor: 'h1',
      title: 'Meal',
      amount: 300000,
      payer: 'h1',
      participants: ['me', 'h1', 'h2'],
    );
    expect(g.balances.cash, 600000);
    expect(g.balances.available, 300000);
    expect(g.directTransfers, isEmpty);
    g.request(
      id: 'refund',
      kind: EntryKind.refund,
      actor: 'me',
      receiver: 'h1',
      amount: 300000,
    );
    g.review('refund', 'h1', accept: true);
    expect(g.balances.cash, 300000);
    expect(g.balances.liability, 0);
    expect(
      () => g.addExpense(
        id: 'over',
        actor: 'me',
        title: 'Over',
        amount: 300001,
        payer: fundId,
        participants: ['me', 'h1', 'h2'],
      ),
      throwsA(isA<RuleError>()),
    );
  });
  test(
    'Personal advance can exceed cash; refunds cannot overdraw the fund',
    () {
      final g = fixture();
      g.addExpense(
        id: 'advance',
        actor: 'me',
        title: 'Cả nhóm ăn tối',
        amount: 300000,
        payer: 'h1',
        participants: ['me', 'h1', 'h2'],
      );
      expect(g.balances.cash, 0);
      expect(g.balances.owedByFund['h1'], 300000);
      expect(g.balances.available, -300000);
      expect(g.directTransfers, isEmpty);
      expect(
        () => g.addExpense(
          id: 'cash',
          actor: 'me',
          title: 'Chi quỹ',
          amount: 1,
          payer: fundId,
          participants: ['me', 'h1', 'h2'],
        ),
        throwsA(isA<RuleError>()),
      );
      void refund(String id) => g.request(
        id: id,
        kind: EntryKind.refund,
        actor: 'me',
        receiver: 'h1',
        amount: 100000,
      );
      expect(() => refund('too-early'), throwsA(isA<RuleError>()));
      g.request(
        id: 'deposit',
        kind: EntryKind.deposit,
        actor: 'me',
        receiver: fundId,
        amount: 100000,
      );
      expect(() => refund('pending-deposit'), throwsA(isA<RuleError>()));
      g.review('deposit', 'me', accept: true);
      refund('refund-1');
      refund('refund-2');
      expect(g.balances.cash, 100000);
      g.review('refund-1', 'h1', accept: true);
      expect(g.balances.cash, 0);
      expect(g.balances.owedByFund['h1'], 200000);
      expect(g.balances.available, -200000);
      expect(
        () => g.review('refund-2', 'h1', accept: true),
        throwsA(isA<RuleError>()),
      );
      expect(g.entries.last.status, EntryStatus.pending);
    },
  );

  test('Pending fund expense rechecks available cash after a new advance', () {
    final g = fixture();
    g.request(
      id: 'deposit',
      kind: EntryKind.deposit,
      actor: 'me',
      receiver: fundId,
      amount: 100000,
    );
    g.review('deposit', 'me', accept: true);
    g.addExpense(
      id: 'cash',
      actor: 'h1',
      title: 'Chi quỹ',
      amount: 100000,
      payer: fundId,
      participants: ['me', 'h1', 'h2'],
    );
    g.addExpense(
      id: 'advance',
      actor: 'h1',
      title: 'Ứng trước',
      amount: 200000,
      payer: 'h1',
      participants: ['me', 'h1', 'h2'],
    );
    expect(
      () => g.review('cash', 'me', accept: true),
      throwsA(isA<RuleError>()),
    );
    expect(g.balances.cash, 100000);
    expect(g.balances.available, -100000);
  });

  test('Private link targets same-name member; claim keeps ledger and ID', () {
    final g = fixture();
    g.addExpense(
      id: 'e',
      actor: 'me',
      title: 'Meal',
      amount: 100,
      payer: 'me',
      participants: ['h2'],
    );
    final before = jsonEncode(g.entries.map((e) => e.toJson()).toList());
    final token = g.createInvite('me', memberId: 'h2');
    expect(g.guestMember(token).id, 'h2');
    g.claimProfile(token, 'huy-account');
    expect(g.members.length, 3);
    expect(g.members[1].accountId, isNull);
    expect(g.members[2].accountId, 'huy-account');
    expect(jsonEncode(g.entries.map((e) => e.toJson()).toList()), before);
    expect(() => g.guestMember(token), throwsA(isA<RuleError>()));
    final restored = BillGroup.fromJson(
      jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
    );
    expect(restored.members[2].accountId, 'huy-account');
    expect(restored.directTransfers.single.amount, 100);
  });
  test(
    'General invitation requires approval; duplicate and wrong role blocked',
    () {
      final g = fixture();
      final token = g.createInvite('me');
      expect(() => g.guestMember(token), throwsA(isA<RuleError>()));
      g.requestJoin(token, 'huy-account', 'Huy');
      g.requestJoin(token, 'huy-account', 'Huy');
      expect(g.joinRequests.length, 1);
      expect(g.members.length, 3);
      final r = g.joinRequests.single['id'] as String;
      expect(
        () => g.reviewJoin(r, 'h1', accept: true, memberId: 'h2'),
        throwsA(isA<RuleError>()),
      );
      g.reviewJoin(r, 'me', accept: true, memberId: 'h2');
      expect(g.members.length, 3);
      expect(g.members[2].accountId, 'huy-account');
      expect(
        () => g.reviewJoin(r, 'me', accept: true),
        throwsA(isA<RuleError>()),
      );
      g.requestJoin(token, 'another', 'Huy');
      g.reviewJoin(g.joinRequests.last['id'] as String, 'me', accept: true);
      expect(g.members.length, 4);
      expect(g.members.last.id, isNot('h2'));
      g.revokeInvite(token, 'me');
      expect(
        () => g.requestJoin(token, 'third', 'Huy'),
        throwsA(isA<RuleError>()),
      );
    },
  );
  test('Two pending payments cannot overpay on confirmation', () {
    final g = fixture();
    g.addExpense(
      id: 'e',
      actor: 'me',
      title: 'Meal',
      amount: 100,
      payer: 'h1',
      participants: ['me'],
    );
    g.request(
      id: 'p1',
      kind: EntryKind.payment,
      actor: 'me',
      receiver: 'h1',
      amount: 80,
    );
    g.request(
      id: 'p2',
      kind: EntryKind.payment,
      actor: 'me',
      receiver: 'h1',
      amount: 80,
    );
    g.review('p1', 'h1', accept: true);
    expect(() => g.review('p2', 'h1', accept: true), throwsA(isA<RuleError>()));
    expect(g.directTransfers.single.amount, 20);
  });
}
