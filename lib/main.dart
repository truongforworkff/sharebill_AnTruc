import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';

import 'demo.dart';
import 'forms.dart';
import 'ledger.dart';
import 'repository.dart';
import 'members_page.dart';
import 'chat_page.dart';
import 'workflow_page.dart';
import 'statement_page.dart';
import 'notification_sticker.dart';
import 'notifications_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShareBillApp());
}

class ShareBillApp extends StatelessWidget {
  final BillRepository? repository;
  const ShareBillApp({super.key, this.repository});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Share Bill',
    debugShowCheckedModeBanner: false,
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xfff2f2f7),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff0066cc)),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff2f2f7)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    home: repository != null
        ? HomePage(repository: repository!)
        : const _Boot(),
  );
}

class _Boot extends StatefulWidget {
  const _Boot();
  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  late Future<BillRepository> future = openBillDatabase().then(
    BillRepository.new,
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<BillRepository>(
    future: future,
    builder: (context, snap) {
      if (snap.hasData) return HomePage(repository: snap.data!);
      if (snap.hasError) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Chưa mở được dữ liệu trên máy. Dữ liệu cũ chưa bị thay đổi.',
                  ),
                  FilledButton(
                    onPressed: () => setState(
                      () =>
                          future = openBillDatabase().then(BillRepository.new),
                    ),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    },
  );
}

class HomePage extends StatefulWidget {
  final BillRepository repository;
  const HomePage({super.key, required this.repository});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<BillGroup> groups = [];
  String? groupId, actor, loadError, recovered;
  final scrollController = ScrollController();
  int tab = 0;
  bool showGroups = true;

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  void resetScroll() {
    if (scrollController.hasClients) scrollController.jumpTo(0);
  }

  bool loading = true, busy = false;
  BillGroup? get group => groups.where((g) => g.id == groupId).firstOrNull;
  @override
  void initState() {
    super.initState();
    load();
    recoverImage();
  }

  Future<void> recoverImage() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final response = await ImagePicker().retrieveLostData();
      if (response.files?.isNotEmpty == true) {
        final image = await readEvidence(response.files!.first);
        if (mounted) setState(() => recovered = image);
      }
    } catch (_) {
      if (mounted) {
        message('Không khôi phục được ảnh đã chọn. Bạn có thể chọn lại ảnh.');
      }
    }
  }

  Future<void> load() async {
    try {
      final result = await widget.repository.groups();
      if (!mounted) return;
      setState(() {
        groups = result;
        if (!groups.any((g) => g.id == groupId)) {
          groupId = groups.firstOrNull?.id;
        }
        if (group != null && !group!.hasMember(actor ?? '')) {
          actor = group!.treasurer;
        }
        loadError = null;
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          loadError =
              'Không đọc được dữ liệu. Không ghi đè dữ liệu cũ; hãy thử tải lại.';
        });
      }
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> saveFor(String id, void Function(BillGroup) change) async {
    await widget.repository.update(id, change);
    await load();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        message(
          e is RuleError
              ? e.message
              : 'Chưa lưu được thay đổi. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> addGroup({bool demo = false}) async {
    final created = demo
        ? demoGroup()
        : await Navigator.push<BillGroup>(
            context,
            MaterialPageRoute(builder: (_) => const CreateGroupPage()),
          );
    if (created == null || !mounted) return;
    await run(() async {
      await widget.repository.create(created);
      groupId = created.id;
      actor = created.treasurer;
      tab = 0;
      showGroups = false;
      await load();
    });
  }

  Future<void> expense() async {
    final g = group!;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExpensePage(
          group: g,
          actor: actor!,
          recoveredEvidence: recovered,
          save: (change) => saveFor(g.id, change),
        ),
      ),
    );
    if (mounted) setState(() => recovered = null);
  }

  void payment(EntryKind kind, String receiver, {int? amount}) {
    final g = group!;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentPage(
          group: g,
          actor: actor!,
          receiver: receiver,
          kind: kind,
          initialAmount: amount,
          save: (change) => saveFor(g.id, change),
        ),
      ),
    );
  }

  Future<String?> reasonDialog(String title) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Lý do'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    // Dialog may still be animating when its route completes.
    Future<void>.delayed(const Duration(seconds: 1), controller.dispose);
    return result;
  }

  Widget totals(BillGroup g, String person) {
    final summary = g.totalsFor(person);
    final owe = summary.owe, receive = summary.receive;
    return Row(
      children: [
        Expanded(child: metric('Cần trả', owe, const Color(0xffc62828))),
        const SizedBox(width: 10),
        Expanded(child: metric('Cần thu', receive, const Color(0xff168044))),
      ],
    );
  }

  Widget metric(String label, int amount, Color color) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xff1c1c1e)),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(amount),
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget entryTile(Entry e, {bool readonly = false}) => Card(
    child: ExpansionTile(
      title: Text(e.title),
      subtitle: Text(
        '${money(e.amount)} · ${switch (e.status) {
          EntryStatus.pending => 'Chờ xác nhận',
          EntryStatus.confirmed => 'Đã ghi nhận',
          EntryStatus.rejected => 'Đã từ chối',
        }}',
      ),
      children: [
        ListTile(
          title: Text(
            '${group!.memberName(e.payer)}${e.receiver.isNotEmpty ? ' → ${group!.memberName(e.receiver)}' : ''}',
          ),
          subtitle: Text(
            'Ngày phát sinh: ${e.occurredOn ?? e.createdAt.substring(0, 10)}\nGhi sổ: ${e.createdAt}',
          ),
        ),
        if (e.note.isNotEmpty) ListTile(title: Text(e.note)),
        if (e.kind == EntryKind.expense)
          Text(e.customShares == null ? 'Chia đều' : 'Nhập tiền từng người'),
        if (e.kind == EntryKind.expense)
          ...e.shares.entries.map(
            (s) => ListTile(
              dense: true,
              title: Text(group!.memberName(s.key)),
              trailing: Text(money(s.value)),
            ),
          ),
        if (e.evidence != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Image.memory(
              base64Decode(e.evidence!),
              height: 220,
              fit: BoxFit.contain,
            ),
          ),
        if (e.reason != null) ListTile(title: Text(e.reason!)),
        if (!readonly && e.status == EntryStatus.pending)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text('Chờ ${group!.memberName(group!.reviewer(e))} xác nhận.'),
                Row(
                  children: [
                    TextButton(
                      onPressed: busy || actor != group!.reviewer(e)
                          ? null
                          : () => run(
                              () => saveFor(
                                group!.id,
                                (g) => g.review(e.id, actor!, accept: true),
                              ),
                            ),
                      child: const Text('Xác nhận nhận tiền'),
                    ),
                    TextButton(
                      onPressed: busy || actor != group!.reviewer(e)
                          ? null
                          : () async {
                              final reason = await reasonDialog(
                                'Lý do từ chối',
                              );
                              if (reason != null) {
                                await run(
                                  () => saveFor(
                                    group!.id,
                                    (g) => g.review(
                                      e.id,
                                      actor!,
                                      accept: false,
                                      reason: reason,
                                    ),
                                  ),
                                );
                              }
                            },
                      child: const Text('Từ chối'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );
  List<Widget> memberBalanceWidgets(BillGroup g) {
    final transfers = g.directTransfers
        .where((t) => t.from == actor || t.to == actor)
        .toList();
    return [
      const SizedBox(height: 16),
      Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: g.members.asMap().entries.map((entry) {
            final member = entry.value;
            final own = member.id == actor;
            final rows = transfers
                .where((t) => own || t.from == member.id || t.to == member.id)
                .toList();
            final owe = rows
                .where((t) => t.from == actor)
                .fold<int>(0, (sum, t) => sum + t.amount);
            final receive = rows
                .where((t) => t.to == actor)
                .fold<int>(0, (sum, t) => sum + t.amount);
            return Column(
              children: [
                if (entry.key > 0)
                  const Divider(
                    height: 1,
                    thickness: 0.5,
                    indent: 16,
                    color: Color(0xffe5e5ea),
                  ),
                ExpansionTile(
                  key: ValueKey('${g.id}-${member.id}-balance'),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  iconColor: const Color(0xff8e8e93),
                  collapsedIconColor: const Color(0xff8e8e93),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          member.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final (amount, label, color) in [
                              (-owe, 'Cần trả', const Color(0xffc62828)),
                              (receive, 'Cần thu', const Color(0xff168044)),
                            ])
                              if (amount != 0) ...[
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    if (own) ...[
                                      Text(
                                        label,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xff1c1c1e),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: Text(
                                        balanceMoney(amount),
                                        semanticsLabel: own
                                            ? 'Bạn $label ${money(amount.abs())}'
                                            : amount < 0
                                            ? 'Bạn cần trả ${member.name} ${money(-amount)}'
                                            : '${member.name} cần trả bạn ${money(amount)}',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: own
                                              ? const Color(0xff0066cc)
                                              : color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            if (owe == 0 && receive == 0)
                              Text(
                                '0Đ',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: own
                                      ? const Color(0xff0066cc)
                                      : const Color(0xff168044),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  children: [
                    if (rows.isEmpty)
                      ListTile(
                        title: const Text('0Đ'),
                        subtitle: Text(
                          own
                              ? 'Không còn khoản phải trả hay cần thu.'
                              : 'Không còn công nợ với bạn.',
                        ),
                      ),
                    for (final t in rows)
                      ListTile(
                        title: Text(
                          t.from == actor
                              ? 'Trả cho ${g.memberName(t.to)}'
                              : 'Thu từ ${g.memberName(t.from)}',
                        ),
                        subtitle: Text(
                          balanceMoney(t.from == actor ? -t.amount : t.amount),
                          style: TextStyle(
                            color: t.from == actor
                                ? const Color(0xffc62828)
                                : const Color(0xff168044),
                          ),
                        ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StatementPage(
                              group: g,
                              member: actor!,
                              counterparty: t.from == actor ? t.to : t.from,
                            ),
                          ),
                        ),
                        trailing: t.from == actor
                            ? TextButton(
                                onPressed: () => payment(
                                  EntryKind.payment,
                                  t.to,
                                  amount: t.amount,
                                ),
                                child: const Text('Ghi trả nợ'),
                              )
                            : null,
                      ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StatementPage(
                            group: g,
                            member: actor!,
                            counterparty: own ? null : member.id,
                          ),
                        ),
                      ),
                      child: const Text('Vì sao có số tiền này?'),
                    ),
                  ],
                ),
              ],
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> fundWidgets({bool readonly = false}) {
    final g = group!, b = g.balances;
    return [
      metric('Quỹ khả dụng', b.available, const Color(0xff4148bc)),
      if (b.available < 0)
        Text('Quỹ còn thiếu ${money(-b.available)} để hoàn đủ tiền ứng.'),
      ListTile(
        title: const Text('Tiền thực có'),
        trailing: Text(money(b.cash)),
      ),
      ListTile(
        title: const Text('Cần hoàn ứng'),
        trailing: Text(money(b.liability)),
      ),
      if (!readonly)
        FilledButton.icon(
          onPressed: () => payment(EntryKind.deposit, fundId),
          icon: const Icon(Icons.add),
          label: const Text('Nộp quỹ'),
        ),
      ...b.owedByFund.entries
          .where((e) => e.value > 0)
          .map(
            (e) => ListTile(
              title: Text('Quỹ cần hoàn ${g.memberName(e.key)}'),
              subtitle: Text(money(e.value)),
              trailing: !readonly && actor == g.treasurer
                  ? TextButton(
                      onPressed: () =>
                          payment(EntryKind.refund, e.key, amount: e.value),
                      child: const Text('Hoàn ứng'),
                    )
                  : null,
            ),
          ),
      const Text(
        'Chỉ dùng quỹ khi đủ thành viên của nhóm tại thời điểm tạo bill.',
      ),
      ...g.entries.reversed
          .where(
            (e) =>
                e.fundExpense ||
                e.kind == EntryKind.deposit ||
                e.kind == EntryKind.refund,
          )
          .map((e) => entryTile(e, readonly: readonly)),
    ];
  }

  void myGroups() => setState(() {
    resetScroll();
    showGroups = true;
  });

  Widget groupList() {
    final current = group!.members.firstWhere((m) => m.id == actor);
    final rows = <({BillGroup group, Member me})>[];
    for (final g in groups) {
      final me = current.accountId == null
          ? (g.id == groupId ? current : null)
          : g.members
                .where((m) => m.accountId == current.accountId)
                .firstOrNull;
      if (me != null) rows.add((group: g, me: me));
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Nhóm của bạn',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 20),
              ...rows.map(
                (r) => Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: busy
                        ? null
                        : () => setState(() {
                            resetScroll();
                            groupId = r.group.id;
                            actor = r.me.id;
                            tab = 0;
                            showGroups = false;
                          }),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(r.group.name),
                            subtitle: Text(
                              '${r.group.members.length} thành viên',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                          totals(r.group, r.me.id),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget contactAmounts(int owe, int receive) => Semantics(
    label: 'Bạn cần trả ${money(owe)}, cần thu ${money(receive)}',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (owe > 0)
          Text(
            balanceMoney(-owe),
            style: const TextStyle(fontSize: 14, color: Color(0xffc62828)),
          ),
        if (receive > 0)
          Text(
            balanceMoney(receive),
            style: const TextStyle(fontSize: 14, color: Color(0xff168044)),
          ),
        if (owe == 0 && receive == 0)
          const Text('0Đ', style: TextStyle(color: Color(0xff168044))),
      ],
    ),
  );

  void contactView() {
    final account = group!.members.firstWhere((m) => m.id == actor).accountId;
    if (account == null) {
      message('Hồ sơ chưa liên kết tài khoản; chưa tổng hợp xuyên nhóm.');
      return;
    }
    final contacts =
        <
          String,
          ({String name, List<({BillGroup group, int owe, int receive})> rows})
        >{};
    for (final g in groups) {
      final me = g.members.where((m) => m.accountId == account).firstOrNull;
      if (me == null) continue;
      for (final m in g.members.where((m) => m.id != me.id)) {
        final key = m.accountId ?? 'guest:${g.id}:${m.id}';
        final owe = g.directTransfers
            .where((t) => t.from == me.id && t.to == m.id)
            .fold<int>(0, (s, t) => s + t.amount);
        final receive = g.directTransfers
            .where((t) => t.to == me.id && t.from == m.id)
            .fold<int>(0, (s, t) => s + t.amount);
        final c = contacts.putIfAbsent(key, () => (name: m.name, rows: []));
        c.rows.add((group: g, owe: owe, receive: receive));
      }
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Với từng người')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ...contacts.values
                  .where((c) => c.rows.any((r) => r.owe > 0 || r.receive > 0))
                  .map((c) {
                    final owe = c.rows.fold<int>(0, (s, r) => s + r.owe),
                        receive = c.rows.fold<int>(0, (s, r) => s + r.receive);
                    return Card(
                      child: ExpansionTile(
                        title: Row(
                          children: [
                            Expanded(child: Text(c.name)),
                            const SizedBox(width: 8),
                            Flexible(child: contactAmounts(owe, receive)),
                          ],
                        ),
                        subtitle: Text('${c.rows.length} nhóm chung'),
                        children: [
                          ListTile(
                            title: Text(
                              receive == owe
                                  ? 'Chênh lệch 0Đ'
                                  : receive > owe
                                  ? '${c.name} trả bạn ${money(receive - owe)}'
                                  : 'Bạn trả ${c.name} ${money(owe - receive)}',
                            ),
                            subtitle: const Text('Tham khảo · Chưa tất toán'),
                          ),
                          ...c.rows.map(
                            (r) => ListTile(
                              title: Text(r.group.name),
                              subtitle: contactAmounts(r.owe, r.receive),
                              onTap: () {
                                Navigator.pop(context);
                                setState(() {
                                  groupId = r.group.id;
                                  actor = r.group.members
                                      .firstWhere((m) => m.accountId == account)
                                      .id;
                                  showGroups = false;
                                  tab = 0;
                                  resetScroll();
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> chatPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          repository: widget.repository,
          groupId: group!.id,
          actor: actor!,
        ),
      ),
    );
    await load();
  }

  Future<void> membersPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MembersPage(
          repository: widget.repository,
          groupId: group!.id,
          actor: actor!,
        ),
      ),
    );
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final g = group;
    return PopScope(
      canPop: showGroups,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) myGroups();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: showGroups
              ? null
              : IconButton(
                  tooltip: 'Về danh sách nhóm',
                  onPressed: myGroups,
                  icon: const Icon(Icons.arrow_back),
                ),
          title: const Text(
            'chung.',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            if (showGroups)
              IconButton(
                tooltip: 'Thông tin ứng dụng',
                icon: const Icon(Icons.info_outline),
                onPressed: () => showAboutDialog(
                  context: context,
                  applicationName: 'Chung',
                  children: const [
                    Text(
                      'Bản thử nghiệm. Dữ liệu chỉ lưu trên máy, chưa kết nối ngân hàng hoặc đồng bộ với thành viên khác.',
                    ),
                  ],
                ),
              ),
            if (!showGroups)
              IconButton(
                tooltip: 'Thông báo',
                icon: const NotificationSticker(
                  kind: NoticeKind.reminder,
                  size: 36,
                  decorative: true,
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NotificationsPage(
                      notices:
                          g?.notifications
                              .map((n) => Map<String, dynamic>.from(n as Map))
                              .toList() ??
                          const [],
                    ),
                  ),
                ),
              ),
            if (g != null)
              PopupMenuButton<String>(
                tooltip: 'Đổi vai thử nghiệm',
                onSelected: (v) => setState(() => actor = v),
                itemBuilder: (_) => g.members
                    .map(
                      (m) => PopupMenuItem(
                        value: m.id,
                        child: Text('Thử vai ${m.name}'),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: const Border(top: BorderSide(color: Color(0xffe3e6ef))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: loading || busy ? null : myGroups,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.groups_outlined),
                        SizedBox(height: 4),
                        Text('Nhóm'),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: loading || busy || loadError != null
                        ? null
                        : () => addGroup(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            Icons.add,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text('Tạo nhóm'),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: loading || busy || g == null
                        ? null
                        : contactView,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.swap_horiz),
                        SizedBox(height: 4),
                        Text('Với từng người', textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : loadError != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(loadError!),
                    FilledButton(onPressed: load, child: const Text('Thử lại')),
                  ],
                ),
              )
            : g == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Bạn chưa có nhóm nào'),
                    FilledButton(
                      onPressed: () => addGroup(),
                      child: const Text('Tạo nhóm đầu tiên'),
                    ),
                    TextButton(
                      onPressed: () => run(() async {
                        for (final sample in demoGroups()) {
                          await widget.repository.create(sample);
                        }
                        await load();
                      }),
                      child: const Text('Khám phá 3 nhóm mẫu'),
                    ),
                  ],
                ),
              )
            : showGroups
            ? groupList()
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: AbsorbPointer(
                    absorbing: busy,
                    child: RefreshIndicator(
                      onRefresh: load,
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(20),
                        children: [
                          DropdownButtonFormField<String>(
                            key: ValueKey(groupId),
                            initialValue: groupId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              hintText: 'Chọn nhóm',
                            ),
                            items: groups
                                .map(
                                  (x) => DropdownMenuItem(
                                    value: x.id,
                                    child: Text(
                                      x.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (id) => setState(() {
                              resetScroll();
                              final account = group!.members
                                  .firstWhere((m) => m.id == actor)
                                  .accountId;
                              groupId = id;
                              tab = 0;
                              actor =
                                  group!.members
                                      .where(
                                        (m) =>
                                            account != null &&
                                            m.accountId == account,
                                      )
                                      .firstOrNull
                                      ?.id ??
                                  group!.treasurer;
                            }),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.chat_bubble_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Chat'),
                                  onPressed: chatPage,
                                ),
                                const SizedBox(width: 8),
                                for (final (index, label) in [
                                  (0, 'Tổng quan'),
                                  if (g.fundEnabled) (1, 'Quỹ'),
                                  (3, 'Hoạt động'),
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(label),
                                      selected: tab == index,
                                      showCheckmark: false,
                                      onSelected: (_) => setState(() {
                                        tab = index;
                                        resetScroll();
                                      }),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: expense,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xff0066cc),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.add),
                            label: const Text('Thêm bill'),
                          ),
                          if (tab == 0) ...[
                            ...memberBalanceWidgets(g),
                            if (g.fundEnabled)
                              Card(
                                color: Colors.white,
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Quỹ khả dụng',
                                        style: TextStyle(color: Colors.black54),
                                      ),
                                      const SizedBox(height: 12),
                                      FittedBox(
                                        child: Text(
                                          money(g.balances.available),
                                          style: const TextStyle(
                                            color: Color(0xff1c1c1e),
                                            fontSize: 34,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: membersPage,
                              icon: const Icon(Icons.group_outlined),
                              label: Text('Thành viên (${g.members.length})'),
                            ),
                            TextButton(
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => WorkflowPage(
                                      repository: widget.repository,
                                      groupId: g.id,
                                      actor: actor!,
                                    ),
                                  ),
                                );
                                await load();
                              },
                              child: const Text('Quản lý nhóm'),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Khoản chi gần đây',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            ...g.entries.reversed
                                .take(5)
                                .map((e) => entryTile(e)),
                          ] else if (tab == 1)
                            ...fundWidgets()
                          else
                            ...g.entries.reversed.map((e) => entryTile(e)),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
