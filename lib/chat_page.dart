import 'package:flutter/material.dart';
import 'ledger.dart';
import 'repository.dart';

class ChatPage extends StatefulWidget {
  final BillRepository repository;
  final String groupId, actor;
  const ChatPage({
    super.key,
    required this.repository,
    required this.groupId,
    required this.actor,
  });
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final draft = TextEditingController();
  final scroll = ScrollController();
  BillGroup? group;
  late String actor = widget.actor;
  String? error, requestId;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    draft.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() => error = null);
    try {
      final groups = await widget.repository.groups();
      final loaded = groups.firstWhere((g) => g.id == widget.groupId);
      require(loaded.hasMember(actor), 'Bạn không thuộc nhóm này.');
      if (mounted) setState(() => group = loaded);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Không tải được cuộc trò chuyện. Hãy thử lại.');
      }
    }
  }

  Future<void> send() async {
    if (busy || draft.text.trim().isEmpty) return;
    setState(() {
      busy = true;
      error = null;
    });
    requestId ??= newId();
    final id = requestId!, sender = actor, text = draft.text;
    try {
      BillGroup? saved;
      await widget.repository.update(widget.groupId, (g) {
        g.sendMessage(id: id, actor: sender, text: text);
        saved = g;
      });
      if (!mounted) return;
      setState(() {
        group = saved;
        draft.clear();
        requestId = null;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is RuleError
              ? e.message
              : 'Chưa lưu được tin nhắn. Nội dung vẫn được giữ để thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = group;
    final canSend =
        g != null &&
        g.members.firstWhere((m) => m.id == actor).accountId != null;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(g?.name ?? 'Chat nhóm', overflow: TextOverflow.ellipsis),
            if (g != null)
              Text(
                '${g.members.length} thành viên · Chat nhóm',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        actions: [
          if (g != null)
            PopupMenuButton<String>(
              tooltip: 'Đổi vai thử nghiệm',
              onSelected: busy
                  ? null
                  : (id) => setState(() {
                      actor = id;
                      requestId = null;
                    }),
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
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                // shortcut: chat is local, use authenticated server delivery before enabling messages across devices.
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    'Bản thử nghiệm · Tin nhắn chỉ lưu trên thiết bị này.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                      semanticsLabel: error,
                    ),
                  ),
                Expanded(
                  child: g == null
                      ? Center(
                          child: error != null
                              ? TextButton(
                                  onPressed: load,
                                  child: const Text('Thử lại'),
                                )
                              : const CircularProgressIndicator(),
                        )
                      : g.messages.isEmpty
                      ? const Center(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.forum_outlined,
                                    size: 52,
                                    color: Color(0xff4148bc),
                                  ),
                                  SizedBox(height: 16),
                                  Text(
                                    'Hẹn kèo đầu tiên nhé!',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 20,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Rủ đi ăn, chốt giờ hẹn, chuyện gì của nhóm cũng có chỗ ở đây.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scroll,
                          reverse: true,
                          padding: const EdgeInsets.all(16),
                          itemCount: g.messages.length,
                          itemBuilder: (_, index) {
                            final m = g.messages[g.messages.length - index - 1],
                                mine = m.senderId == actor;
                            final date = DateTime.parse(m.createdAt).toLocal();
                            final stamp =
                                '${date.day}/${date.month} · ${TimeOfDay.fromDateTime(date).format(context)}';
                            return Align(
                              alignment: mine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: .86,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: mine
                                        ? const Color(0xffe3e6ff)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        mine &&
                                                g.memberName(m.senderId) !=
                                                    'Bạn'
                                            ? 'Bạn · ${g.memberName(m.senderId)}'
                                            : g.memberName(m.senderId),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(m.text),
                                      const SizedBox(height: 8),
                                      Text(
                                        '$stamp${mine ? ' · Đã lưu trên máy' : ''}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                if (g != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    child: Column(
                      children: [
                        if (!canSend)
                          const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text('Liên kết tài khoản để gửi tin nhắn.'),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: draft,
                                enabled: canSend && !busy,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 2000,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText: 'Tin nhắn',
                                  hintText: 'Nhắn cả nhóm…',
                                  counterText: '',
                                ),
                                onChanged: (_) =>
                                    setState(() => requestId = null),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              tooltip: 'Gửi tin nhắn',
                              onPressed:
                                  canSend &&
                                      !busy &&
                                      draft.text.trim().isNotEmpty
                                  ? send
                                  : null,
                              icon: busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
