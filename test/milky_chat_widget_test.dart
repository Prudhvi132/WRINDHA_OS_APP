import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:productivity_app/features/milky/milky_chat_screen.dart';
import 'package:productivity_app/features/milky/milky_controller.dart';
import 'package:productivity_app/features/milky/milky_models.dart';
import 'package:productivity_app/features/milky/milky_rule_engine.dart';
import 'package:productivity_app/features/milky/milky_voice_service.dart';
import 'milky_rule_engine_test.dart';

class FakeMilkyVoiceService implements MilkyVoiceService {
  @override
  bool isListening = false;
  @override
  bool isSpeaking = false;

  bool shouldDenyPermission = false;
  final List<String> spokenTexts = [];
  MilkyTranscriptCallback? _transcriptCb;
  MilkyVoiceStatusCallback? _listeningCb;
  MilkyTtsStatusCallback? _speakingCb;

  @override
  Future<bool> startListening({
    required MilkyTranscriptCallback onTranscript,
    required MilkyVoiceStatusCallback onListeningChanged,
    required MilkyVoiceErrorCallback onError,
  }) async {
    _transcriptCb = onTranscript;
    _listeningCb = onListeningChanged;
    if (shouldDenyPermission) {
      onError('Microphone permission was denied.');
      return false;
    }
    isListening = true;
    onListeningChanged(true);
    return true;
  }

  void simulateSpeech(String text, {bool isFinal = true}) {
    _transcriptCb?.call(text, isFinal);
  }

  @override
  Future<void> stopListening() async {
    isListening = false;
    _listeningCb?.call(false);
  }

  @override
  Future<void> speak(
    String text, {
    required MilkyTtsStatusCallback onSpeakingChanged,
  }) async {
    _speakingCb = onSpeakingChanged;
    spokenTexts.add(text);
    isSpeaking = true;
    onSpeakingChanged(true);
  }

  @override
  Future<void> stopSpeaking() async {
    isSpeaking = false;
    _speakingCb?.call(false);
  }

  @override
  Future<void> dispose() async {
    await stopListening();
    await stopSpeaking();
  }
}

void main() {
  testWidgets('MilkyChatScreen sends text, speaks reply, and triggers navigation', (tester) async {
    final workspace = FakeMilkyWorkspace();
    final voice = FakeMilkyVoiceService();
    final controller = MilkyController(
      engine: MilkyRuleEngine(workspace: workspace),
      voiceService: voice,
    );
    MilkyNavigationTarget? navigatedTo;

    await tester.pumpWidget(
      MaterialApp(
        home: MilkyChatScreen(
          controller: controller,
          onNavigate: (target) => navigatedTo = target,
        ),
      ),
    );

    expect(find.text('Milky'), findsOneWidget);
    expect(find.text("Show today's tasks"), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Open Focus Centre');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(navigatedTo, MilkyNavigationTarget.focusCentre);
    expect(voice.spokenTexts.length, 1);
    expect(find.textContaining('Focus Centre'), findsWidgets);
  });

  testWidgets('MilkyChatScreen handles voice input, permission denied, and duplicate transcripts', (tester) async {
    final workspace = FakeMilkyWorkspace();
    final voice = FakeMilkyVoiceService();
    final controller = MilkyController(
      engine: MilkyRuleEngine(workspace: workspace),
      voiceService: voice,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MilkyChatScreen(controller: controller),
      ),
    );

    // Tap mic -> listening banner appears
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();
    expect(find.text('Listening... speak your command'), findsOneWidget);

    // Final voice transcript routes through unified engine
    voice.simulateSpeech('Hello Milky', isFinal: true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Aarav'), findsOneWidget);

    // Duplicate final callback within 2s is ignored
    final countBefore = controller.messages.length;
    await controller.sendMessage('Hello Milky', fromVoice: true);
    expect(controller.messages.length, countBefore);

    // Permission denied displays non-blocking banner
    voice.shouldDenyPermission = true;
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();
    expect(find.text('Microphone permission was denied.'), findsOneWidget);
  });
}
