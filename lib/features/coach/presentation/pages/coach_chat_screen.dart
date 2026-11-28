import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:untitled/core/constants/app_colors.dart';
import 'package:untitled/features/coach/domain/entities/chat_message.dart';
import 'package:untitled/features/coach/domain/repositories/coach_repository.dart';
import 'package:untitled/core/localization/app_localizations.dart';

// Values from the Figma "ai-chat-screen" frame (375:2403).
class _ChatColors {
  static const background = AppColors.background; // #F7F3E7
  static const primaryDark = AppColors.primary; // #15271B
  static const userBubble = AppColors.primary; // #15271B
  static const cardWhite = Colors.white;
  static const textPrimary = AppColors.textDark; // #1E293B
  static const textSecondary = AppColors.textSecondary; // #64748B
  static const activeGreen = AppColors.accentGreen; // #95C637
  static const badgeBg = AppColors.selection; // #EBF5DB
  static const badgeText = AppColors.primary; // #15271B
  static const border = AppColors.border; // #E2E8F0
}

/// Shared chat UI for both the Fitness Coach and the AI Nutrition Coach —
/// only the persona (title/systemPrompt/greeting) differs between the two.
class CoachChatScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final String systemPrompt;
  final String greeting;
  final String avatarAsset;
  final List<String> suggestions;

  const CoachChatScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.systemPrompt,
    required this.greeting,
    this.avatarAsset = 'assets/ai.png',
    this.suggestions = const [],
  });

  @override
  State<CoachChatScreen> createState() => _CoachChatScreenState();
}

class _CoachChatScreenState extends State<CoachChatScreen> {
  final List<ChatMessage> _messages = [];
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _messages.add(ChatMessage(role: ChatRole.model, text: widget.greeting, sentAt: DateTime.now()));
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputController.text).trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _messages.add(ChatMessage(role: ChatRole.user, text: text, sentAt: DateTime.now()));
      _inputController.clear();
      _sending = true;
      _error = null;
    });
    _scrollToBottom();

    try {
      final repository = context.read<CoachRepository>();
      final reply = await repository.sendMessage(
        systemPrompt: widget.systemPrompt,
        history: _messages,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(ChatMessage(role: ChatRole.model, text: reply, sentAt: DateTime.now()));
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = context.tr('coach_error_unreachable');
        _sending = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  String _formatTime(DateTime time) {
    return MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(time));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ChatColors.background,
      appBar: _buildAppBar(),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                itemCount: _messages.length + (_sending ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length) {
                    return _buildTypingBubble();
                  }
                  return _buildBubble(_messages[index]);
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(_error!, style: const TextStyle(fontSize: 11, color: Colors.redAccent)),
              ),
            if (widget.suggestions.isNotEmpty) _buildSuggestions(),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _ChatColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: _ChatColors.textPrimary,
      titleSpacing: 12,
      automaticallyImplyLeading: false,
      toolbarHeight: 64,
      shape: const Border(bottom: BorderSide(color: _ChatColors.border)),
      leadingWidth: 70,
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _ChatColors.border),
              ),
              child: const Icon(Icons.arrow_back_rounded, size: 18, color: _ChatColors.textPrimary),
            ),
          ),
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  widget.title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _ChatColors.textPrimary),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _ChatColors.badgeBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  context.tr('coach_badge').toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: _ChatColors.badgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(color: _ChatColors.activeGreen, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text(
                context.tr('coach_active_now'),
                style: const TextStyle(fontSize: 12, color: _ChatColors.textSecondary, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    return ClipOval(
      child: Image.asset(
        widget.avatarAsset,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => CircleAvatar(
          radius: 22,
          backgroundColor: widget.accentColor.withValues(alpha: 0.15),
          child: Icon(widget.icon, size: 22, color: widget.accentColor),
        ),
      ),
    );
  }

  Widget _buildBubble(ChatMessage message) {
    final isUser = message.role == ChatRole.user;

    final bubble = Container(
      padding: const EdgeInsets.all(14),
      constraints: const BoxConstraints(maxWidth: 280),
      decoration: BoxDecoration(
        color: isUser ? _ChatColors.userBubble : _ChatColors.cardWhite,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(isUser ? 20 : 4),
          topRight: const Radius.circular(20),
          bottomLeft: const Radius.circular(20),
          bottomRight: Radius.circular(isUser ? 4 : 20),
        ),
        border: isUser ? null : Border.all(color: _ChatColors.border),
        boxShadow: [
          isUser
              ? const BoxShadow(color: Color(0x0F15271B), blurRadius: 4, offset: Offset(0, 4))
              : const BoxShadow(color: Color(0x050F172A), blurRadius: 3, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              message.text,
              style: TextStyle(
                fontSize: 14,
                color: isUser ? Colors.white : _ChatColors.textPrimary,
                height: 20 / 14,
              ),
            ),
          ),
          if (message.sentAt != null) ...[
            const SizedBox(height: 6),
            Text(
              _formatTime(message.sentAt!),
              style: TextStyle(
                fontSize: 10,
                color: isUser ? const Color(0x8FFFFFFF) : _ChatColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: isUser
            ? [bubble]
            : [_buildAvatar(), const SizedBox(width: 12), Flexible(child: bubble)],
      ),
    );
  }

  Widget _buildTypingBubble() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAvatar(),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _ChatColors.cardWhite,
              border: Border.all(color: _ChatColors.border),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: _ChatColors.primaryDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final suggestion in widget.suggestions)
              Material(
                color: _ChatColors.cardWhite,
                shape: const StadiumBorder(side: BorderSide(color: _ChatColors.border)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: _sending ? null : () => _send(suggestion),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      suggestion,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _ChatColors.cardWhite,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: _ChatColors.border),
          boxShadow: const [BoxShadow(color: Color(0x050F172A), blurRadius: 6, offset: Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _ChatColors.badgeBg,
                shape: BoxShape.circle,
                border: Border.all(color: _ChatColors.border),
              ),
              child: const Icon(Icons.add_rounded, color: _ChatColors.badgeText, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _inputController,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: context.tr('coach_input_hint'),
                  hintStyle: const TextStyle(fontSize: 14, color: _ChatColors.textSecondary),
                ),
                style: const TextStyle(fontSize: 14, color: _ChatColors.textPrimary),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _send,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _ChatColors.userBubble,
                  shape: BoxShape.circle,
                  border: Border.all(color: _ChatColors.border),
                ),
                child: const Icon(Icons.send_rounded, color: Colors.white, size: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
