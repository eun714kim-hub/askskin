import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/skin_analysis.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 진단 결과 연동 AI 상담 화면
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.analysis});
  final SkinAnalysis? analysis;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final t = text ?? _input.text;
    if (t.trim().isEmpty) return;
    _input.clear();
    ref.read(chatProvider(widget.analysis).notifier).send(t);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = chatProvider(widget.analysis);
    final chat = ref.watch(provider);
    ref.listen(provider, (prev, next) {
      if (prev?.messages.length != next.messages.length ||
          prev?.typing != next.typing) {
        _scrollToEnd();
      }
    });

    return Scaffold(
      appBar: const AskSkinTopBar(title: 'AskSkin AI'),
      extendBodyBehindAppBar: true,
      body: CreamBackground(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 56),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  children: [
                    for (final m in chat.messages)
                      m.role == ChatRole.user
                          ? _UserBubble(m.text)
                          : _BotBubble(message: m),
                    if (chat.typing) const _BotRow(child: _TypingDots()),
                    if (chat.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            Text(
                              chat.error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.warn,
                                fontSize: 13.5,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  ref.read(provider.notifier).retry(),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('다시 시도'),
                            ),
                          ],
                        ),
                      ),
                    if (!chat.typing && chat.quickReplies.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      for (final q in chat.quickReplies)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 240),
                              child: QuickReplyChip(
                                label: q,
                                onTap: () => _send(q),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              _InputBar(
                controller: _input,
                onSend: _send,
                enabled: !chat.typing,
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 8, top: 2),
                child: DisclaimerText(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 56, top: 6, bottom: 10),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.userBubble,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
                topRight: Radius.circular(6),
              ),
            ),
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const CircleAvatar(
          radius: 13,
          backgroundColor: Color(0xFF5E5A52),
          child: Icon(Icons.person, size: 18, color: AppColors.cream),
        ),
      ],
    ),
  );
}

class _BotRow extends StatelessWidget {
  const _BotRow({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 20, top: 6, bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.card,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.line),
          ),
          child: const Center(child: AskSkinLogo(size: 24)),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
                topLeft: Radius.circular(6),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF5A4E36).withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ],
    ),
  );
}

class _BotBubble extends StatelessWidget {
  const _BotBubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) => _BotRow(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message.text, style: const TextStyle(fontSize: 15, height: 1.6)),
        if (message.tips.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.line),
          ),
          const Text(
            '💡 추천 관리법',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final t in message.tips) CheckLine(t),
        ],
      ],
    ),
  );
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final v = math.sin((_c.value * 2 * math.pi) - i * 0.9);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: 7,
          height: 7,
          transform: Matrix4.translationValues(0, -3 * math.max(0, v), 0),
          decoration: BoxDecoration(
            color: AppColors.moss.withValues(
              alpha: 0.45 + 0.4 * math.max(0, v),
            ),
            shape: BoxShape.circle,
          ),
        );
      }),
    ),
  );
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.onSend,
    required this.enabled,
  });
  final TextEditingController controller;
  final void Function([String?]) onSend;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
    child: Container(
      padding: const EdgeInsets.only(left: 18, right: 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: const InputDecoration(
                hintText: '메시지를 입력하세요...',
                hintStyle: TextStyle(color: AppColors.inkSoft),
                border: InputBorder.none,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Material(
              color: enabled
                  ? AppColors.forest
                  : AppColors.moss.withValues(alpha: 0.5),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: enabled ? () => onSend() : null,
                child: const SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.send_rounded,
                    color: Colors.white,
                    size: 20,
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
