import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:productivity_app/features/milky/milky_chat_screen.dart';
import 'package:productivity_app/features/milky/milky_controller.dart';
import 'package:productivity_app/features/milky/milky_models.dart';
import 'package:productivity_app/features/milky/milky_planning_engine.dart';
import 'package:productivity_app/features/milky/milky_preferences.dart';
import 'package:productivity_app/features/milky/milky_reminder_and_insights.dart';
import 'package:productivity_app/features/milky/milky_rule_engine.dart';
import 'package:productivity_app/models/models.dart';
import 'milky_chat_widget_test.dart';
import 'milky_rule_engine_test.dart';

class FakeReminderService implements MilkyReminderService {
  bool denyPermission = false;
  final List<MilkyReminderRequest> scheduled = [];
  final Set<int> _ids = {};

  @override
  Future<MilkyReminderResult> scheduleReminder(
    MilkyReminderRequest request,
    MilkyUserPreferences prefs,
  ) async {
    if (!prefs.remindersEnabled) {
      return const MilkyReminderResult(scheduled: false, message: 'Reminders are currently disabled.');
    }
    if (DeviceMilkyReminderService.isInQuietHours(request.scheduledAt, prefs)) {
      return const MilkyReminderResult(scheduled: false, message: 'Inside quiet hours.');
    }
    if (_ids.contains(request.id)) {
      return const MilkyReminderResult(scheduled: false, message: 'Duplicate reminder.');
    }
    if (denyPermission) {
      return const MilkyReminderResult(scheduled: false, message: 'Notification permission was denied.');
    }
    _ids.add(request.id);
    scheduled.add(request);
    return MilkyReminderResult(scheduled: true, message: 'Reminder scheduled for "${request.title}".');
  }

  @override
  Future<void> cancelReminder(int id) async => _ids.remove(id);

  @override
  Future<void> cancelAll() async => _ids.clear();
}

void main() {
  late FakeMilkyWorkspace workspace;
  late FakeReminderService reminderService;
  late MilkyUserPreferences prefs;
  late MilkyRuleEngine engine;

  setUp(() {
    final now = DateTime(2026, 12, 23, 8, 0);
    workspace = FakeMilkyWorkspace(
      tasks: [
        Task(id: 't1', title: 'Overdue Maths', category: 'Studies', dueDateLabel: 'Yesterday', dueDate: now.subtract(const Duration(days: 1)), priority: 1),
        Task(id: 't2', title: 'Submit Report', category: 'Work', dueDateLabel: 'Today', dueDate: now, priority: 2),
      ],
      habits: [Habit(id: 'h1', title: 'Morning Reading', streakDay: 4)],
      calendarEvents: [
        CalendarEvent(
          id: 'e1',
          title: 'Team Sync',
          startTime: DateTime(2026, 12, 23, 10, 0),
          endTime: DateTime(2026, 12, 23, 11, 0),
        ),
      ],
      careerNodes: [CareerRoadmapNode(id: 'g1', section: 'GOAL', title: 'Finish Maths Certification')],
    );
    reminderService = FakeReminderService();
    prefs = MilkyUserPreferences(morningCompletions: 6, eveningCompletions: 1);
    engine = MilkyRuleEngine(
      workspace: workspace,
      reminderService: reminderService,
      initialPreferences: prefs,
    );
  });

  group('Mode 1 — Tutorial Mode', () {
    test('runs onboarding discovery, module tutorial, and tracks progress', () async {
      final r1 = await engine.processInput('Learn how to use WrindhaOS');
      expect(r1.nextContext?.awaitingSlot, 'role');

      final r2 = await engine.processInput('Student', currentContext: r1.nextContext);
      expect(prefs.hasCompletedOnboarding, isTrue);
      expect(r2.reply.text.toLowerCase(), contains('students'));

      final r3 = await engine.processInput('Teach me Habits');
      expect(r3.reply.navigationTarget, MilkyNavigationTarget.habits);
      expect(prefs.tutorialProgress['habits'], 'completed');

      final prog = await engine.processInput('Tutorial progress');
      expect(prog.reply.text, contains('1/'));
      expect(prog.reply.text, contains('Habit Tracker: completed'));
    });
  });

  group('Mode 2 — Automatic Planning, Conflict Detection, Rescheduling & Recovery', () {
    test('generates proposed daily plan and writes to calendar only after confirmation', () async {
      final clock = DateTime(2026, 12, 23, 8, 0);
      final r1 = await engine.processInput('Organize my day', now: clock);
      expect(r1.reply.proposedPlan, isNotNull);
      expect(workspace.calendarEvents.length, 1); // Not saved yet!

      final r2 = await engine.processInput('Yes', currentContext: r1.nextContext, now: clock);
      expect(r2.reply.text, contains('Saved'));
      expect(workspace.calendarEvents.length, greaterThan(1));
    });

    test('builds weekly and monthly plans from real user data', () async {
      final week = await engine.processInput('Plan my week');
      expect(week.reply.intentId, MilkyIntentId.autoPlanWeek);
      expect(week.reply.text, contains('Overdue Maths'));

      final month = await engine.processInput('Plan my month');
      expect(month.reply.intentId, MilkyIntentId.autoPlanMonth);
      expect(month.reply.text, contains('Finish Maths Certification'));
    });

    test('detects schedule conflicts and ranks task priority deterministically', () async {
      final conflicts = SchedulingConflictResolver.detectConflicts([
        CalendarEvent(id: 'a', title: 'Class A', startTime: DateTime(2026, 12, 23, 9, 0), endTime: DateTime(2026, 12, 23, 10, 30)),
        CalendarEvent(id: 'b', title: 'Class B', startTime: DateTime(2026, 12, 23, 10, 0), endTime: DateTime(2026, 12, 23, 11, 0)),
      ]);
      expect(conflicts.length, 1);

      final prio = await engine.processInput('Prioritize my tasks', now: DateTime(2026, 12, 23, 8, 0));
      expect(prio.reply.text, contains('Overdue Maths'));
      expect(prio.reply.text, contains('overdue'));
    });

    test('supports dynamic rescheduling, goal-to-action, and missed task recovery', () async {
      final clock = DateTime(2026, 12, 23, 14, 0);
      final resched = await engine.processInput('I have only 2 hours today', now: clock);
      expect(resched.reply.intentId, MilkyIntentId.dynamicReschedule);
      expect(resched.reply.proposedPlan, isNotNull);

      final missed = await engine.processInput('Check my missed tasks', now: clock);
      expect(missed.reply.text, contains('Overdue Maths'));

      final g1 = await engine.processInput('Break down my goal');
      final g2 = await engine.processInput('Learn Dart', currentContext: g1.nextContext);
      final g3 = await engine.processInput('Next Week', currentContext: g2.nextContext);
      await engine.processInput('Yes', currentContext: g3.nextContext);
      expect(workspace.tasks.any((t) => t.title.contains('Learn Dart')), isTrue);
    });
  });

  group('Reminders, Quiet Hours, Recommendations & Mode UI', () {
    test('schedules reminders outside quiet hours and enforces permission/quiet hours', () async {
      final daytime = DateTime(2026, 12, 23, 14, 0);
      final ok = await engine.processInput('Set a reminder for Maths', now: daytime);
      expect(ok.reply.text, contains('Reminder scheduled'));
      expect(reminderService.scheduled.length, 1);

      final quiet = DateTime(2026, 12, 23, 22, 30);
      final blocked = await engine.processInput('Set a reminder for Sleep', now: quiet);
      expect(blocked.reply.isError, isTrue);
      expect(blocked.reply.text, contains('quiet hours'));

      await engine.processInput('Disable reminders');
      expect(prefs.remindersEnabled, isFalse);
    });

    test('provides explainable recommendations and reset', () async {
      final rec = await engine.processInput('How can I improve my schedule?');
      expect(rec.reply.text, contains('morning'));

      await engine.processInput('Reset my preferences');
      expect(engine.preferences.morningCompletions, 0);
    });

    testWidgets('MilkyChatScreen renders mode selector and Approve button for proposed plan', (tester) async {
      final voice = FakeMilkyVoiceService();
      final controller = MilkyController(engine: engine, voiceService: voice);

      await tester.pumpWidget(MaterialApp(home: MilkyChatScreen(controller: controller)));
      expect(find.text('Tutorial'), findsOneWidget);
      expect(find.text('Auto Plan'), findsOneWidget);

      await tester.tap(find.text('Auto Plan'));
      await tester.pumpAndSettle();
      expect(find.text('Approve'), findsOneWidget);

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(workspace.calendarEvents.length, greaterThan(1));
    });
  });
}
