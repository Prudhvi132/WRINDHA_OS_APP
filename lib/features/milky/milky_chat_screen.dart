import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';
import 'milky_controller.dart';
import 'milky_models.dart';
import 'milky_rule_engine.dart';
import 'milky_screen_registry.dart';

/// Dedicated chat & voice interface for Milky, WrindhaOS's productivity assistant.
class MilkyChatScreen extends StatefulWidget {
  final MilkyController? controller;
  final void Function(MilkyNavigationTarget target)? onNavigate;

  const MilkyChatScreen({
    super.key,
    this.controller,
    this.onNavigate,
  });

  @override
  State<MilkyChatScreen> createState() => _MilkyChatScreenState();
}

class _MilkyChatScreenState extends State<MilkyChatScreen> with WidgetsBindingObserver {
  late final MilkyController _controller;
  late final bool _ownsController;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      final appProvider = Provider.of<AppProvider>(context, listen: false);
      _controller = MilkyController(
        engine: MilkyRuleEngine(workspace: AppProviderMilkyWorkspace(appProvider)),
      );
      _ownsController = true;
    }
    _controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _controller.handleLifecyclePaused();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submitText([String? preset]) async {
    final text = (preset ?? _textController.text).trim();
    if (text.isEmpty) return;
    if (preset == null) {
      _textController.clear();
    }
    final target = await _controller.sendMessage(text, fromVoice: false);
    if (target != null && mounted) {
      _handleNavigation(target);
    }
  }

  void _handleNavigation(MilkyNavigationTarget target) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(target);
      return;
    }
    final entry = MilkyScreenRegistry.get(target);
    if (entry == null) return;
    Navigator.of(context).push(MaterialPageRoute(builder: entry.builder));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppTheme.darkBg : AppTheme.background;
    final surfaceColor = isDark ? AppTheme.darkCardBg : AppTheme.cardSurface;
    final textPrimary = isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
    final textSecondary = isDark ? AppTheme.darkTextSecondary : AppTheme.textSecondary;
    final borderColor = isDark ? AppTheme.darkCardBorder : AppTheme.borderLight;

    final messages = _controller.messages;
    final lastAssistantChips = messages.isNotEmpty && !messages.last.isUser
        ? messages.last.suggestionChips
        : const <String>[];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppTheme.primaryAccent.withOpacity(0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome, color: AppTheme.primaryAccent, size: 20),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Milky',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                Text(
                  _controller.isListening
                      ? 'Listening...'
                      : _controller.isSpeaking
                          ? 'Speaking...'
                          : 'WrindhaOS Assistant',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_controller.isSpeaking)
            IconButton(
              tooltip: 'Stop speaking',
              icon: const Icon(Icons.stop_circle_outlined, color: AppTheme.primaryAccent),
              onPressed: _controller.stopSpeaking,
            ),
          IconButton(
            tooltip: _controller.ttsEnabled ? 'Mute voice replies' : 'Enable voice replies',
            icon: Icon(
              _controller.ttsEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: textSecondary,
            ),
            onPressed: _controller.toggleTtsEnabled,
          ),
          IconButton(
            tooltip: 'New conversation',
            icon: Icon(Icons.refresh_rounded, color: textSecondary),
            onPressed: _controller.clearConversation,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _ModeSelectorBar(
              currentMode: _controller.mode,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              textPrimary: textPrimary,
              onSelect: _controller.setMode,
            ),
            if (_controller.isListening)
              _VoiceListeningBanner(
                transcript: _controller.liveTranscript,
                onStop: _controller.stopVoiceInput,
              ),
            if (_controller.voiceError != null)
              _VoiceErrorBanner(
                message: _controller.voiceError!,
                onDismiss: _controller.clearVoiceError,
              ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                itemCount: messages.length + (_controller.isProcessing ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == messages.length) {
                    return _TypingIndicatorBubble(surfaceColor: surfaceColor, borderColor: borderColor);
                  }
                  final msg = messages[index];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _MessageBubble(
                        message: msg,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        textPrimary: textPrimary,
                        borderColor: borderColor,
                      ),
                      if (msg.proposedPlan != null && msg.proposedPlan!.writableBlocks.isNotEmpty)
                        _ProposedPlanCard(
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          blockCount: msg.proposedPlan!.writableBlocks.length,
                          onApprove: () => _submitText('Yes'),
                          onCancel: () => _submitText('No'),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (lastAssistantChips.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: lastAssistantChips.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final chip = lastAssistantChips[index];
                    return ActionChip(
                      label: Text(
                        chip,
                        style: TextStyle(fontSize: 12, color: textPrimary),
                      ),
                      backgroundColor: surfaceColor,
                      side: BorderSide(color: borderColor),
                      onPressed: () => _submitText(chip),
                    );
                  },
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submitText(),
                      style: TextStyle(color: textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Ask Milky anything...',
                        hintStyle: TextStyle(color: textSecondary),
                        filled: true,
                        fillColor: isDark ? AppTheme.darkIconBg : AppTheme.inputBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: _controller.isListening ? 'Stop listening' : 'Speak to Milky',
                    style: IconButton.styleFrom(
                      backgroundColor: _controller.isListening
                          ? AppTheme.primaryAccent
                          : AppTheme.primaryAccent.withOpacity(0.12),
                    ),
                    icon: Icon(
                      _controller.isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      color: _controller.isListening ? Colors.white : AppTheme.primaryAccent,
                    ),
                    onPressed: _controller.isListening
                        ? _controller.stopVoiceInput
                        : () => _controller.startVoiceInput(onNavigate: _handleNavigation),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Send message',
                    style: IconButton.styleFrom(backgroundColor: AppTheme.primaryAccent),
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    onPressed: () => _submitText(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final MilkyMessage message;
  final bool isDark;
  final Color surfaceColor;
  final Color textPrimary;
  final Color borderColor;

  const _MessageBubble({
    required this.message,
    required this.isDark,
    required this.surfaceColor,
    required this.textPrimary,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: isUser
              ? AppTheme.primaryAccent
              : (message.isError
                  ? Colors.red.withOpacity(isDark ? 0.2 : 0.08)
                  : surfaceColor),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser ? null : Border.all(color: message.isError ? Colors.redAccent : borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.fromVoice && isUser)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.mic, size: 12, color: Colors.white.withOpacity(0.85)),
                    const SizedBox(width: 4),
                    Text(
                      'Voice',
                      style: TextStyle(fontSize: 10, color: Colors.white.withOpacity(0.85)),
                    ),
                  ],
                ),
              ),
            Text(
              message.text,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: isUser ? Colors.white : textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatelessWidget {
  final Color surfaceColor;
  final Color borderColor;

  const _TypingIndicatorBubble({required this.surfaceColor, required this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: const Text('Milky is thinking...', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic)),
      ),
    );
  }
}

class _VoiceListeningBanner extends StatelessWidget {
  final String transcript;
  final VoidCallback onStop;

  const _VoiceListeningBanner({required this.transcript, required this.onStop});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: AppTheme.primaryAccent.withOpacity(0.14),
      child: Row(
        children: [
          const Icon(Icons.graphic_eq, color: AppTheme.primaryAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              transcript.isEmpty ? 'Listening... speak your command' : transcript,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(onPressed: onStop, child: const Text('Stop')),
        ],
      ),
    );
  }
}

class _ModeSelectorBar extends StatelessWidget {
  final MilkyMode currentMode;
  final Color surfaceColor;
  final Color borderColor;
  final Color textPrimary;
  final ValueChanged<MilkyMode> onSelect;

  const _ModeSelectorBar({
    required this.currentMode,
    required this.surfaceColor,
    required this.borderColor,
    required this.textPrimary,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          _buildChip('Assistant', MilkyMode.assistant),
          const SizedBox(width: 8),
          _buildChip('Tutorial', MilkyMode.tutorial),
          const SizedBox(width: 8),
          _buildChip('Auto Plan', MilkyMode.planning),
        ],
      ),
    );
  }

  Widget _buildChip(String label, MilkyMode mode) {
    final selected = currentMode == mode;
    return Expanded(
      child: ChoiceChip(
        label: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : textPrimary,
            ),
          ),
        ),
        selected: selected,
        selectedColor: AppTheme.primaryAccent,
        backgroundColor: surfaceColor,
        side: BorderSide(color: selected ? AppTheme.primaryAccent : borderColor),
        onSelected: (_) => onSelect(mode),
      ),
    );
  }
}

class _ProposedPlanCard extends StatelessWidget {
  final Color surfaceColor;
  final Color borderColor;
  final Color textPrimary;
  final int blockCount;
  final VoidCallback onApprove;
  final VoidCallback onCancel;

  const _ProposedPlanCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.textPrimary,
    required this.blockCount,
    required this.onApprove,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Save $blockCount focus block(s) to Timetable?',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textPrimary),
            ),
          ),
          TextButton(onPressed: onCancel, child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryAccent, foregroundColor: Colors.white),
            onPressed: onApprove,
            child: const Text('Approve'),
          ),
        ],
      ),
    );
  }
}

class _VoiceErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const _VoiceErrorBanner({required this.message, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: Colors.amber.withOpacity(0.18),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: Colors.amber),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 12))),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            onPressed: onDismiss,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}
