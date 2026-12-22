import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../screens/analytics_screen.dart';
import '../../screens/calendar_screen.dart';
import '../../screens/expense_tracker_screen.dart';
import '../../screens/focus_timer_screen.dart';
import '../../screens/habit_tracker_screen.dart';
import '../../screens/notes_screen.dart';
import '../../screens/personal_growth_screen.dart';
import '../../screens/pro_plans_screen.dart';
import '../../screens/profile_screen.dart';
import '../../screens/studies_screen.dart';
import '../../screens/todo_screen.dart';
import '../../theme/app_theme.dart';
import 'milky_controller.dart';
import 'milky_models.dart';
import 'milky_rule_engine.dart';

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
    Widget destination;
    switch (target) {
      case MilkyNavigationTarget.focusCentre:
        destination = const FocusTimerScreen();
        break;
      case MilkyNavigationTarget.todo:
        destination = const TodoScreen();
        break;
      case MilkyNavigationTarget.habits:
        destination = const HabitTrackerScreen();
        break;
      case MilkyNavigationTarget.timetable:
        destination = const CalendarScreen();
        break;
      case MilkyNavigationTarget.goals:
        destination = const PersonalGrowthScreen();
        break;
      case MilkyNavigationTarget.studies:
        destination = const StudiesScreen();
        break;
      case MilkyNavigationTarget.analytics:
        destination = const AnalyticsScreen();
        break;
      case MilkyNavigationTarget.expenses:
        destination = const ExpenseTrackerScreen();
        break;
      case MilkyNavigationTarget.notes:
        destination = const NotesScreen();
        break;
      case MilkyNavigationTarget.profile:
        destination = const ProfileScreen();
        break;
      case MilkyNavigationTarget.plans:
        destination = const ProPlansScreen();
        break;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => destination));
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
                  return _MessageBubble(
                    message: msg,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    textPrimary: textPrimary,
                    borderColor: borderColor,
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
