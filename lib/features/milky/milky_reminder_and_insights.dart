import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../../models/analytics_models.dart';
import 'milky_planning_engine.dart';
import 'milky_preferences.dart';
import 'milky_workspace.dart';

class MilkyReminderRequest {
  final int id;
  final String type; // task, habit, timetable, focus, goal, daily_plan, weekly_review
  final String title;
  final String body;
  final DateTime scheduledAt;

  const MilkyReminderRequest({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.scheduledAt,
  });
}

class MilkyReminderResult {
  final bool scheduled;
  final String message;

  const MilkyReminderResult({required this.scheduled, required this.message});
}

/// Abstract reminder service so tests can mock OS notifications & permissions cleanly.
abstract class MilkyReminderService {
  Future<MilkyReminderResult> scheduleReminder(
    MilkyReminderRequest request,
    MilkyUserPreferences prefs,
  );
  Future<void> cancelReminder(int id);
  Future<void> cancelAll();
}

/// Production reminder service backed by `flutter_local_notifications` + Android notification permission.
class DeviceMilkyReminderService implements MilkyReminderService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  final Set<int> _scheduledIds = {};

  Future<void> _ensureInit() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  static bool isInQuietHours(DateTime dt, MilkyUserPreferences prefs) {
    final h = dt.hour;
    if (prefs.quietHoursStart > prefs.quietHoursEnd) {
      return h >= prefs.quietHoursStart || h < prefs.quietHoursEnd;
    }
    return h >= prefs.quietHoursStart && h < prefs.quietHoursEnd;
  }

  @override
  Future<MilkyReminderResult> scheduleReminder(
    MilkyReminderRequest request,
    MilkyUserPreferences prefs,
  ) async {
    if (!prefs.remindersEnabled) {
      return const MilkyReminderResult(
        scheduled: false,
        message: 'Reminders are currently disabled in your Milky preferences.',
      );
    }
    if (!prefs.enabledReminderTypes.contains(request.type)) {
      return MilkyReminderResult(
        scheduled: false,
        message: '"${request.type}" reminders are currently turned off in your preferences.',
      );
    }
    if (isInQuietHours(request.scheduledAt, prefs)) {
      return MilkyReminderResult(
        scheduled: false,
        message: 'That time falls inside your quiet hours (${prefs.quietHoursStart}:00–${prefs.quietHoursEnd}:00). Choose a time outside quiet hours.',
      );
    }
    if (_scheduledIds.contains(request.id)) {
      return const MilkyReminderResult(
        scheduled: false,
        message: 'A reminder for this item is already scheduled.',
      );
    }

    var perm = await Permission.notification.status;
    if (!perm.isGranted) {
      perm = await Permission.notification.request();
    }
    if (!perm.isGranted) {
      return const MilkyReminderResult(
        scheduled: false,
        message: 'Notification permission was denied. Enable notifications in Android Settings so Milky can schedule reminders.',
      );
    }

    try {
      await _ensureInit();
      final scheduledTz = tz.TZDateTime.from(request.scheduledAt, tz.local);
      await _plugin.zonedSchedule(
        request.id,
        request.title,
        request.body,
        scheduledTz,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'milky_reminders',
            'Milky Productivity Reminders',
            channelDescription: 'Reminders for tasks, habits, timetable, and focus sessions',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
      _scheduledIds.add(request.id);
      return MilkyReminderResult(
        scheduled: true,
        message: 'Reminder scheduled for "${request.title}".',
      );
    } catch (_) {
      return const MilkyReminderResult(
        scheduled: false,
        message: 'Could not schedule the OS notification. Please check device notification settings.',
      );
    }
  }

  @override
  Future<void> cancelReminder(int id) async {
    try {
      await _ensureInit();
      await _plugin.cancel(id);
      _scheduledIds.remove(id);
    } catch (_) {}
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _ensureInit();
      await _plugin.cancelAll();
      _scheduledIds.clear();
    } catch (_) {}
  }
}

/// Generates non-judgmental, data-grounded productivity progress reports.
class ProgressTrackingEngine {
  static String buildWeeklyReport(MilkyWorkspace workspace, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final period = DateRangePeriod.fromType(AnalyticsDateRangeType.thisWeek);
    final overview = workspace.calculateOverview(period);
    final habits = workspace.calculateHabits(period);
    final studies = workspace.calculateStudies(period);
    final goals = workspace.calculateGoals(period);
    final missed = MissedTaskRecoveryEngine.findMissedTasks(workspace.tasks, now: clock);

    final well = <String>[];
    if (overview.totalStudyTasksCompleted > 0) {
      well.add('${overview.totalStudyTasksCompleted} task(s)/study item(s) completed');
    }
    if (habits.bestStreak > 0) {
      well.add('best habit streak of ${habits.bestStreak} day(s)');
    }
    if (workspace.focusScore > 0) {
      well.add('Focus Score at ${workspace.focusScore}');
    }

    final attention = <String>[];
    if (missed.isNotEmpty) {
      attention.add('${missed.length} overdue/missed task(s) ready to reschedule');
    }
    if (goals.needsAttentionGoals > 0) {
      attention.add('${goals.needsAttentionGoals} goal(s) need attention');
    }
    if (studies.totalStudyItems > studies.completedStudyItems) {
      attention.add('${studies.totalStudyItems - studies.completedStudyItems} pending study item(s)');
    }

    final buf = StringBuffer('Weekly Productivity Report (${period.label}):\n')
      ..writeln('• Productivity Score: ${overview.overallProgressScore}/100 (Habit consistency: ${(habits.overallConsistency * 100).round()}%)')
      ..writeln('• What went well: ${well.isEmpty ? "You are getting started — every completed item counts." : well.join(", ")}.')
      ..write('• Needs attention: ${attention.isEmpty ? "Nothing overdue — great pacing!" : attention.join("; ")}.');
    return buf.toString();
  }
}

/// Explainable rule-based recommendations based on transparent local behavior history.
class ProductivityRecommendationEngine {
  static String buildRecommendations(
    MilkyWorkspace workspace,
    MilkyUserPreferences prefs, {
    DateTime? now,
  }) {
    final recs = <String>[];
    if (prefs.morningCompletions > prefs.eveningCompletions + 2) {
      recs.add('You tend to complete more tasks in the morning (${prefs.morningCompletions} vs ${prefs.eveningCompletions} in the evening). Scheduling high-priority tasks before noon should fit your rhythm well.');
    } else if (prefs.eveningCompletions > prefs.morningCompletions + 2) {
      recs.add('You complete more tasks in the evening. Consider keeping mornings lighter and reserving deep work for your peak window.');
    }

    final missed = MissedTaskRecoveryEngine.findMissedTasks(workspace.tasks, now: now);
    if (missed.isNotEmpty) {
      recs.add('You have ${missed.length} unfinished task(s) from earlier dates. Running Missed Task Recovery can clear backlog stress.');
    }

    if (prefs.preferredFocusMinutes >= 45 && workspace.focusScore < 30) {
      recs.add('Trying shorter ${prefs.preferredFocusMinutes > 25 ? 25 : 15}-minute Focus Centre blocks can make starting easier.');
    }

    if (recs.isEmpty) {
      recs.add('Keep using Daily Automatic Planning and Focus Centre consistently — as you complete more items, I will tailor schedule suggestions transparently.');
    }
    return 'Personalized Productivity Recommendations:\n${recs.map((r) => "• $r").join("\n")}';
  }
}
