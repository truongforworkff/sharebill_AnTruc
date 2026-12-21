import 'ledger.dart';

BillGroup demoGroup() {
  final members = ['Bạn', 'Bình', 'An', 'Chi', 'Dũng', 'Hà', 'Linh', 'Huy']
      .asMap()
      .entries
      .map(
        (e) => Member(
          'm${e.key}',
          e.value,
          accountId: e.key == 0
              ? 'local-me'
              : e.value == 'Chi'
              ? null
              : 'sample-${e.value}',
        ),
      )
      .toList();
  final g = BillGroup(
    id: newId(),
    name: 'Hội ăn ngon • dữ liệu mẫu',
    treasurer: 'm0',
    members: members,
  );
  for (final m in members) {
    final id = newId();
    g.request(
      id: id,
      kind: EntryKind.deposit,
      actor: m.id,
      receiver: fundId,
      amount: 500000,
    );
    g.review(id, 'm0', accept: true);
  }
  g.addExpense(
    id: newId(),
    actor: 'm0',
    title: 'Lẩu tối thứ Bảy',
    amount: 1400000,
    payer: 'm0',
    participants: ['m0', 'm1', 'm2', 'm3', 'm4', 'm5', 'm6'],
  );
  g.addExpense(
    id: newId(),
    actor: 'm0',
    title: 'Bữa sáng Chủ nhật',
    amount: 1050000,
    payer: 'm0',
    participants: ['m0', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7'],
  );
  return g;
}

List<BillGroup> demoGroups() {
  final first = demoGroup();
  BillGroup sample(String name, List<String> labels) {
    final ms = labels
        .asMap()
        .entries
        .map(
          (e) => Member(
            newId(),
            e.value,
            accountId: e.key == 0
                ? 'local-me'
                : e.value == 'Chi'
                ? null
                : 'sample-${e.value}',
          ),
        )
        .toList();
    return BillGroup(
      id: newId(),
      name: name,
      treasurer: ms.first.id,
      fundEnabled: name != 'Ăn trưa văn phòng',
      members: ms,
    );
  }

  final office = sample('Ăn trưa văn phòng', [
    'Bạn',
    'Nam',
    'Mai',
    'Huy',
    'Lan',
    'Phúc',
  ]);
  final travel = sample('Hội mê Đà Lạt', [
    'Bạn',
    'Bình',
    'An',
    'Chi',
    'Dũng',
    'Hà',
    'Linh',
    'Huy',
    'Vy',
    'Tuấn',
  ]);
  office.addExpense(
    id: newId(),
    actor: office.creator,
    title: 'Cơm trưa thứ Sáu',
    amount: 600000,
    payer: office.creator,
    participants: office.members.map((m) => m.id).toList(),
  );
  office.addExpense(
    id: newId(),
    actor: office.creator,
    title: 'Nước chiều thứ Sáu',
    amount: 300000,
    payer: office.creator,
    participants: office.members.map((m) => m.id).toList(),
  );
  for (final member in travel.members) {
    final id = newId();
    travel.request(
      id: id,
      kind: EntryKind.deposit,
      actor: member.id,
      receiver: fundId,
      amount: 600000,
    );
    travel.review(id, travel.treasurer, accept: true);
  }
  travel.addExpense(
    id: newId(),
    actor: travel.creator,
    title: 'Bữa tối Đà Lạt',
    amount: 900000,
    payer: travel.creator,
    participants: travel.members.take(9).map((m) => m.id).toList(),
  );
  travel.addExpense(
    id: newId(),
    actor: travel.creator,
    title: 'Ăn sáng Đà Lạt',
    amount: 630000,
    payer: travel.creator,
    participants: travel.members
        .where((m) => m.id != travel.members[1].id)
        .map((m) => m.id)
        .toList(),
  );
  return [first, office, travel];
}
