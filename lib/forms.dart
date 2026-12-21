import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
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

String balanceMoney(int amount) => money(amount).replaceFirst(' đ', 'vnd');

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
  const EvidencePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.onBusyChanged,
    this.readingAmount = false,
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
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      onTap: busy || widget.readingAmount ? null : pick,
      leading: widget.value == null
          ? const Icon(CupertinoIcons.photo, color: Color(0xff0066cc))
          : IconButton(
              tooltip: 'Xem ảnh đã chọn',
              padding: EdgeInsets.zero,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Image.memory(
                          base64Decode(widget.value!),
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Ảnh chưa xác thực ngân hàng.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Đóng'),
                    ),
                  ],
                ),
              ),
              icon: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.memory(
                  base64Decode(widget.value!),
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  semanticLabel: 'Chứng từ đã chọn',
                ),
              ),
            ),
      title: Text(
        widget.readingAmount
            ? 'Đang đọc số tiền…'
            : busy
            ? 'Đang mở ảnh…'
            : widget.value == null
            ? 'Thêm ảnh'
            : 'Đổi ảnh',
        style: const TextStyle(fontSize: 15, color: Color(0xff0066cc)),
      ),
      trailing: busy || widget.readingAmount
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : widget.value == null
          ? const Icon(CupertinoIcons.plus, size: 18, color: Color(0xff8e8e93))
          : IconButton(
              tooltip: 'Bỏ ảnh',
              onPressed: () => widget.onChanged(null),
              icon: const Icon(
                CupertinoIcons.xmark_circle_fill,
                color: Color(0xff8e8e93),
                size: 20,
              ),
            ),
    ),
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
  decoration: const InputDecoration(labelText: 'Số tiền (VND)', hintText: '0'),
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
      backgroundColor: const Color(0xfff2f2f7),
      appBar: AppBar(
        title: const Text('Thêm bill'),
        backgroundColor: const Color(0xfff2f2f7),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                Text(
                  widget.group.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xff6c6c70),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'VND',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xff6c6c70)),
                ),
                Semantics(
                  label: 'Số tiền (VND)',
                  child: TextField(
                    key: const ValueKey('bill-amount'),
                    controller: amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w600,
                      color: Color(0xff1c1c1e),
                      letterSpacing: -1,
                    ),
                    decoration: const InputDecoration(
                      hintText: '0',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                    onChanged: (_) => setState(() {
                      editVersion++;
                      amountFromImage = null;
                      if (scanned != null) {
                        scanMessage = 'Đang chia theo số tiền bạn nhập.';
                      }
                    }),
                  ),
                ),
                const SizedBox(height: 20),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ColoredBox(
                    color: Colors.white,
                    child: Column(
                      children: [
                        Semantics(
                          label: 'Tên khoản chi',
                          child: TextField(
                            key: const ValueKey('bill-title'),
                            controller: title,
                            maxLength: 120,
                            decoration: const InputDecoration(
                              hintText: 'Ăn gì, chơi ở đâu?',
                              counterText: '',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.all(16),
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 16,
                          color: Color(0xfff2f2f7),
                        ),
                        EvidencePicker(
                          value: evidence,
                          readingAmount: reading,
                          onBusyChanged: (value) =>
                              setState(() => picking = value),
                          onChanged: scanEvidence,
                        ),
                      ],
                    ),
                  ),
                ),
                if (scanMessage != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      scanMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xff6c6c70),
                      ),
                    ),
                  ),
                ],
                if (scanned != null &&
                    !scanned!.foreignCurrency &&
                    scanned!.automaticAmount == null)
                  ...scanned!.candidates
                      .take(6)
                      .map(
                        (candidate) => ListTile(
                          title: Text(money(candidate.amount)),
                          subtitle: Text(
                            candidate.source,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(CupertinoIcons.plus_circle),
                          onTap: () => setState(() {
                            editVersion++;
                            amount.text = candidate.amount.toString();
                            amountFromImage = candidate.amount;
                            scanMessage =
                                'Đã chọn ${money(candidate.amount)} · Đã tính phần chia';
                          }),
                        ),
                      ),
                const SizedBox(height: 24),
                CupertinoSlidingSegmentedControl<bool>(
                  groupValue: manualSplit,
                  backgroundColor: const Color(0xffe5e5ea),
                  children: const {
                    false: Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Chia đều',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xff1c1c1e),
                        ),
                      ),
                    ),
                    true: Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Tự nhập',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xff1c1c1e),
                        ),
                      ),
                    ),
                  },
                  onValueChanged: (value) {
                    if (value != null) setState(() => manualSplit = value);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Chia cho',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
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
                      child: Text(all ? 'Bỏ chọn' : 'Tất cả'),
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
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          backgroundColor: const Color(0xffe5e5ea),
                          selectedColor: const Color(0xffe1edfc),
                          checkmarkColor: const Color(0xff0066cc),
                          labelStyle: TextStyle(
                            color: selected.contains(m.id)
                                ? const Color(0xff0066cc)
                                : const Color(0xff6c6c70),
                          ),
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
                  const SizedBox(height: 12),
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          for (final (index, member)
                              in widget.group.members.indexed)
                            if (selected.contains(member.id))
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      member.name,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 130,
                                    child: Semantics(
                                      label:
                                          'Phần tiền ${member.name} (người ${index + 1})',
                                      child: TextField(
                                        key: ValueKey('share-${member.id}'),
                                        controller: shareControllers[member.id],
                                        keyboardType: TextInputType.number,
                                        textAlign: TextAlign.right,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(10),
                                        ],
                                        decoration: const InputDecoration(
                                          suffixText: 'đ',
                                          hintText: '0',
                                          filled: false,
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Đã nhập ${money(entered)} / ${money(value)} · ${difference > 0
                          ? 'Còn thiếu ${money(difference)}'
                          : difference < 0
                          ? 'Vượt ${money(-difference)}'
                          : selected.isEmpty || manualShares.values.any((n) => n < 0)
                          ? 'Nhập tiền từng người.'
                          : 'Khớp tổng bill'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
                if (!manualSplit && shares.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(
                      '${selected.length} người',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xff6c6c70),
                      ),
                    ),
                    subtitle: useFund
                        ? const Text(
                            'Không ghi nợ cá nhân',
                            style: TextStyle(fontSize: 12),
                          )
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${money(shares.values.first)} / người',
                          style: const TextStyle(fontSize: 14),
                        ),
                        const SizedBox(width: 4),
                        const Icon(CupertinoIcons.chevron_down, size: 12),
                      ],
                    ),
                    children: shares.entries
                        .map(
                          (s) => ListTile(
                            dense: true,
                            title: Text(widget.group.memberName(s.key)),
                            trailing: Text(money(s.value)),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('payer-$payer-$all'),
                  initialValue: payer,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      CupertinoIcons.creditcard,
                      size: 20,
                      color: Color(0xff6c6c70),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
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
                if (useFund)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      payer == fundId
                          ? 'Quỹ khả dụng ${money(widget.group.balances.available)}${widget.actor != widget.group.treasurer ? ' · Chờ thủ quỹ xác nhận' : ''}'
                          : 'Quỹ hoàn ${widget.group.memberName(payer)} ${money(value)} sau khi xác nhận.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xff6c6c70),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                ExpansionTile(
                  title: const Text(
                    'Thêm chi tiết',
                    style: TextStyle(fontSize: 14, color: Color(0xff6c6c70)),
                  ),
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ngày'),
                      trailing: Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(occurredOn),
                      ),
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
                        hintText: 'Ghi chú',
                        counterText: '',
                      ),
                    ),
                  ],
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: busy || reading || picking ? null : submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff0066cc),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(busy ? 'Đang lưu…' : 'Thêm bill'),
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
                const Text('Số dư cập nhật khi người nhận xác nhận nhận tiền.'),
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
            helperText: 'Dòng đầu tiên là bạn.',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Dùng quỹ chung'),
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
