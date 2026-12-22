import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import 'milky_intent_registry.dart';
import 'milky_models.dart';

/// Abstraction over WrindhaOS state so MilkyRuleEngine uses real AppProvider
/// data in production and remains cleanly testable in unit tests.
abstract class MilkyWorkspace {
  bool get isLoggedIn;
  String get userName;
  int get focusScore;
  int get activeStreak;
  List<Task> get tasks;
  List<Habit> get habits;
  List<CalendarEvent> get calendarEvents;
  List<StudySubject> get subjects;
  List<CareerRoadmapNode> get careerNodes;

  void addTask(String title, String category, String dueDateLabel, {int priority = 1});
  void toggleTaskCompletion(String taskId);
  Future<void> deleteTask(String taskId);
  void toggleHabit(String id);
}

/// Production adapter backed by WrindhaOS [AppProvider].
class AppProviderMilkyWorkspace implements MilkyWorkspace {
  final AppProvider _provider;

  AppProviderMilkyWorkspace(this._provider);

  @override
  bool get isLoggedIn => _provider.isLoggedIn;

  @override
  String get userName => _provider.user.name;

  @override
  int get focusScore => _provider.user.focusScore;

  @override
  int get activeStreak => _provider.user.activeStreak;

  @override
  List<Task> get tasks => _provider.tasks;

  @override
  List<Habit> get habits => _provider.habits;

  @override
  List<CalendarEvent> get calendarEvents => _provider.calendarEvents;

  @override
  List<StudySubject> get subjects => _provider.subjects;

  @override
  List<CareerRoadmapNode> get careerNodes => _provider.careerNodes;

  @override
  void addTask(String title, String category, String dueDateLabel, {int priority = 1}) {
    _provider.addTask(title, category, dueDateLabel, priority: priority);
  }

  @override
  void toggleTaskCompletion(String taskId) {
    _provider.toggleTaskCompletion(taskId);
  }

  @override
  Future<void> deleteTask(String taskId) => _provider.deleteTask(taskId);

  @override
  void toggleHabit(String id) {
    _provider.toggleHabit(id);
  }
}

/// Milky's unified, deterministic rule-based intelligence engine.
/// Both text and voice inputs pass through [processInput].
class MilkyRuleEngine {
  final MilkyWorkspace workspace;
  int _msgSeq = 0;

  MilkyRuleEngine({required this.workspace});

  Future<MilkyEngineResult> processInput(
    String rawInput, {
    MilkyContext? currentContext,
    bool fromVoice = false,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.now();
    final sanitized = MilkyIntentRegistry.sanitizeInput(rawInput);

    if (sanitized.isEmpty) {
      return _result(
        text: "I didn't catch that. Type or say a command like \"Show today's tasks\" or \"Create a task\".",
        intentId: MilkyIntentId.generalHelp,
        category: MilkyCategory.general,
        nextContext: currentContext,
        chips: const ["Show today's tasks", 'Create a task', 'Plan my day'],
        fromVoice: fromVoice,
        now: clock,
      );
    }

    final normalized = MilkyIntentRegistry.normalize(sanitized);

    // Expire stale multi-turn context after 5 minutes of inactivity.
    final activeContext = (currentContext != null &&
            clock.difference(currentContext.updatedAt).inMinutes < 5)
        ? currentContext
        : null;

    // 1. Handle active multi-turn context (confirmation or slot filling).
    if (activeContext != null) {
      if (MilkyIntentRegistry.isNegative(normalized)) {
        return _result(
          text: 'Okay, I cancelled that. No changes were made.',
          intentId: activeContext.pendingIntent,
          category: MilkyCategory.productivity,
          nextContext: null,
          chips: const ["Show today's tasks", 'Show my habits', 'Help'],
          fromVoice: fromVoice,
          now: clock,
        );
      }

      if (activeContext.awaitingConfirmation) {
        return _handleConfirmation(
          activeContext: activeContext,
          normalized: normalized,
          fromVoice: fromVoice,
          now: clock,
        );
      }

      if (activeContext.awaitingSlot != null) {
        return _handleSlotResponse(
          activeContext: activeContext,
          sanitized: sanitized,
          normalized: normalized,
          fromVoice: fromVoice,
          now: clock,
        );
      }
    }

    // 2. Fresh intent classification via priority-ordered registry.
    final intentId = MilkyIntentRegistry.detectIntent(normalized);

    // Enforce authentication for Category A (productivity) intents.
    if (_requiresAuth(intentId) && !workspace.isLoggedIn) {
      return _result(
        text: 'Please sign in to your WrindhaOS account first so I can safely access your personal productivity data.',
        intentId: intentId,
        category: MilkyCategory.productivity,
        nextContext: null,
        fromVoice: fromVoice,
        now: clock,
      );
    }

    switch (intentId) {
      case MilkyIntentId.greeting:
        return _handleGreeting(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.smallTalk:
        return _handleSmallTalk(normalized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.generalKnowledge:
        return _handleGeneralKnowledge(normalized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.generalHelp:
        return _handleGeneralHelp(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.createTask:
        return _startCreateTask(sanitized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.showTasks:
        return _handleShowTasks(normalized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.updateTask:
        return _handleUpdateTask(sanitized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.deleteTask:
        return _startDeleteTask(sanitized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.showHabits:
        return _handleShowHabits(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.updateHabit:
        return _handleUpdateHabit(sanitized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.showTimetable:
        return _handleShowTimetable(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.showGoals:
        return _handleShowGoals(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.showProgress:
        return _handleShowProgress(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.focusAssistance:
        return _result(
          text: 'Opening Focus Centre for you. Stay calm and take it one session at a time.',
          intentId: MilkyIntentId.focusAssistance,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.focusCentre,
          chips: const ["Show today's tasks", 'Plan my day'],
          fromVoice: fromVoice,
          now: clock,
        );
      case MilkyIntentId.openScreen:
        return _handleOpenScreen(normalized, fromVoice: fromVoice, now: clock);
      case MilkyIntentId.dailyPlanning:
        return _handleDailyPlanning(fromVoice: fromVoice, now: clock);
      case MilkyIntentId.unsupportedRequest:
        return _result(
          text: "I can't access live internet data, news, YouTube, movies, or live weather right now. I'm focused on your WrindhaOS tasks, habits, timetable, goals, focus sessions, and study progress.",
          intentId: MilkyIntentId.unsupportedRequest,
          category: MilkyCategory.unsupported,
          chips: const ["Show today's tasks", 'Plan my day', 'Help'],
          fromVoice: fromVoice,
          now: clock,
        );
      case MilkyIntentId.unknownIntent:
        return _result(
          text: "I'm not sure I understood that yet. You can ask me to create or show tasks, check habits, view your timetable, check progress, or open Focus Centre.",
          intentId: MilkyIntentId.unknownIntent,
          category: MilkyCategory.unsupported,
          chips: const ['Help', "Show today's tasks", 'Show my habits'],
          fromVoice: fromVoice,
          now: clock,
        );
    }
  }

  bool _requiresAuth(MilkyIntentId id) {
    switch (id) {
      case MilkyIntentId.createTask:
      case MilkyIntentId.showTasks:
      case MilkyIntentId.updateTask:
      case MilkyIntentId.deleteTask:
      case MilkyIntentId.showHabits:
      case MilkyIntentId.updateHabit:
      case MilkyIntentId.showTimetable:
      case MilkyIntentId.showGoals:
      case MilkyIntentId.showProgress:
      case MilkyIntentId.openScreen:
      case MilkyIntentId.focusAssistance:
      case MilkyIntentId.dailyPlanning:
        return true;
      case MilkyIntentId.greeting:
      case MilkyIntentId.smallTalk:
      case MilkyIntentId.generalKnowledge:
      case MilkyIntentId.generalHelp:
      case MilkyIntentId.unsupportedRequest:
      case MilkyIntentId.unknownIntent:
        return false;
    }
  }

  Future<MilkyEngineResult> _handleConfirmation({
    required MilkyContext activeContext,
    required String normalized,
    required bool fromVoice,
    required DateTime now,
  }) async {
    if (!MilkyIntentRegistry.isAffirmative(normalized)) {
      return _result(
        text: 'Please reply with "Yes" to confirm or "Cancel" to abort.',
        intentId: activeContext.pendingIntent,
        category: MilkyCategory.productivity,
        nextContext: activeContext.copyWith(updatedAt: now),
        chips: const ['Yes', 'No'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (activeContext.pendingIntent == MilkyIntentId.createTask) {
      final title = activeContext.slots['title'] ?? '';
      final dueDate = activeContext.slots['dueDate'] ?? 'Today';
      if (title.isEmpty) {
        return _result(
          text: 'Something went wrong — the task title was empty. Please try creating the task again.',
          intentId: MilkyIntentId.createTask,
          category: MilkyCategory.productivity,
          isError: true,
          fromVoice: fromVoice,
          now: now,
        );
      }
      workspace.addTask(title, 'Personal Growth', dueDate, priority: 1);
      return _result(
        text: 'Your task "$title" for $dueDate has been created successfully.',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        chips: const ["Show today's tasks", 'Plan my day'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (activeContext.pendingIntent == MilkyIntentId.deleteTask) {
      final taskId = activeContext.slots['taskId'] ?? '';
      final title = activeContext.slots['title'] ?? 'that task';
      if (taskId.isEmpty) {
        return _result(
          text: 'I could not find the task ID to delete. Please try again.',
          intentId: MilkyIntentId.deleteTask,
          category: MilkyCategory.productivity,
          isError: true,
          fromVoice: fromVoice,
          now: now,
        );
      }
      await workspace.deleteTask(taskId);
      return _result(
        text: 'Task "$title" has been deleted.',
        intentId: MilkyIntentId.deleteTask,
        category: MilkyCategory.productivity,
        chips: const ["Show today's tasks"],
        fromVoice: fromVoice,
        now: now,
      );
    }

    return _result(
      text: 'Action confirmed.',
      intentId: activeContext.pendingIntent,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  Future<MilkyEngineResult> _handleSlotResponse({
    required MilkyContext activeContext,
    required String sanitized,
    required String normalized,
    required bool fromVoice,
    required DateTime now,
  }) async {
    final slots = Map<String, String>.from(activeContext.slots);
    final slot = activeContext.awaitingSlot!;

    if (activeContext.pendingIntent == MilkyIntentId.createTask) {
      if (slot == 'title') {
        final extracted = MilkyIntentRegistry.extractTitle(sanitized) ?? _capitalize(sanitized);
        if (extracted.length < 2) {
          return _result(
            text: 'Please share a clear task title.',
            intentId: MilkyIntentId.createTask,
            category: MilkyCategory.productivity,
            nextContext: activeContext.copyWith(updatedAt: now),
            fromVoice: fromVoice,
            now: now,
          );
        }
        slots['title'] = extracted;
        if (!slots.containsKey('dueDate')) {
          return _result(
            text: 'When would you like to complete "$extracted"?',
            intentId: MilkyIntentId.createTask,
            category: MilkyCategory.productivity,
            nextContext: activeContext.copyWith(
              slots: slots,
              awaitingSlot: 'dueDate',
              updatedAt: now,
            ),
            chips: const ['Today', 'Tomorrow', 'This Week', 'Cancel'],
            fromVoice: fromVoice,
            now: now,
          );
        }
      } else if (slot == 'dueDate') {
        final dateLabel = MilkyIntentRegistry.extractDateLabel(sanitized) ?? _capitalize(sanitized);
        slots['dueDate'] = dateLabel;
      }

      final title = slots['title']!;
      final dueDate = slots['dueDate']!;
      return _result(
        text: 'Your task "$title" ($dueDate) is ready. Would you like me to create it?',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        nextContext: activeContext.copyWith(
          slots: slots,
          clearAwaitingSlot: true,
          awaitingConfirmation: true,
          updatedAt: now,
        ),
        chips: const ['Yes', 'No'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (activeContext.pendingIntent == MilkyIntentId.deleteTask && slot == 'title') {
      final match = _findTask(sanitized);
      if (match == null) {
        return _result(
          text: 'I could not find a task matching "$sanitized". Please check the task name or say "Cancel".',
          intentId: MilkyIntentId.deleteTask,
          category: MilkyCategory.productivity,
          nextContext: activeContext.copyWith(updatedAt: now),
          chips: const ["Show today's tasks", 'Cancel'],
          fromVoice: fromVoice,
          now: now,
        );
      }
      slots['taskId'] = match.id;
      slots['title'] = match.title;
      return _result(
        text: 'Are you sure you want to delete "${match.title}"? This cannot be undone.',
        intentId: MilkyIntentId.deleteTask,
        category: MilkyCategory.productivity,
        nextContext: activeContext.copyWith(
          slots: slots,
          clearAwaitingSlot: true,
          awaitingConfirmation: true,
          updatedAt: now,
        ),
        chips: const ['Yes', 'No'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (activeContext.pendingIntent == MilkyIntentId.updateTask && slot == 'title') {
      return _completeTaskByQuery(sanitized, fromVoice: fromVoice, now: now);
    }

    if (activeContext.pendingIntent == MilkyIntentId.updateHabit && slot == 'habitTitle') {
      return _toggleHabitByQuery(sanitized, fromVoice: fromVoice, now: now);
    }

    return _result(
      text: "Let's start fresh. What would you like to do?",
      intentId: MilkyIntentId.generalHelp,
      category: MilkyCategory.general,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleGreeting({required bool fromVoice, required DateTime now}) {
    final name = workspace.isLoggedIn && workspace.userName.trim().isNotEmpty
        ? ' ${workspace.userName.trim().split(' ').first}'
        : '';
    return _result(
      text: "Hi$name! I'm Milky, your WrindhaOS productivity assistant. How can I help you today?",
      intentId: MilkyIntentId.greeting,
      category: MilkyCategory.general,
      chips: const ["Show today's tasks", 'Create a task', 'Plan my day', 'Open Focus Centre'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleSmallTalk(String normalized, {required bool fromVoice, required DateTime now}) {
    String reply;
    if (RegExp(r'\b(what is your name|who are you)\b').hasMatch(normalized)) {
      reply = "I'm Milky, WrindhaOS's built-in productivity and growth assistant. I'm a rule-based digital assistant designed to help you stay organized.";
    } else if (RegExp(r'\b(who developed you|who created you|who made you)\b').hasMatch(normalized)) {
      reply = 'I was created by the WrindhaOS team to help you manage tasks, habits, schedules, and focus sessions smoothly.';
    } else if (RegExp(r'\b(what is your age|how old are you)\b').hasMatch(normalized)) {
      reply = "I don't have a human age — I'm a software assistant built into WrindhaOS!";
    } else if (RegExp(r'\bhow are you\b').hasMatch(normalized)) {
      reply = "I'm running smoothly and ready to help you have a focused, productive day. How are you doing?";
    } else if (RegExp(r'\b(joke)\b').hasMatch(normalized)) {
      reply = "Why did the calendar break up with the to-do list? Because it felt like its days were numbered! Ready to check today's tasks?";
    } else if (RegExp(r'\b(motivate|motivation|quote)\b').hasMatch(normalized)) {
      reply = 'Small consistent steps beat occasional giant leaps. Pick one priority task and give it 25 calm minutes in Focus Centre!';
    } else if (RegExp(r'\b(tip|productivity tip)\b').hasMatch(normalized)) {
      reply = 'Try time-blocking your single most important task first thing, and keep your daily habit list realistic so your streak stays strong.';
    } else if (RegExp(r'\b(thank you|thanks)\b').hasMatch(normalized)) {
      reply = "You're very welcome! Let me know whenever you need help with your tasks, habits, or schedule.";
    } else {
      reply = 'Goodbye! Stay consistent and come back anytime you want to organize your day.';
    }

    return _result(
      text: reply,
      intentId: MilkyIntentId.smallTalk,
      category: MilkyCategory.general,
      chips: const ["Show today's tasks", 'Show my habits', 'Motivate me'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleGeneralKnowledge(String normalized, {required bool fromVoice, required DateTime now}) {
    String reply;
    if (normalized.contains('pomodoro')) {
      reply = 'The Pomodoro Technique breaks work into 25-minute focused intervals followed by 5-minute breaks. You can run it right inside WrindhaOS Focus Centre!';
    } else if (normalized.contains('eisenhower')) {
      reply = 'The Eisenhower Matrix organizes tasks into four quadrants by urgency and importance: Do First, Schedule, Delegate, and Eliminate.';
    } else if (normalized.contains('smart')) {
      reply = 'SMART stands for Specific, Measurable, Achievable, Relevant, and Time-bound — a clear framework for turning broad ambitions into actionable goals.';
    } else if (normalized.contains('habit stacking')) {
      reply = 'Habit stacking pairs a new habit with an existing daily routine (for example: "After my morning tea, I will review my tasks for 2 minutes").';
    } else if (normalized.contains('time blocking')) {
      reply = 'Time blocking assigns dedicated calendar blocks to specific tasks so your schedule reflects your actual priorities.';
    } else {
      reply = 'Spaced repetition reviews material at increasing intervals right before you would forget it, making study sessions much more efficient.';
    }

    return _result(
      text: reply,
      intentId: MilkyIntentId.generalKnowledge,
      category: MilkyCategory.general,
      chips: const ['Open Focus Centre', 'Create a task', 'Help'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleGeneralHelp({required bool fromVoice, required DateTime now}) {
    return _result(
      text: 'Here is what I can help you with:\n'
          '• Tasks: "Create a task", "Show today\'s tasks", "Mark [task] done", "Delete task"\n'
          '• Habits: "Show my habits", "Complete [habit] habit"\n'
          '• Schedule & Goals: "Show my timetable", "Show my goals", "Show my progress"\n'
          '• Focus & Planning: "Open Focus Centre", "Plan my day"',
      intentId: MilkyIntentId.generalHelp,
      category: MilkyCategory.general,
      chips: const ["Show today's tasks", 'Create a task', 'Show my habits', 'Plan my day'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateTask(String sanitized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyIntentRegistry.extractTitle(sanitized);
    final dueDate = MilkyIntentRegistry.extractDateLabel(sanitized);
    final slots = <String, String>{};
    if (title != null && title.isNotEmpty) slots['title'] = title;
    if (dueDate != null && dueDate.isNotEmpty) slots['dueDate'] = dueDate;

    if (!slots.containsKey('title')) {
      return _result(
        text: 'What task would you like to create?',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(
          pendingIntent: MilkyIntentId.createTask,
          slots: slots,
          awaitingSlot: 'title',
          updatedAt: now,
        ),
        chips: const ['Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (!slots.containsKey('dueDate')) {
      return _result(
        text: 'When would you like to complete "${slots['title']}"?',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(
          pendingIntent: MilkyIntentId.createTask,
          slots: slots,
          awaitingSlot: 'dueDate',
          updatedAt: now,
        ),
        chips: const ['Today', 'Tomorrow', 'This Week', 'Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    return _result(
      text: 'Your task "${slots['title']}" (${slots['dueDate']}) is ready. Would you like me to create it?',
      intentId: MilkyIntentId.createTask,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(
        pendingIntent: MilkyIntentId.createTask,
        slots: slots,
        awaitingConfirmation: true,
        updatedAt: now,
      ),
      chips: const ['Yes', 'No'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowTasks(String normalized, {required bool fromVoice, required DateTime now}) {
    final allTasks = workspace.tasks;
    final onlyToday = normalized.contains('today');
    final filtered = onlyToday
        ? allTasks.where((t) =>
            t.dueDateLabel.toLowerCase() == 'today' ||
            (t.dueDate.year == now.year && t.dueDate.month == now.month && t.dueDate.day == now.day))
            .toList()
        : allTasks;

    if (filtered.isEmpty) {
      return _result(
        text: onlyToday
            ? 'You have no tasks scheduled for today.'
            : 'Your to-do list is currently empty.',
        intentId: MilkyIntentId.showTasks,
        category: MilkyCategory.productivity,
        chips: const ['Create a task', 'Open To-Do'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    final pending = filtered.where((t) => !t.isCompleted).toList();
    final completed = filtered.length - pending.length;
    final lines = pending.take(5).map((t) => '• ${t.title} (${t.dueDateLabel})').join('\n');
    final summary = pending.isEmpty
        ? 'All ${filtered.length} task(s) are completed! Great work.'
        : 'You have ${pending.length} pending task(s) and $completed completed:\n$lines';

    return _result(
      text: summary,
      intentId: MilkyIntentId.showTasks,
      category: MilkyCategory.productivity,
      chips: const ['Create a task', 'Plan my day', 'Open To-Do'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleUpdateTask(String sanitized, {required bool fromVoice, required DateTime now}) {
    final extracted = MilkyIntentRegistry.extractTitle(sanitized);
    if (extracted == null || extracted.isEmpty) {
      return _result(
        text: 'Which task would you like to mark as completed?',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(
          pendingIntent: MilkyIntentId.updateTask,
          awaitingSlot: 'title',
          updatedAt: now,
        ),
        chips: workspace.tasks.where((t) => !t.isCompleted).take(3).map((t) => t.title).toList(),
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _completeTaskByQuery(extracted, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _completeTaskByQuery(String query, {required bool fromVoice, required DateTime now}) {
    final match = _findTask(query);
    if (match == null) {
      return _result(
        text: 'I could not find a task matching "$query".',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        chips: const ["Show today's tasks"],
        fromVoice: fromVoice,
        now: now,
      );
    }
    if (match.isCompleted) {
      return _result(
        text: '"${match.title}" is already marked as completed.',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        chips: const ["Show today's tasks"],
        fromVoice: fromVoice,
        now: now,
      );
    }
    workspace.toggleTaskCompletion(match.id);
    return _result(
      text: 'Marked "${match.title}" as completed!',
      intentId: MilkyIntentId.updateTask,
      category: MilkyCategory.productivity,
      chips: const ["Show today's tasks", 'Show my progress'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startDeleteTask(String sanitized, {required bool fromVoice, required DateTime now}) {
    final extracted = MilkyIntentRegistry.extractTitle(sanitized);
    if (extracted == null || extracted.isEmpty) {
      return _result(
        text: 'Which task would you like to delete?',
        intentId: MilkyIntentId.deleteTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(
          pendingIntent: MilkyIntentId.deleteTask,
          awaitingSlot: 'title',
          updatedAt: now,
        ),
        chips: const ['Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final match = _findTask(extracted);
    if (match == null) {
      return _result(
        text: 'I could not find a task matching "$extracted".',
        intentId: MilkyIntentId.deleteTask,
        category: MilkyCategory.productivity,
        chips: const ["Show today's tasks"],
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'Are you sure you want to delete "${match.title}"? This cannot be undone.',
      intentId: MilkyIntentId.deleteTask,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(
        pendingIntent: MilkyIntentId.deleteTask,
        slots: {'taskId': match.id, 'title': match.title},
        awaitingConfirmation: true,
        updatedAt: now,
      ),
      chips: const ['Yes', 'No'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowHabits({required bool fromVoice, required DateTime now}) {
    final active = workspace.habits.where((h) => h.status == 'active').toList();
    if (active.isEmpty) {
      return _result(
        text: "You don't have any active habits tracked yet.",
        intentId: MilkyIntentId.showHabits,
        category: MilkyCategory.productivity,
        chips: const ['Open Habits'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final doneCount = active.where((h) => h.isCompleted).length;
    final lines = active.take(5).map((h) {
      final status = h.isCompleted ? 'Done' : 'Pending';
      return '• ${h.title} ($status, ${h.streakDay}-day streak)';
    }).join('\n');

    return _result(
      text: 'You have completed $doneCount of ${active.length} active habit(s):\n$lines',
      intentId: MilkyIntentId.showHabits,
      category: MilkyCategory.productivity,
      chips: const ['Open Habits', 'Show my progress'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleUpdateHabit(String sanitized, {required bool fromVoice, required DateTime now}) {
    final extracted = MilkyIntentRegistry.extractTitle(sanitized);
    if (extracted == null || extracted.isEmpty) {
      return _result(
        text: 'Which habit would you like to update?',
        intentId: MilkyIntentId.updateHabit,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(
          pendingIntent: MilkyIntentId.updateHabit,
          awaitingSlot: 'habitTitle',
          updatedAt: now,
        ),
        chips: workspace.habits.where((h) => h.status == 'active').take(3).map((h) => h.title).toList(),
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _toggleHabitByQuery(extracted, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _toggleHabitByQuery(String query, {required bool fromVoice, required DateTime now}) {
    final q = query.toLowerCase().trim();
    Habit? match;
    for (final h in workspace.habits) {
      if (h.title.toLowerCase() == q || h.title.toLowerCase().contains(q)) {
        match = h;
        break;
      }
    }
    if (match == null) {
      return _result(
        text: 'I could not find a habit matching "$query".',
        intentId: MilkyIntentId.updateHabit,
        category: MilkyCategory.productivity,
        chips: const ['Show my habits'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final wasCompleted = match.isCompleted;
    workspace.toggleHabit(match.id);
    return _result(
      text: wasCompleted
          ? 'Updated "${match.title}" back to pending.'
          : 'Awesome! Marked your "${match.title}" habit as completed.',
      intentId: MilkyIntentId.updateHabit,
      category: MilkyCategory.productivity,
      chips: const ['Show my habits', 'Show my progress'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowTimetable({required bool fromVoice, required DateTime now}) {
    final upcoming = workspace.calendarEvents
        .where((e) => e.endTime.isAfter(now) || (e.startTime.year == now.year && e.startTime.month == now.month && e.startTime.day == now.day))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (upcoming.isEmpty) {
      return _result(
        text: 'You have no upcoming events in your timetable right now.',
        intentId: MilkyIntentId.showTimetable,
        category: MilkyCategory.productivity,
        chips: const ['Open Timetable', 'Plan my day'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    final fmt = DateFormat('EEE, h:mm a');
    final lines = upcoming.take(5).map((e) => '• ${e.title} (${fmt.format(e.startTime)})').join('\n');
    return _result(
      text: 'Here is your upcoming schedule:\n$lines',
      intentId: MilkyIntentId.showTimetable,
      category: MilkyCategory.productivity,
      chips: const ['Open Timetable', 'Open Focus Centre'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowGoals({required bool fromVoice, required DateTime now}) {
    final allNodes = workspace.careerNodes;
    final goals = allNodes.where((n) => n.section.toUpperCase() == 'GOAL').toList();
    final displayList = goals.isNotEmpty ? goals : allNodes;

    if (displayList.isEmpty) {
      return _result(
        text: "You haven't added any goals or roadmap milestones yet.",
        intentId: MilkyIntentId.showGoals,
        category: MilkyCategory.productivity,
        chips: const ['Open Goals'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    final lines = displayList.take(5).map((g) => '• ${g.title} (${g.status})').join('\n');
    return _result(
      text: 'Here are your current goals & roadmap items:\n$lines',
      intentId: MilkyIntentId.showGoals,
      category: MilkyCategory.productivity,
      chips: const ['Open Goals', 'Show my progress'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowProgress({required bool fromVoice, required DateTime now}) {
    final totalTasks = workspace.tasks.length;
    final doneTasks = workspace.tasks.where((t) => t.isCompleted).length;
    final activeHabits = workspace.habits.where((h) => h.status == 'active').toList();
    final doneHabits = activeHabits.where((h) => h.isCompleted).length;
    final subjects = workspace.subjects;
    final avgStudy = subjects.isEmpty
        ? null
        : (subjects.map((s) => s.progress).reduce((a, b) => a + b) / subjects.length * 100).round();

    final buffer = StringBuffer()
      ..writeln('Here is your current WrindhaOS progress:')
      ..writeln('• Focus Score: ${workspace.focusScore} | Active Streak: ${workspace.activeStreak} day(s)')
      ..writeln('• Tasks: $doneTasks/$totalTasks completed')
      ..writeln('• Habits: $doneHabits/${activeHabits.length} completed');
    if (avgStudy != null) {
      buffer.writeln('• Studies: $avgStudy% average across ${subjects.length} subject(s)');
    }

    return _result(
      text: buffer.toString().trim(),
      intentId: MilkyIntentId.showProgress,
      category: MilkyCategory.productivity,
      chips: const ['Open Analytics', 'Open Focus Centre'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleOpenScreen(String normalized, {required bool fromVoice, required DateTime now}) {
    final target = MilkyIntentRegistry.extractScreenTarget(normalized);
    if (target == null) {
      return _result(
        text: 'Which screen would you like me to open? For example: Focus Centre, To-Do, Habits, Timetable, Goals, Studies, or Analytics.',
        intentId: MilkyIntentId.openScreen,
        category: MilkyCategory.productivity,
        chips: const ['Open Focus Centre', 'Open To-Do', 'Open Habits', 'Open Timetable'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    return _result(
      text: 'Opening ${_screenLabel(target)} for you.',
      intentId: MilkyIntentId.openScreen,
      category: MilkyCategory.productivity,
      navigationTarget: target,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleDailyPlanning({required bool fromVoice, required DateTime now}) {
    final pendingTasks = workspace.tasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final pendingHabits = workspace.habits.where((h) => h.status == 'active' && !h.isCompleted).toList();
    final todayEvents = workspace.calendarEvents
        .where((e) => e.startTime.year == now.year && e.startTime.month == now.month && e.startTime.day == now.day)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (pendingTasks.isEmpty && pendingHabits.isEmpty && todayEvents.isEmpty) {
      return _result(
        text: 'Your slate is clear today! Would you like to create a new task or start a Focus session?',
        intentId: MilkyIntentId.dailyPlanning,
        category: MilkyCategory.productivity,
        chips: const ['Create a task', 'Open Focus Centre'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    final buffer = StringBuffer("Here's a practical plan based on your WrindhaOS data:\n");
    if (todayEvents.isNotEmpty) {
      final fmt = DateFormat('h:mm a');
      buffer.writeln('1. Upcoming schedule: ${todayEvents.first.title} at ${fmt.format(todayEvents.first.startTime)}.');
    }
    if (pendingTasks.isNotEmpty) {
      final top = pendingTasks.take(3).map((t) => t.title).join(', ');
      buffer.writeln('2. Top priority tasks: $top.');
    }
    if (pendingHabits.isNotEmpty) {
      final habits = pendingHabits.take(2).map((h) => h.title).join(', ');
      buffer.writeln('3. Habits still to complete: $habits.');
    }
    buffer.write('Tip: Start with one 25-minute Focus Centre session on your top task.');

    return _result(
      text: buffer.toString(),
      intentId: MilkyIntentId.dailyPlanning,
      category: MilkyCategory.productivity,
      chips: const ['Open Focus Centre', "Show today's tasks", 'Show my habits'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  Task? _findTask(String query) {
    final q = query.toLowerCase().trim();
    for (final t in workspace.tasks) {
      if (t.title.toLowerCase() == q) return t;
    }
    for (final t in workspace.tasks) {
      if (t.title.toLowerCase().contains(q)) return t;
    }
    return null;
  }

  String _screenLabel(MilkyNavigationTarget target) {
    switch (target) {
      case MilkyNavigationTarget.focusCentre:
        return 'Focus Centre';
      case MilkyNavigationTarget.todo:
        return 'To-Do';
      case MilkyNavigationTarget.habits:
        return 'Habits';
      case MilkyNavigationTarget.timetable:
        return 'Timetable';
      case MilkyNavigationTarget.goals:
        return 'Personal Growth & Goals';
      case MilkyNavigationTarget.studies:
        return 'Studies';
      case MilkyNavigationTarget.analytics:
        return 'Analytics';
      case MilkyNavigationTarget.expenses:
        return 'Expense Tracker';
      case MilkyNavigationTarget.notes:
        return 'Notes & Journal';
      case MilkyNavigationTarget.profile:
        return 'Profile';
      case MilkyNavigationTarget.plans:
        return 'WrindhaOS Plans';
    }
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  MilkyEngineResult _result({
    required String text,
    required MilkyIntentId intentId,
    required MilkyCategory category,
    MilkyContext? nextContext,
    List<String> chips = const [],
    MilkyNavigationTarget? navigationTarget,
    bool isError = false,
    required bool fromVoice,
    required DateTime now,
  }) {
    _msgSeq++;
    return MilkyEngineResult(
      reply: MilkyMessage(
        id: 'milky_${now.microsecondsSinceEpoch}_$_msgSeq',
        text: text,
        isUser: false,
        timestamp: now,
        intentId: intentId,
        category: category,
        suggestionChips: chips,
        navigationTarget: navigationTarget,
        isError: isError,
        fromVoice: fromVoice,
      ),
      nextContext: nextContext,
    );
  }
}
