import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'ledger.dart';
import 'receipt_amount.dart';
import 'receipt_reader.dart';

String money(int amount) {
  final digits = amount.abs().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  return '${amount < 0 ? '−' : ''}$digits đ';
}

String compactMoney(int amount) {
  if (amount == 0) return '0Đ';
  if (amount % 1000 != 0) return money(amount);
  final value = amount.abs();
  final millions = value >= 1000000;
  final digits = millions
      ? (value / 1000000)
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'\.?0+$'), '')
            .replaceAll('.', ',')
      : (value ~/ 1000).toString();
  return '${amount < 0 ? '−' : ''}$digits${millions ? 'tr' : 'k'}';
}

Future<String> readEvidence(XFile file) async {
  require(await file.length() <= 2 * 1024 * 1024, 'Chọn ảnh dưới 2 MB.');
  final bytes = await file.readAsBytes();
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: 600,
    allowUpscaling: false,
  );
  final frame = await codec.getNextFrame();
  frame.image.dispose();
  codec.dispose();
  return base64Encode(bytes);
}

class EvidencePicker extends StatefulWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  final ValueChanged<bool>? onBusyChanged;
  final bool readingAmount;
  final bool automaticAmount;
  const EvidencePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.onBusyChanged,
    this.readingAmount = false,
    this.automaticAmount = false,
  });
  @override
  State<EvidencePicker> createState() => _EvidencePickerState();
}

class _EvidencePickerState extends State<EvidencePicker> {
  bool busy = false;
  Future<void> pick() async {
    setState(() => busy = true);
    widget.onBusyChanged?.call(true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 2400,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (file != null) {
        final value = await readEvidence(file);
        if (mounted) widget.onChanged(value);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không đọc được ảnh. Chọn ảnh JPG hoặc PNG dưới 2 MB.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        widget.onBusyChanged?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.value != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.memory(
            base64Decode(widget.value!),
            height: 160,
            fit: BoxFit.contain,
            semanticLabel: 'Chứng từ đã chọn',
          ),
        ),
        TextButton(
          onPressed: busy || widget.readingAmount
              ? null
              : () => widget.onChanged(null),
          child: const Text('Bỏ ảnh này'),
        ),
      ],
      OutlinedButton.icon(
        onPressed: busy || widget.readingAmount ? null : pick,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(
          widget.readingAmount
              ? 'Đang đọc số tiền…'
              : busy
              ? 'Đang đọc ảnh…'
              : widget.value == null
              ? widget.automaticAmount
                    ? 'Chọn ảnh bill · Tự chia tiền'
                    : 'Thêm ảnh bill hoặc chuyển khoản'
              : 'Chọn ảnh khác',
        ),
      ),
      Text(
        widget.automaticAmount
            ? 'Chọn bill hoặc biên lai chuyển khoản. App đọc tiền và tính phần chia ngay; bạn kiểm tra rồi chốt.'
            : 'Ảnh là chứng từ tham khảo, không tự xác thực giao dịch ngân hàng.',
        style: const TextStyle(fontSize: 12, color: Colors.black54),
      ),
    ],
  );
}

Widget amountField(
  TextEditingController controller, {
  VoidCallback? onChanged,
}) => TextField(
  controller: controller,
  keyboardType: TextInputType.number,
  inputFormatters: [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(10),
  ],
  decoration: const InputDecoration(
    labelText: 'Số tiền (VND)',
    hintText: 'Ví dụ 800000',
    suffixText: 'đ',
  ),
  onChanged: (_) => onChanged?.call(),
);

class ExpensePage extends StatefulWidget {
  final BillGroup group;
  final String actor;
  final String? recoveredEvidence;
  final Future<void> Function(void Function(BillGroup)) save;
  const ExpensePage({
    super.key,
    required this.group,
    required this.actor,
    required this.save,
    this.recoveredEvidence,
  });
  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage> {
  final title = TextEditingController();
  final note = TextEditingController();
  DateTime occurredOn = DateUtils.dateOnly(DateTime.now());
  final amount = TextEditingController();
  final id = newId();
  late Set<String> selected;
  late String payer;
  bool manualSplit = false;
  final shareControllers = <String, TextEditingController>{};
  Map<String, int> get manualShares => {
    for (final id in selected)
      id: int.tryParse(shareControllers[id]!.text) ?? -1,
  };
  String? evidence, error;
  bool busy = false;
  bool reading = false, picking = false;
  int scanVersion = 0, editVersion = 0;
  int? amountFromImage;
  ReceiptAmounts? scanned;
  String? scanMessage;
  bool get all => selected.length == widget.group.members.length;
  bool get useFund => widget.group.fundEnabled && all;
  @override
  void initState() {
    super.initState();
    selected = widget.group.members.map((m) => m.id).toSet();
    payer = widget.group.fundEnabled ? fundId : widget.group.creator;
    for (final member in widget.group.members) {
      shareControllers[member.id] = TextEditingController();
    }
    evidence = widget.recoveredEvidence;
    if (evidence != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) scanEvidence(evidence);
      });
    }
  }

  Future<void> scanEvidence(String? image) async {
    final version = ++scanVersion;
    final edits = editVersion;
    setState(() {
      evidence = image;
      scanned = null;
      scanMessage = null;
      error = null;
      if (image != null || amount.text == amountFromImage?.toString()) {
        amount.clear();
      }
      amountFromImage = null;
      reading = image != null;
    });
    if (image == null) return;
    try {
      final text = await readReceiptText(
        image,
      ).timeout(const Duration(seconds: 45));
      if (!mounted || version != scanVersion) return;
      final result = readReceiptAmounts(text);
      setState(() {
        scanned = result;
        if (edits != editVersion) {
          scanMessage =
              'Đã giữ số tiền bạn vừa nhập. Hãy đối chiếu với ảnh trước khi chốt.';
        } else if (result.automaticAmount case final int value) {
          amount.text = value.toString();
          amountFromImage = value;
          scanMessage = manualSplit
              ? 'Đã đọc ${money(value)} · Kiểm tra các phần tiền đã nhập.'
              : 'Đã đọc ${money(value)} · Đã tính phần chia';
        } else if (result.foreignCurrency) {
          scanMessage =
              'Ảnh có ngoại tệ. Hãy nhập số tiền VND cần chia; app chưa tự quy đổi.';
        } else if (result.candidates.isNotEmpty) {
          scanMessage =
              'Chọn tổng tiền cần chia bên dưới. Ảnh chưa cho một tổng tiền rõ ràng.';
        } else {
          scanMessage =
              'Chưa đọc được tổng tiền. Chọn ảnh rõ hơn hoặc nhập số tiền để chia.';
        }
        if (title.text.trim().isEmpty) title.text = 'Bill từ ảnh';
      });
    } catch (_) {
      if (mounted && version == scanVersion) {
        setState(
          () => scanMessage =
              'Chưa đọc được ảnh. Bạn có thể thử ảnh khác hoặc nhập tiền; ảnh đã chọn vẫn được giữ.',
        );
      }
    } finally {
      if (mounted && version == scanVersion) setState(() => reading = false);
    }
  }

  @override
  void dispose() {
    title.dispose();
    note.dispose();
    amount.dispose();
    for (final controller in shareControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || reading || picking) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = int.tryParse(amount.text) ?? 0;
      await widget.save(
        (group) => group.addExpense(
          id: id,
          actor: widget.actor,
          title: title.text,
          occurredOn: occurredOn.toIso8601String().substring(0, 10),
          note: note.text,
          amount: value,
          payer: payer,
          participants: selected.toList(),
          customShares: manualSplit ? manualShares : null,
          evidence: evidence,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is RuleError
              ? e.message
              : 'Chưa lưu được. Dữ liệu nhập vẫn còn, hãy thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = int.tryParse(amount.text) ?? 0;
    final ordered = widget.group.members
        .where((m) => selected.contains(m.id))
        .map((m) => m.id)
        .toList();
    final shares = value > 0 && value <= maxAmount && ordered.isNotEmpty
        ? splitEqually(value, ordered)
        : <String, int>{};
    final entered = manualShares.values
        .where((n) => n >= 0)
        .fold<int>(0, (sum, n) => sum + n);
    final difference = value - entered;
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm bill')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  widget.group.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                EvidencePicker(
                  value: evidence,
                  automaticAmount: true,
                  readingAmount: reading,
                  onBusyChanged: (value) => setState(() => picking = value),
                  onChanged: scanEvidence,
                ),
                if (reading) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                  const Text('Đang tìm tổng tiền trên ảnh…'),
                ],
                if (scanMessage != null) ...[
                  const SizedBox(height: 12),
                  Semantics(liveRegion: true, child: Text(scanMessage!)),
                ],
                if (scanned != null &&
                    !scanned!.foreignCurrency &&
                    scanned!.automaticAmount == null)
                  ...scanned!.candidates
                      .take(6)
                      .map(
                        (candidate) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(money(candidate.amount)),
                          subtitle: Text(
                            candidate.source,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.add_circle_outline),
                          onTap: () => setState(() {
                            editVersion++;
                            amount.text = candidate.amount.toString();
                            amountFromImage = candidate.amount;
                            scanMessage =
                                'Đã chọn ${money(candidate.amount)} · Đã tính phần chia';
                          }),
                        ),
                      ),
                const SizedBox(height: 16),
                amountField(
                  amount,
                  onChanged: () => setState(() {
                    editVersion++;
                    amountFromImage = null;
                    if (scanned != null) {
                      scanMessage = 'Đang chia theo số tiền bạn nhập.';
                    }
                  }),
                ),
                const SizedBox(height: 16),
                Text(
                  'Cách chia',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Chia đều'),
                      selected: !manualSplit,
                      onSelected: (_) => setState(() => manualSplit = false),
                    ),
                    ChoiceChip(
                      label: const Text('Nhập tiền từng người'),
                      selected: manualSplit,
                      onSelected: (_) => setState(() => manualSplit = true),
                    ),
                  ],
                ),
                if (!manualSplit && shares.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        useFund
                            ? '${money(value)} · Đủ ${ordered.length} người\nQuỹ chịu chi phí theo quy ước nhóm.'
                            : '${money(value)} · ${ordered.length} người tham gia\n${money(shares.values.first)} / người${value % ordered.length != 0 ? ' (có phân bổ tiền lẻ)' : ''}',
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: title,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Ăn gì, chơi ở đâu?',
                    hintText: 'Bữa tối cuối tuần',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ngày phát sinh'),
                  subtitle: Text(
                    MaterialLocalizations.of(
                      context,
                    ).formatMediumDate(occurredOn),
                  ),
                  trailing: const Icon(Icons.calendar_month_outlined),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: occurredOn,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null && mounted) {
                      setState(() => occurredOn = picked);
                    }
                  },
                ),
                TextField(
                  controller: note,
                  maxLength: 500,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú (không bắt buộc)',
                  ),
                ),
                const Text(
                  'Ngày để tra cứu. Khoản mới ghi vào kỳ hiện tại, không sửa bản chốt kỳ cũ.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ai tham gia? (${selected.length}/${widget.group.members.length})',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        selected = all
                            ? {}
                            : widget.group.members.map((m) => m.id).toSet();
                        if (!useFund && payer == fundId) {
                          payer = widget.group.creator;
                        }
                      }),
                      child: Text(all ? 'Bỏ chọn' : 'Chọn tất cả'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: widget.group.members
                      .map(
                        (m) => FilterChip(
                          label: Text(m.name),
                          selected: selected.contains(m.id),
                          onSelected: (yes) => setState(() {
                            yes ? selected.add(m.id) : selected.remove(m.id);
                            if (!useFund && payer == fundId) {
                              payer = widget.group.creator;
                            }
                          }),
                        ),
                      )
                      .toList(),
                ),
                if (manualSplit) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Nhập phần của mỗi người, gồm cả phí/giảm giá đã phân bổ. Có thể nhập 0đ.',
                  ),
                  for (final (index, member) in widget.group.members.indexed)
                    if (selected.contains(member.id))
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TextField(
                          key: ValueKey('share-${member.id}'),
                          controller: shareControllers[member.id],
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText:
                                'Phần tiền ${member.name} (người ${index + 1})',
                            suffixText: 'đ',
                            hintText: 'Ví dụ 45000',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Đã nhập ${money(entered)} / ${money(value)}\n${difference > 0
                          ? 'Còn thiếu ${money(difference)}'
                          : difference < 0
                          ? 'Vượt ${money(-difference)}'
                          : selected.isEmpty || manualShares.values.any((n) => n < 0)
                          ? 'Nhập số tiền hợp lệ cho từng người.'
                          : 'Khớp tổng bill'}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Card(
                  color: useFund
                      ? const Color(0xffe3f3ec)
                      : const Color(0xfffff1d9),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      useFund
                          ? payer == fundId
                                ? 'Đủ nhóm • Chi trực tiếp từ quỹ\nKhả dụng: ${money(widget.group.balances.available)}'
                                : 'Đủ nhóm • ${widget.group.memberName(payer)} ứng trước\nQuỹ ghi khoản cần hoàn, kể cả khi chưa đủ tiền.'
                          : '${manualSplit ? 'Chia theo số tiền đã nhập' : 'Chia đều cho người tham gia'}\nMỗi người trả phần của mình cho ${widget.group.memberName(payer)}; khoản chưa trả cộng dồn qua các bill.',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('payer-$payer-$all'),
                  initialValue: payer,
                  decoration: const InputDecoration(
                    labelText: 'Tiền thực tế lấy từ đâu?',
                  ),
                  isExpanded: true,
                  items: [
                    if (useFund)
                      const DropdownMenuItem(
                        value: fundId,
                        child: Text('Quỹ chung'),
                      ),
                    ...widget.group.members.map(
                      (m) => DropdownMenuItem(
                        value: m.id,
                        child: Text('${m.name} trả trước'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => payer = v!),
                ),
                if (useFund && payer != fundId)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Ghi quỹ cần hoàn cho người ứng. Chỉ giảm tiền quỹ thực có khi hoàn tiền được xác nhận.',
                    ),
                  ),
                if (useFund &&
                    payer == fundId &&
                    widget.actor != widget.group.treasurer)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Khoản chi này sẽ chờ thủ quỹ xác nhận.'),
                  ),
                if (!manualSplit && shares.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(
                    useFund
                        ? 'Chi phí tương đương mỗi người (không ghi nợ)'
                        : 'Phần tiền mỗi người',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  ...shares.entries.map(
                    (s) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(widget.group.memberName(s.key)),
                      trailing: Text(money(s.value)),
                    ),
                  ),
                  const Text(
                    'Nếu có tiền lẻ, 1đ dư được chia theo thứ tự thành viên.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: busy || reading || picking ? null : submit,
                  icon: const Icon(Icons.check),
                  label: Text(busy ? 'Đang lưu…' : 'Chốt khoản chi'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PaymentPage extends StatefulWidget {
  final BillGroup group;
  final String actor, receiver;
  final EntryKind kind;
  final int? initialAmount;
  final Future<void> Function(void Function(BillGroup)) save;
  const PaymentPage({
    super.key,
    required this.group,
    required this.actor,
    required this.receiver,
    required this.kind,
    required this.save,
    this.initialAmount,
  });
  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  late final amount = TextEditingController(
    text: widget.initialAmount?.toString() ?? '',
  );
  final id = newId();
  String? evidence, error;
  bool busy = false;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(
        (g) => g.request(
          id: id,
          kind: widget.kind,
          actor: widget.actor,
          receiver: widget.receiver,
          amount: int.tryParse(amount.text) ?? 0,
          evidence: evidence,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is RuleError
              ? e.message
              : 'Chưa lưu được. Hãy thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.kind) {
      EntryKind.deposit => 'Nộp quỹ',
      EntryKind.refund => 'Quỹ hoàn ứng',
      _ => 'Trả nợ',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  '${widget.kind == EntryKind.refund ? 'Quỹ chung' : widget.group.memberName(widget.actor)} → ${widget.group.memberName(widget.receiver)}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                amountField(amount),
                const SizedBox(height: 24),
                EvidencePicker(
                  value: evidence,
                  onChanged: (v) => setState(() => evidence = v),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Gửi yêu cầu không làm đổi số dư. Người nhận hoặc thủ quỹ cần kiểm tra tiền thực nhận và xác nhận. Có thể trả một phần.',
                ),
                if (widget.kind == EntryKind.deposit &&
                    widget.actor == widget.group.treasurer)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Thủ quỹ tự nộp và tự xác nhận chỉ là mô phỏng, không phải kiểm chứng độc lập.',
                    ),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'Đang lưu…' : 'Gửi để xác nhận'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage({super.key});
  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final name = TextEditingController(),
      people = TextEditingController(text: 'Bạn\nHuy\nBình');
  String? error;
  bool fundEnabled = false;
  @override
  void dispose() {
    name.dispose();
    people.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tạo nhóm')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: name,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Tên nhóm'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: people,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'Thành viên — mỗi dòng một người',
            helperText:
                'Người đầu tiên là bạn và quản lý nhóm mẫu. Tên có thể trùng.',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Dùng quỹ chung'),
          subtitle: const Text('Bật nếu nhóm góp tiền vào quỹ để chi chung.'),
          value: fundEnabled,
          onChanged: (value) => setState(() => fundEnabled = value),
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        FilledButton(
          onPressed: () {
            try {
              final labels = people.text
                  .split('\n')
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              final members = labels
                  .asMap()
                  .entries
                  .map(
                    (e) => Member(
                      newId(),
                      e.value,
                      accountId: e.key == 0 ? 'local-me' : null,
                    ),
                  )
                  .toList();
              require(members.length >= 2, 'Cần ít nhất hai thành viên.');
              Navigator.pop(
                context,
                BillGroup(
                  id: newId(),
                  name: name.text.trim(),
                  treasurer: members.first.id,
                  creator: members.first.id,
                  fundEnabled: fundEnabled,
                  members: members,
                ),
              );
            } catch (e) {
              setState(() => error = e.toString());
            }
          },
          child: const Text('Tạo nhóm'),
        ),
      ],
    ),
  );
}
