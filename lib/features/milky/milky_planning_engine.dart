import 'package:intl/intl.dart';
import '../../models/models.dart';
import 'milky_preferences.dart';

class MilkyScoredTask {
  final Task task;
  final int score;
  final String reason;

  const MilkyScoredTask({
    required this.task,
    required this.score,
    required this.reason,
  });
}

class MilkyTimeSlot {
  final DateTime start;
  final DateTime end;

  const MilkyTimeSlot({required this.start, required this.end});

  int get durationMinutes => end.difference(start).inMinutes;
}

class MilkyPlannedBlock {
  final String title;
  final DateTime start;
  final DateTime end;
  final String blockType; // 'fixed' | 'task' | 'focus' | 'habit' | 'break'
  final String? sourceTaskId;

  const MilkyPlannedBlock({
    required this.title,
    required this.start,
    required this.end,
    required this.blockType,
    this.sourceTaskId,
  });
}

class MilkyProposedPlan {
  final DateTime date;
  final List<MilkyPlannedBlock> blocks;
  final List<Task> unscheduledTasks;
  final List<String> conflicts;
  final List<String> habitReminders;

  const MilkyProposedPlan({
    required this.date,
    required this.blocks,
    required this.unscheduledTasks,
    required this.conflicts,
    required this.habitReminders,
  });

  List<MilkyPlannedBlock> get writableBlocks =>
      blocks.where((b) => b.blockType == 'task' || b.blockType == 'focus').toList();
}

/// Deterministic task prioritization engine with transparent explanations.
class TaskPrioritizationEngine {
  static List<MilkyScoredTask> prioritize(
    List<Task> tasks,
    List<CareerRoadmapNode> goals, {
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final tomorrow = today.add(const Duration(days: 1));
    final nextWeek = today.add(const Duration(days: 7));
    final goalKeywords = goals
        .where((g) => !g.isCompleted)
        .expand((g) => g.title.toLowerCase().split(RegExp(r'\s+')))
        .where((w) => w.length > 3)
        .toSet();

    final scored = <MilkyScoredTask>[];
    for (final t in tasks.where((t) => !t.isCompleted)) {
      int score = 0;
      final reasons = <String>[];
      final dueDay = DateTime(t.dueDate.year, t.dueDate.month, t.dueDate.day);

      if (dueDay.isBefore(today)) {
        score += 40;
        reasons.add('overdue');
      } else if (dueDay == today || t.dueDateLabel.toLowerCase() == 'today') {
        score += 30;
        reasons.add('due today');
      } else if (dueDay == tomorrow || t.dueDateLabel.toLowerCase() == 'tomorrow') {
        score += 20;
        reasons.add('due tomorrow');
      } else if (dueDay.isBefore(nextWeek)) {
        score += 10;
        reasons.add('due this week');
      }

      if (t.priority == 1) {
        score += 25;
        reasons.add('high priority (P1)');
      } else if (t.priority == 2) {
        score += 15;
        reasons.add('medium priority (P2)');
      } else {
        score += 5;
      }

      final titleWords = t.title.toLowerCase().split(RegExp(r'\s+'));
      if (titleWords.any(goalKeywords.contains)) {
        score += 10;
        reasons.add('supports active goal');
      }

      scored.add(MilkyScoredTask(
        task: t,
        score: score,
        reason: reasons.isEmpty ? 'scheduled backlog' : reasons.join(', '),
      ));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored;
  }
}

/// Detects calendar conflicts and extracts available time windows.
class SchedulingConflictResolver {
  static List<String> detectConflicts(List<CalendarEvent> dayEvents) {
    final sorted = [...dayEvents]..sort((a, b) => a.startTime.compareTo(b.startTime));
    final conflicts = <String>[];
    for (int i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (a.endTime.isAfter(b.startTime)) {
        conflicts.add('"${a.title}" overlaps with "${b.title}"');
      }
    }
    return conflicts;
  }

  static List<MilkyTimeSlot> findFreeSlots({
    required DateTime date,
    required List<CalendarEvent> dayEvents,
    required int startHour,
    required int endHour,
    DateTime? minStart,
  }) {
    final dayStart = DateTime(date.year, date.month, date.day, startHour);
    final windowStart = (minStart != null && minStart.isAfter(dayStart)) ? minStart : dayStart;
    final windowEnd = DateTime(date.year, date.month, date.day, endHour);
    if (!windowStart.isBefore(windowEnd)) return const [];

    final sorted = [...dayEvents]..sort((a, b) => a.startTime.compareTo(b.startTime));
    final free = <MilkyTimeSlot>[];
    var cursor = windowStart;

    for (final ev in sorted) {
      if (ev.endTime.isBefore(cursor) || ev.endTime == cursor) continue;
      if (ev.startTime.isAfter(windowEnd)) break;
      if (ev.startTime.isAfter(cursor)) {
        free.add(MilkyTimeSlot(start: cursor, end: ev.startTime));
      }
      if (ev.endTime.isAfter(cursor)) {
        cursor = ev.endTime;
      }
    }
    if (cursor.isBefore(windowEnd)) {
      free.add(MilkyTimeSlot(start: cursor, end: windowEnd));
    }
    return free.where((s) => s.durationMinutes >= 20).toList();
  }
}

/// Generates daily, weekly, and monthly schedules + dynamic rescheduling.
class AutomaticPlanningEngine {
  static MilkyProposedPlan buildDailyPlan({
    required DateTime date,
    required List<Task> tasks,
    required List<Habit> habits,
    required List<CalendarEvent> events,
    required List<CareerRoadmapNode> goals,
    required MilkyUserPreferences prefs,
    DateTime? startFrom,
    int? maxAvailableMinutes,
  }) {
    final dayEvents = events
        .where((e) => e.startTime.year == date.year && e.startTime.month == date.month && e.startTime.day == date.day)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final conflicts = SchedulingConflictResolver.detectConflicts(dayEvents);
    final freeSlots = SchedulingConflictResolver.findFreeSlots(
      date: date,
      dayEvents: dayEvents,
      startHour: prefs.workStartHour,
      endHour: prefs.sleepHour,
      minStart: startFrom,
    );

    final blocks = <MilkyPlannedBlock>[
      for (final ev in dayEvents)
        MilkyPlannedBlock(title: ev.title, start: ev.startTime, end: ev.endTime, blockType: 'fixed'),
    ];

    final prioritized = TaskPrioritizationEngine.prioritize(tasks, goals, now: date);
    final unscheduled = <Task>[];
    final focusLen = prefs.preferredFocusMinutes.clamp(15, 60);
    final breakLen = prefs.breakMinutes.clamp(5, 20);
    int remainingBudget = maxAvailableMinutes ?? 24 * 60;
    int slotIdx = 0;
    DateTime? cursor = freeSlots.isNotEmpty ? freeSlots.first.start : null;

    for (final scored in prioritized) {
      if (remainingBudget < focusLen) {
        unscheduled.add(scored.task);
        continue;
      }

      while (slotIdx < freeSlots.length &&
          (cursor == null || freeSlots[slotIdx].end.difference(cursor).inMinutes < focusLen)) {
        slotIdx++;
        cursor = slotIdx < freeSlots.length ? freeSlots[slotIdx].start : null;
      }

      if (slotIdx >= freeSlots.length || cursor == null) {
        unscheduled.add(scored.task);
        continue;
      }

      final blockEnd = cursor.add(Duration(minutes: focusLen));
      blocks.add(MilkyPlannedBlock(
        title: scored.task.title,
        start: cursor,
        end: blockEnd,
        blockType: 'task',
        sourceTaskId: scored.task.id,
      ));
      remainingBudget -= focusLen;

      final breakEnd = blockEnd.add(Duration(minutes: breakLen));
      if (!breakEnd.isAfter(freeSlots[slotIdx].end)) {
        blocks.add(MilkyPlannedBlock(
          title: 'Short Break',
          start: blockEnd,
          end: breakEnd,
          blockType: 'break',
        ));
        cursor = breakEnd;
      } else {
        cursor = blockEnd;
      }
    }

    blocks.sort((a, b) => a.start.compareTo(b.start));
    final habitReminders = habits
        .where((h) => h.status == 'active' && !h.isCompleted)
        .map((h) => h.title)
        .toList();

    return MilkyProposedPlan(
      date: date,
      blocks: blocks,
      unscheduledTasks: unscheduled,
      conflicts: conflicts,
      habitReminders: habitReminders,
    );
  }

  static String formatDailyPlan(MilkyProposedPlan plan) {
    final fmt = DateFormat('h:mm a');
    final buf = StringBuffer('Proposed Daily Plan (${DateFormat('EEE, MMM d').format(plan.date)}):\n');
    if (plan.conflicts.isNotEmpty) {
      buf.writeln('• Schedule conflicts detected: ${plan.conflicts.join("; ")}');
    }
    if (plan.blocks.isEmpty) {
      buf.writeln('• No tasks or events to schedule yet.');
    } else {
      for (final b in plan.blocks.take(10)) {
        final tag = b.blockType == 'fixed' ? '[Fixed]' : (b.blockType == 'break' ? '[Break]' : '[Focus]');
        buf.writeln('• ${fmt.format(b.start)}–${fmt.format(b.end)} $tag ${b.title}');
      }
    }
    if (plan.habitReminders.isNotEmpty) {
      buf.writeln('• Habit reminders: ${plan.habitReminders.take(3).join(", ")}');
    }
    if (plan.unscheduledTasks.isNotEmpty) {
      buf.writeln('• Unscheduled backlog (${plan.unscheduledTasks.length}): ${plan.unscheduledTasks.take(3).map((t) => t.title).join(", ")}');
    }
    buf.write('Reply "Yes" to save these focus blocks to your timetable, or "No" to keep your calendar unchanged.');
    return buf.toString();
  }

  static String buildWeeklyPlan({
    required DateTime now,
    required List<Task> tasks,
    required List<Habit> habits,
    required List<CalendarEvent> events,
    required List<CareerRoadmapNode> goals,
    required MilkyUserPreferences prefs,
  }) {
    final prioritized = TaskPrioritizationEngine.prioritize(tasks, goals, now: now);
    final activeGoals = goals.where((g) => !g.isCompleted).toList();
    final activeHabits = habits.where((h) => h.status == 'active').toList();

    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final buf = StringBuffer('Weekly Automatic Plan (based on your real tasks, goals & working days):\n');

    int taskCursor = 0;
    for (int d = 0; d < 7; d++) {
      final day = monday.add(Duration(days: d));
      final weekday = day.weekday;
      final isWorkDay = prefs.workingDays.contains(weekday);
      final dayEvents = events.where((e) => e.startTime.year == day.year && e.startTime.month == day.month && e.startTime.day == day.day).toList();

      if (!isWorkDay && weekday == DateTime.sunday) {
        buf.writeln('• ${dayNames[d]}: Rest, recovery & weekly review (${activeHabits.length} habit(s))');
        continue;
      }

      final assigned = <String>[];
      if (dayEvents.isNotEmpty) assigned.add('${dayEvents.length} fixed event(s)');
      if (taskCursor < prioritized.length) {
        assigned.add(prioritized[taskCursor].task.title);
        taskCursor++;
      }
      if (isWorkDay && activeGoals.isNotEmpty && d % 2 == 0) {
        assigned.add('Goal focus: ${activeGoals[d % activeGoals.length].title}');
      }
      if (assigned.isEmpty) assigned.add('Open focus / habit review');
      buf.writeln('• ${dayNames[d]} (${DateFormat('MMM d').format(day)}): ${assigned.join(" • ")}');
    }
    return buf.toString().trim();
  }

  static String buildMonthlyPlan({
    required DateTime now,
    required List<Task> tasks,
    required List<CareerRoadmapNode> goals,
  }) {
    final activeGoals = goals.where((g) => g.section == 'GOAL' && !g.isCompleted).toList();
    final milestones = goals.where((g) => g.section != 'GOAL' && !g.isCompleted).toList();
    final pendingTasks = tasks.where((t) => !t.isCompleted).toList();

    final buf = StringBuffer('Monthly Plan (${DateFormat('MMMM yyyy').format(now)}):\n');
    if (activeGoals.isEmpty && milestones.isEmpty && pendingTasks.isEmpty) {
      return '${buf.toString()}No active goals or pending deadlines found. Add a goal first so I can break your month into weekly milestones.';
    }
    buf.writeln('• Week 1: Priority backlog (${pendingTasks.take(2).map((t) => t.title).join(", ").isEmpty ? "Clear urgent items" : pendingTasks.take(2).map((t) => t.title).join(", ")})');
    buf.writeln('• Week 2: Goal execution (${activeGoals.isNotEmpty ? activeGoals.first.title : "Core skill building"})');
    buf.writeln('• Week 3: Milestone delivery (${milestones.isNotEmpty ? milestones.first.title : "Mid-month review & deep work"})');
    buf.write('• Week 4: Monthly review, buffer & next-month planning');
    return buf.toString();
  }
}

/// Detects overdue/missed tasks and builds non-judgmental recovery choices.
class MissedTaskRecoveryEngine {
  static List<Task> findMissedTasks(List<Task> tasks, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    return tasks.where((t) {
      if (t.isCompleted) return false;
      final d = DateTime(t.dueDate.year, t.dueDate.month, t.dueDate.day);
      return d.isBefore(today);
    }).toList();
  }

  static String formatRecoveryPrompt(List<Task> missed) {
    if (missed.isEmpty) {
      return 'You have no missed or overdue tasks right now. Everything is on track!';
    }
    final first = missed.first;
    if (missed.length == 1) {
      return 'I noticed "${first.title}" wasn\'t marked complete yet. Would you like to reschedule it for today, move it to tomorrow, keep it pending, or mark it completed?';
    }
    final names = missed.take(3).map((t) => '"${t.title}"').join(', ');
    return 'I noticed ${missed.length} missed task(s) ($names). Would you like to move them to tomorrow, reschedule today, keep them pending, or mark one completed?';
  }
}
