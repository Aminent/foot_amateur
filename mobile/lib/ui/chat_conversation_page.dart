import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';

import '../state/auth_controller.dart';
import '../services/chat_service.dart';
import '../services/api_client.dart';

class ChatConversationPage extends StatefulWidget {
  final AuthController auth;
  final dynamic otherUser;
  
  const ChatConversationPage({
    super.key, 
    required this.auth, 
    required this.otherUser
  });

  @override
  State<ChatConversationPage> createState() => _ChatConversationPageState();
}

class _ChatConversationPageState extends State<ChatConversationPage> {
  late ChatService _chatService;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<TeamChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _teamId;

  @override
  void initState() {
    super.initState();
    _chatService = ChatService(ApiClient(token: widget.auth.token));
    _loadMessages();
  }

  @override
  void dispose() {
    _chatService.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Initialize socket
      _chatService.initSocket();

      // Get team info to join room
      final info = await _chatService.getTeamChatInfo();
      if (info.team != null) {
        // Assuming team has an id field, access safely
        final teamData = info.team is Map ? info.team : {};
        if (teamData.containsKey('id')) {
          _teamId = teamData['id'].toString();
          _chatService.joinTeam(_teamId!);
          
          // Listen for new messages
          _chatService.onNewMessage((message) {
            if (mounted) {
              // Avoid duplicates if message was added by sendTeamMessage
              if (!_messages.any((m) => m.id == message.id)) {
                setState(() {
                  _messages.add(message);
                });
                _scrollToBottom();
                
                // Mark as read immediately since we are viewing the chat
                _chatService.markMessagesAsRead([message.id]);
              }
            }
          });
        }
      }

      final result = await _chatService.getTeamMessages();
      if (mounted) {
        setState(() {
          _messages = result.messages;
          _isLoading = false;
        });

        // Mark messages as read
        final unreadMessageIds = result.messages
            .where((msg) => !_chatService.isMessageRead(msg, widget.auth.user?.id.toString() ?? ''))
            .map((msg) => msg.id)
            .toList();
        
        if (unreadMessageIds.isNotEmpty) {
          await _chatService.markMessagesAsRead(unreadMessageIds);
        }
        
        // Scroll to bottom
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToBottom();
        });
      }
    } catch (e) {
      print('Error loading messages: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final messageText = _messageController.text.trim();
    _messageController.clear();

    setState(() {
      _isSending = true;
    });

    try {
      final message = await _chatService.sendTeamMessage(
        message: messageText,
      );

      if (mounted) {
        setState(() {
          if (!_messages.any((m) => m.id == message.id)) {
            _messages.add(message);
          }
          _isSending = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Erreur lors de l\'envoi du message'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  // ── Design inspiré de la maquette « mobile chat » ─────────────────────────────

  static const _header = Color(0xFF0B3C8C);
  static const _wallpaper = Color(0xFFEEF2F8);
  static const _mine = Color(0xFFD6E6FF);
  static const _accent = Color(0xFF1A73E8);
  static const _ink = Color(0xFF111B21);

  bool _showEmoji = false;

  String get _myId => widget.auth.user?.id.toString() ?? '';

  @override
  Widget build(BuildContext context) {
    final teamName = widget.otherUser is Map ? (widget.otherUser['name'] ?? widget.otherUser['teamName']) : null;
    final title = (teamName is String && teamName.isNotEmpty) ? teamName : 'Chat d\'équipe';
    final senders = _messages.map((m) => m.sender.id.toString()).toSet().length;
    final subtitle = _isLoading
        ? 'connexion…'
        : senders > 0
            ? '$senders participant${senders > 1 ? 's' : ''} · ${_messages.length} message${_messages.length > 1 ? 's' : ''}'
            : 'Équipe';

    return Scaffold(
      backgroundColor: _wallpaper,
      appBar: AppBar(
        backgroundColor: _header,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.15),
              border: Border.all(color: Colors.white.withOpacity(0.35), width: 1.5),
            ),
            child: const Icon(Icons.groups_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12, fontWeight: FontWeight.w500)),
            ]),
          ),
        ]),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadMessages,
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: _WallpaperPainter())),
            _isLoading
                ? _buildLoadingState()
                : _messages.isEmpty
                    ? _buildEmptyState()
                    : _buildMessagesList(),
          ]),
        ),
        _buildMessageInput(),
        if (_showEmoji)
          SizedBox(
            height: 280,
            child: EmojiPicker(
              textEditingController: _messageController,
              onEmojiSelected: (_, __) => setState(() {}),
            ),
          ),
      ]),
    );
  }

  Widget _buildLoadingState() {
    return const Center(child: CircularProgressIndicator(color: _accent, strokeWidth: 3));
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.92), borderRadius: BorderRadius.circular(20)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Lottie.asset('assets/start_conversation.json', height: 120, width: 120),
          const SizedBox(height: 12),
          const Text('Commencez la conversation',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 6),
          Text('Envoyez votre premier message à l\'équipe',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
        ]),
      ),
    );
  }

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(d.year, d.month, d.day);
    final diff = a.difference(b).inDays;
    if (diff == 0) return "Aujourd'hui";
    if (diff == 1) return 'Hier';
    const m = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  Widget _buildMessagesList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        final mine = _chatService.isFromCurrentUser(message, _myId);
        final prev = index > 0 ? _messages[index - 1] : null;
        final local = message.createdAt.toLocal();
        final newDay = prev == null || _dayLabel(prev.createdAt.toLocal()) != _dayLabel(local);
        final sameSenderAsPrev = !newDay && prev.sender.id == message.sender.id;
        return Column(children: [
          if (newDay)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 3)],
                ),
                child: Text(_dayLabel(local),
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF54656F))),
              ),
            ),
          TweenAnimationBuilder<double>(
            key: ValueKey(message.id),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (_, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, 8 * (1 - t)),
                child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
              ),
            ),
            child: _buildMessageBubble(message, mine, showTail: !sameSenderAsPrev),
          ),
        ]);
      },
    );
  }

  Color _nameColor(String seed) {
    const palette = [
      Color(0xFF1A73E8), Color(0xFFD93025), Color(0xFF188038), Color(0xFF9334E6),
      Color(0xFFE37400), Color(0xFF007B83), Color(0xFFC5221F), Color(0xFF3949AB),
    ];
    return palette[seed.hashCode.abs() % palette.length];
  }

  Widget _buildMessageBubble(TeamChatMessage message, bool mine, {bool showTail = true}) {
    final senderName = _chatService.getDisplayName(message.sender);
    final name = senderName.isNotEmpty ? senderName : 'Inconnu';
    final readByOthers = message.readBy.any((id) => id != _myId && id != message.sender.id.toString());
    final r = const Radius.circular(14);
    final tail = const Radius.circular(3);

    return Padding(
      padding: EdgeInsets.only(top: showTail ? 6 : 2),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            SizedBox(
              width: 30,
              child: showTail
                  ? CircleAvatar(
                      radius: 14,
                      backgroundColor: _nameColor(name).withOpacity(0.15),
                      child: Text(name[0].toUpperCase(),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _nameColor(name))),
                    )
                  : null,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
              padding: const EdgeInsets.fromLTRB(10, 6, 8, 5),
              decoration: BoxDecoration(
                color: mine ? _mine : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: !mine && showTail ? tail : r,
                  topRight: mine && showTail ? tail : r,
                  bottomLeft: r,
                  bottomRight: r,
                ),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 2, offset: const Offset(0, 1))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!mine && showTail)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(name,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _nameColor(name))),
                  ),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  children: [
                    Text(message.message, style: const TextStyle(fontSize: 15, height: 1.3, color: _ink)),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_chatService.formatMessageTime(message.createdAt),
                            style: TextStyle(
                                fontSize: 10.5,
                                color: mine ? const Color(0xFF4A6A9A) : const Color(0xFF8696A0))),
                        if (mine) ...[
                          const SizedBox(width: 3),
                          Icon(Icons.done_all_rounded,
                              size: 15, color: readByOthers ? const Color(0xFF34B7F1) : const Color(0xFF8696A0)),
                        ],
                      ]),
                    ),
                  ],
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    final hasText = _messageController.text.trim().isNotEmpty;
    return Container(
      color: _wallpaper,
      padding: EdgeInsets.fromLTRB(8, 6, 8, _showEmoji ? 6 : MediaQuery.of(context).padding.bottom + 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 3, offset: const Offset(0, 1))],
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton(
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  setState(() => _showEmoji = !_showEmoji);
                },
                icon: Icon(_showEmoji ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined,
                    color: const Color(0xFF54656F)),
              ),
              Expanded(
                child: TextField(
                  controller: _messageController,
                  onTap: () {
                    if (_showEmoji) setState(() => _showEmoji = false);
                  },
                  onChanged: (_) => setState(() {}),
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  style: const TextStyle(fontSize: 16, color: _ink),
                  decoration: const InputDecoration(
                    hintText: 'Message',
                    hintStyle: TextStyle(color: Color(0xFF8696A0)),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ]),
          ),
        ),
        const SizedBox(width: 6),
        AnimatedScale(
          scale: hasText || _isSending ? 1 : 0.9,
          duration: const Duration(milliseconds: 150),
          child: Material(
            color: hasText ? _accent : const Color(0xFF8AB4F8),
            shape: const CircleBorder(),
            elevation: 1,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSending || !hasText ? null : _sendMessage,
              child: SizedBox(
                width: 50,
                height: 50,
                child: Center(
                  child: _isSending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 22),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Fond discret à motifs (ballons et points) façon papier peint de messagerie.
class _WallpaperPainter extends CustomPainter {
  const _WallpaperPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = const Color(0xFF0B3C8C).withOpacity(0.045);
    final ring = Paint()
      ..color = const Color(0xFF0B3C8C).withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    const step = 56.0;
    var row = 0;
    for (double y = 12; y < size.height; y += step, row++) {
      final offset = row.isEven ? 0.0 : step / 2;
      for (double x = 12 + offset; x < size.width; x += step) {
        if (((x + y) ~/ step) % 3 == 0) {
          canvas.drawCircle(Offset(x, y), 7, ring);
          canvas.drawCircle(Offset(x, y), 2, dot);
        } else {
          canvas.drawCircle(Offset(x, y), 2.2, dot);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
