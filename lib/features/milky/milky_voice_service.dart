import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Callback signatures for Milky's voice engine events.
typedef MilkyTranscriptCallback = void Function(String text, bool isFinal);
typedef MilkyVoiceStatusCallback = void Function(bool isListening);
typedef MilkyTtsStatusCallback = void Function(bool isSpeaking);
typedef MilkyVoiceErrorCallback = void Function(String message);

/// Abstract voice interface so MilkyController can be unit/widget tested
/// cleanly without requiring live device microphone or TTS hardware.
abstract class MilkyVoiceService {
  bool get isListening;
  bool get isSpeaking;

  Future<bool> startListening({
    required MilkyTranscriptCallback onTranscript,
    required MilkyVoiceStatusCallback onListeningChanged,
    required MilkyVoiceErrorCallback onError,
  });

  Future<void> stopListening();

  Future<void> speak(
    String text, {
    required MilkyTtsStatusCallback onSpeakingChanged,
  });

  Future<void> stopSpeaking();

  Future<void> dispose();
}

/// Production voice service using native Android STT (`speech_to_text`)
/// and TTS (`flutter_tts`) with explicit microphone permission handling.
class DeviceMilkyVoiceService implements MilkyVoiceService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _speechInitialized = false;
  bool _ttsInitialized = false;
  bool _isListening = false;
  bool _isSpeaking = false;

  MilkyVoiceStatusCallback? _listeningCallback;
  MilkyTtsStatusCallback? _speakingCallback;

  @override
  bool get isListening => _isListening;

  @override
  bool get isSpeaking => _isSpeaking;

  Future<void> _ensureTtsInitialized() async {
    if (_ttsInitialized) return;
    _ttsInitialized = true;
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.05);

    _tts.setStartHandler(() {
      _isSpeaking = true;
      _speakingCallback?.call(true);
    });
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      _speakingCallback?.call(false);
    });
    _tts.setCancelHandler(() {
      _isSpeaking = false;
      _speakingCallback?.call(false);
    });
    _tts.setErrorHandler((_) {
      _isSpeaking = false;
      _speakingCallback?.call(false);
    });
  }

  @override
  Future<bool> startListening({
    required MilkyTranscriptCallback onTranscript,
    required MilkyVoiceStatusCallback onListeningChanged,
    required MilkyVoiceErrorCallback onError,
  }) async {
    _listeningCallback = onListeningChanged;

    // Always stop TTS playback before activating the microphone.
    if (_isSpeaking) {
      await stopSpeaking();
    }

    // Check and request microphone permission explicitly.
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      status = await Permission.microphone.request();
    }
    if (!status.isGranted) {
      final msg = status.isPermanentlyDenied
          ? 'Microphone permission is permanently denied. Please enable it in Android Settings to use voice commands, or continue typing.'
          : 'Microphone permission was denied. You can grant permission or continue typing below.';
      onError(msg);
      return false;
    }

    try {
      if (!_speechInitialized) {
        _speechInitialized = await _speech.initialize(
          onStatus: (s) {
            final listeningNow = s == 'listening';
            if (_isListening != listeningNow) {
              _isListening = listeningNow;
              _listeningCallback?.call(listeningNow);
            }
          },
          onError: (err) {
            _isListening = false;
            _listeningCallback?.call(false);
            if (kDebugMode) {
              debugPrint('Milky STT error: ${err.errorMsg}');
            }
            onError('Speech recognition could not complete (${err.errorMsg}). Please try again or type your message.');
          },
        );
      }

      if (!_speechInitialized) {
        onError('Speech recognition is unavailable on this device. You can still type to Milky.');
        return false;
      }

      _isListening = true;
      onListeningChanged(true);

      await _speech.listen(
        onResult: (result) {
          onTranscript(result.recognizedWords, result.finalResult);
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          cancelOnError: true,
          partialResults: true,
        ),
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
      );
      return true;
    } catch (e) {
      _isListening = false;
      onListeningChanged(false);
      onError('Could not start voice recognition. Please try typing your message.');
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
      _listeningCallback?.call(false);
    }
  }

  @override
  Future<void> speak(
    String text, {
    required MilkyTtsStatusCallback onSpeakingChanged,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    _speakingCallback = onSpeakingChanged;
    try {
      await _ensureTtsInitialized();
      _isSpeaking = true;
      onSpeakingChanged(true);
      await _tts.speak(cleaned);
    } catch (e) {
      _isSpeaking = false;
      onSpeakingChanged(false);
      if (kDebugMode) {
        debugPrint('Milky TTS error: $e');
      }
    }
  }

  @override
  Future<void> stopSpeaking() async {
    if (_isSpeaking) {
      await _tts.stop();
      _isSpeaking = false;
      _speakingCallback?.call(false);
    }
  }

  @override
  Future<void> dispose() async {
    await stopListening();
    await stopSpeaking();
  }
}
