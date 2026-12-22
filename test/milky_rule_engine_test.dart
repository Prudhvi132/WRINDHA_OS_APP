import 'package:flutter_test/flutter_test.dart';
import 'package:productivity_app/features/milky/milky_intent_registry.dart';
import 'package:productivity_app/features/milky/milky_models.dart';
import 'package:productivity_app/features/milky/milky_rule_engine.dart';
import 'package:productivity_app/models/models.dart';

class FakeMilkyWorkspace implements MilkyWorkspace {
  @override
  bool isLoggedIn;
  @override
  String userName;
  @override
  int focusScore;
  @override
  int activeStreak;
  @override
  List<Task> tasks;
  @override
  List<Habit> habits;
  @override
  List<CalendarEvent> calendarEvents;
  @override
  List<StudySubject> subjects;
  @override
  List<CareerRoadmapNode> careerNodes;

  FakeMilkyWorkspace({
    this.isLoggedIn = true,
    this.userName = 'Aarav',
    this.focusScore = 82,
    this.activeStreak = 5,
    List<Task>? tasks,
    List<Habit>? habits,
    List<CalendarEvent>? calendarEvents,
    List<StudySubject>? subjects,
    List<CareerRoadmapNode>? careerNodes,
  })  : tasks = tasks ?? [],
        habits = habits ?? [],
        calendarEvents = calendarEvents ?? [],
        subjects = subjects ?? [],
        careerNodes = careerNodes ?? [];

  @override
  void addTask(String title, String category, String dueDateLabel, {int priority = 1}) {
    tasks.add(
      Task(
        id: 't_${tasks.length + 1}',
        title: title,
        category: category,
        dueDateLabel: dueDateLabel,
        dueDate: DateTime.now(),
        priority: priority,
      ),
    );
  }

  @override
  void toggleTaskCompletion(String taskId) {
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx != -1) {
      tasks[idx].isCompleted = !tasks[idx].isCompleted;
    }
  }

  @override
  Future<void> deleteTask(String taskId) async {
    tasks.removeWhere((t) => t.id == taskId);
  }

  @override
  void toggleHabit(String id) {
    final idx = habits.indexWhere((h) => h.id == id);
    if (idx != -1) {
      habits[idx].isCompleted = !habits[idx].isCompleted;
    }
  }
}

void main() {
  late FakeMilkyWorkspace workspace;
  late MilkyRuleEngine engine;

  setUp(() {
    workspace = FakeMilkyWorkspace(
      tasks: [
        Task(
          id: 't1',
          title: 'Revise Physics',
          category: 'Studies',
          dueDateLabel: 'Today',
          dueDate: DateTime.now(),
          priority: 1,
        ),
      ],
      habits: [
        Habit(id: 'h1', title: 'Morning Reading', streakDay: 4),
      ],
      calendarEvents: [
        CalendarEvent(
          id: 'e1',
          title: 'Deep Work Block',
          startTime: DateTime.now().add(const Duration(hours: 1)),
          endTime: DateTime.now().add(const Duration(hours: 2)),
        ),
      ],
      subjects: [
        StudySubject(id: 's1', name: 'Mathematics', progress: 0.6),
      ],
      careerNodes: [
        CareerRoadmapNode(id: 'g1', section: 'GOAL', title: 'Complete Flutter App'),
      ],
    );
    engine = MilkyRuleEngine(workspace: workspace);
  });

  group('Category B — General Conversation', () {
    test('handles greeting with user first name', () async {
      final res = await engine.processInput('Hello Milky');
      expect(res.reply.intentId, MilkyIntentId.greeting);
      expect(res.reply.text, contains('Aarav'));
    });

    test('answers identity and age honestly without claiming human', () async {
      final dev = await engine.processInput('Who developed you?');
      expect(dev.reply.intentId, MilkyIntentId.smallTalk);
      expect(dev.reply.text, contains('WrindhaOS'));

      final age = await engine.processInput('What is your age?');
      expect(age.reply.text.toLowerCase(), contains("don't have a human age"));
    });

    test('handles general productivity knowledge', () async {
      final res = await engine.processInput('Explain Pomodoro');
      expect(res.reply.intentId, MilkyIntentId.generalKnowledge);
      expect(res.reply.text, contains('25-minute'));
    });
  });

  group('Category C — Unsupported & Unknown', () {
    test('refuses live news/weather/youtube honestly', () async {
      final news = await engine.processInput("Show me today's news");
      expect(news.reply.intentId, MilkyIntentId.unsupportedRequest);
      expect(news.reply.category, MilkyCategory.unsupported);

      final weather = await engine.processInput('Give me live weather');
      expect(weather.reply.intentId, MilkyIntentId.unsupportedRequest);

      final yt = await engine.processInput('Play a YouTube video');
      expect(yt.reply.intentId, MilkyIntentId.unsupportedRequest);
    });

    test('returns unknownIntent gracefully for unrecognized input', () async {
      final res = await engine.processInput('purple elephant quantum banana');
      expect(res.reply.intentId, MilkyIntentId.unknownIntent);
    });
  });

  group('Security — Auth & Input Sanitization', () {
    test('blocks productivity commands when user is logged out', () async {
      workspace.isLoggedIn = false;
      final res = await engine.processInput("Show today's tasks");
      expect(res.reply.text.toLowerCase(), contains('sign in'));
      expect(res.reply.text, isNot(contains('Revise Physics')));
    });

    test('strips control characters and enforces max input length', () {
      final raw = 'Hello\x00World${'a' * 600}';
      final sanitized = MilkyIntentRegistry.sanitizeInput(raw);
      expect(sanitized.contains('\x00'), isFalse);
      expect(sanitized.length, lessThanOrEqualTo(MilkyIntentRegistry.maxInputLength));
    });
  });

  group('Category A — Multi-turn & Productivity Actions', () {
    test('multi-turn CREATE_TASK collects slots and confirms before saving', () async {
      final t0 = DateTime(2026, 1, 1, 10, 0);
      final r1 = await engine.processInput('Create a task', now: t0);
      expect(r1.nextContext?.awaitingSlot, 'title');
      expect(workspace.tasks.length, 1);

      final r2 = await engine.processInput('Study mathematics', currentContext: r1.nextContext, now: t0);
      expect(r2.nextContext?.awaitingSlot, 'dueDate');
      expect(workspace.tasks.length, 1);

      final r3 = await engine.processInput('Tomorrow', currentContext: r2.nextContext, now: t0);
      expect(r3.nextContext?.awaitingConfirmation, isTrue);
      expect(workspace.tasks.length, 1);

      final r4 = await engine.processInput('Yes', currentContext: r3.nextContext, now: t0);
      expect(r4.nextContext, isNull);
      expect(workspace.tasks.length, 2);
      expect(workspace.tasks.last.title, 'Study mathematics');
      expect(workspace.tasks.last.dueDateLabel, 'Tomorrow');
    });

    test('cancelling CREATE_TASK makes no changes', () async {
      final r1 = await engine.processInput('Create a task called Read Notes tomorrow');
      expect(r1.nextContext?.awaitingConfirmation, isTrue);

      final r2 = await engine.processInput('No', currentContext: r1.nextContext);
      expect(r2.nextContext, isNull);
      expect(workspace.tasks.length, 1);
    });

    test('DELETE_TASK requires explicit confirmation before deleting', () async {
      final r1 = await engine.processInput('Delete task Revise Physics');
      expect(r1.nextContext?.awaitingConfirmation, isTrue);
      expect(workspace.tasks.length, 1);

      final r2 = await engine.processInput('Yes', currentContext: r1.nextContext);
      expect(r2.nextContext, isNull);
      expect(workspace.tasks, isEmpty);
    });

    test('UPDATE_TASK marks matching task completed', () async {
      final res = await engine.processInput('Mark task Revise Physics as done');
      expect(res.reply.intentId, MilkyIntentId.updateTask);
      expect(workspace.tasks.first.isCompleted, isTrue);
    });

    test('SHOW_HABITS and UPDATE_HABIT interact with real habits', () async {
      final show = await engine.processInput('Show my habits');
      expect(show.reply.text, contains('Morning Reading'));

      final upd = await engine.processInput('Complete my Morning Reading habit');
      expect(upd.reply.intentId, MilkyIntentId.updateHabit);
      expect(workspace.habits.first.isCompleted, isTrue);
    });

    test('SHOW_TIMETABLE, SHOW_GOALS, SHOW_PROGRESS, DAILY_PLANNING use real data', () async {
      final tt = await engine.processInput('Show my timetable');
      expect(tt.reply.text, contains('Deep Work Block'));

      final goals = await engine.processInput('Show my goals');
      expect(goals.reply.text, contains('Complete Flutter App'));

      final prog = await engine.processInput('Show my progress');
      expect(prog.reply.text, contains('82'));
      expect(prog.reply.text, contains('60%'));

      final plan = await engine.processInput('Help me plan my day');
      expect(plan.reply.text, contains('Revise Physics'));
    });

    test('FOCUS_ASSISTANCE and OPEN_SCREEN return navigation targets', () async {
      final focus = await engine.processInput('Open Focus Centre');
      expect(focus.reply.navigationTarget, MilkyNavigationTarget.focusCentre);

      final habits = await engine.processInput('Go to my habits');
      expect(habits.reply.navigationTarget, MilkyNavigationTarget.habits);
    });

    test('expires stale multi-turn context after 5 minutes', () async {
      final t0 = DateTime(2026, 1, 1, 10, 0);
      final r1 = await engine.processInput('Create a task', now: t0);
      final later = t0.add(const Duration(minutes: 6));
      final r2 = await engine.processInput('Hello', currentContext: r1.nextContext, now: later);
      expect(r2.reply.intentId, MilkyIntentId.greeting);
    });
  });
}
