import 'package:flutter/foundation.dart';
import 'milky_models.dart';
import 'milky_nlu.dart';
import 'milky_rule_engine.dart';
import 'milky_voice_service.dart';

/// Unified ChangeNotifier coordinating Milky's chat state, rule engine,
/// and voice I/O so text and voice share one conversational pipeline.
class MilkyController extends ChangeNotifier {
  final MilkyRuleEngine _engine;
  final MilkyVoiceService _voiceService;

  final List<MilkyMessage> _messages = [];
  MilkyContext? _context;
  MilkyMode _mode = MilkyMode.assistant;
  bool _isProcessing = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  bool _ttsEnabled = true;
  String _liveTranscript = '';
  String? _voiceError;
  String? _lastFinalVoiceTranscript;
  DateTime? _lastVoiceProcessedAt;
  int _userMsgSeq = 0;

  MilkyController({
    required MilkyRuleEngine engine,
    MilkyVoiceService? voiceService,
  })  : _engine = engine,
        _voiceService = voiceService ?? DeviceMilkyVoiceService() {
    _seedWelcomeMessage();
  }

  List<MilkyMessage> get messages => List.unmodifiable(_messages);
  MilkyMode get mode => _mode;
  bool get isProcessing => _isProcessing;
  bool get isListening => _isListening;
  bool get isSpeaking => _isSpeaking;
  bool get ttsEnabled => _ttsEnabled;
  String get liveTranscript => _liveTranscript;
  String? get voiceError => _voiceError;

  Future<void> setMode(MilkyMode newMode) async {
    if (_mode == newMode) return;
    _mode = newMode;
    notifyListeners();
    if (newMode == MilkyMode.tutorial) {
      await sendMessage('Start tutorial mode');
    } else if (newMode == MilkyMode.planning) {
      await sendMessage('Organize my day');
    }
  }

  void _seedWelcomeMessage() {
    _messages.add(
      MilkyMessage(
        id: 'milky_welcome',
        text: "Hello! I'm Milky, your personal productivity assistant. I'll help you organize your day, manage responsibilities, build habits, and get the most out of WrindhaOS.",
        isUser: false,
        timestamp: DateTime.now(),
        intentId: MilkyIntentId.greeting,
        category: MilkyCategory.general,
        suggestionChips: const [
          'Learn how to use WrindhaOS',
          'Organize my productivity',
          "Show today's tasks",
          'Plan my week',
        ],
      ),
    );
  }

  void toggleTtsEnabled() {
    _ttsEnabled = !_ttsEnabled;
    if (!_ttsEnabled && _isSpeaking) {
      stopSpeaking();
    }
    notifyListeners();
  }

  void clearVoiceError() {
    if (_voiceError != null) {
      _voiceError = null;
      notifyListeners();
    }
  }

  /// Unified message entry point for both typed text and recognized speech.
  Future<MilkyNavigationTarget?> sendMessage(
    String rawText, {
    bool fromVoice = false,
  }) async {
    final sanitized = MilkyNlu.sanitizeInput(rawText);
    if (sanitized.isEmpty) {
      if (fromVoice) {
        _voiceError = "I didn't hear anything. Please tap the mic and try again.";
        notifyListeners();
      }
      return null;
    }

    if (_isProcessing) return null;

    // Duplicate-execution guard for rapid identical final voice callbacks.
    final now = DateTime.now();
    if (fromVoice &&
        _lastFinalVoiceTranscript == sanitized.toLowerCase() &&
        _lastVoiceProcessedAt != null &&
        now.difference(_lastVoiceProcessedAt!).inSeconds < 2) {
      return null;
    }

    if (fromVoice) {
      _lastFinalVoiceTranscript = sanitized.toLowerCase();
      _lastVoiceProcessedAt = now;
    }

    _voiceError = null;
    _liveTranscript = '';
    _isProcessing = true;
    _userMsgSeq++;

    _messages.add(
      MilkyMessage(
        id: 'user_${now.microsecondsSinceEpoch}_$_userMsgSeq',
        text: sanitized,
        isUser: true,
        timestamp: now,
        fromVoice: fromVoice,
      ),
    );
    notifyListeners();

    try {
      final result = await _engine.processInput(
        sanitized,
        currentContext: _context,
        fromVoice: fromVoice,
        now: now,
      );
      _context = result.nextContext;
      _messages.add(result.reply);
      _isProcessing = false;
      notifyListeners();

      if (_ttsEnabled && !result.reply.isError) {
        await _voiceService.speak(
          result.reply.spokenText ?? result.reply.text,
          onSpeakingChanged: (speaking) {
            _isSpeaking = speaking;
            notifyListeners();
          },
        );
      }

      return result.reply.navigationTarget;
    } catch (_) {
      _isProcessing = false;
      _messages.add(
        MilkyMessage(
          id: 'err_${DateTime.now().microsecondsSinceEpoch}',
          text: 'Something went wrong while processing that request. Please try again.',
          isUser: false,
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      notifyListeners();
      return null;
    }
  }

  /// Start push-to-talk speech recognition.
  Future<void> startVoiceInput({
    void Function(MilkyNavigationTarget target)? onNavigate,
  }) async {
    if (_isListening || _isProcessing) return;
    _voiceError = null;
    _liveTranscript = '';
    notifyListeners();

    final started = await _voiceService.startListening(
      onTranscript: (text, isFinal) async {
        _liveTranscript = text;
        notifyListeners();
        if (isFinal) {
          await _voiceService.stopListening();
          _isListening = false;
          notifyListeners();
          final target = await sendMessage(text, fromVoice: true);
          if (target != null && onNavigate != null) {
            onNavigate(target);
          }
        }
      },
      onListeningChanged: (listening) {
        _isListening = listening;
        if (!listening && _liveTranscript.trim().isEmpty && _voiceError == null) {
          // Stopped cleanly without speech.
        }
        notifyListeners();
      },
      onError: (err) {
        _isListening = false;
        _liveTranscript = '';
        _voiceError = err;
        notifyListeners();
      },
    );

    if (!started) {
      _isListening = false;
      notifyListeners();
    }
  }

  Future<void> stopVoiceInput() async {
    await _voiceService.stopListening();
    _isListening = false;
    final pending = _liveTranscript.trim();
    _liveTranscript = '';
    notifyListeners();
    if (pending.isNotEmpty) {
      await sendMessage(pending, fromVoice: true);
    }
  }

  Future<void> stopSpeaking() async {
    await _voiceService.stopSpeaking();
    _isSpeaking = false;
    notifyListeners();
  }

  /// Handle app lifecycle backgrounding safely so mic is never left active.
  Future<void> handleLifecyclePaused() async {
    await _voiceService.stopListening();
    await _voiceService.stopSpeaking();
    _isListening = false;
    _isSpeaking = false;
    _liveTranscript = '';
    notifyListeners();
  }

  void clearConversation() {
    _messages.clear();
    _context = null;
    _voiceError = null;
    _liveTranscript = '';
    _seedWelcomeMessage();
    notifyListeners();
  }

  @override
  void dispose() {
    _voiceService.dispose();
    super.dispose();
  }
}
