import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:productivity_app/config/subscription_config.dart';
import 'package:productivity_app/features/milky/milky_models.dart';
import 'package:productivity_app/features/milky/milky_nlu.dart';
import 'package:productivity_app/features/milky/milky_rule_engine.dart';
import 'package:productivity_app/models/analytics_models.dart';
import 'package:productivity_app/models/models.dart';
import 'package:productivity_app/services/analytics_service.dart';
import 'package:productivity_app/services/feature_access_service.dart';

class FakeMilkyWorkspace implements MilkyWorkspace {
  @override
  bool isLoggedIn;
  @override
  String userName;
  @override
  String userEmail;
  @override
  SubscriptionPlanType currentPlan;
  @override
  int focusScore;
  @override
  int activeStreak;
  @override
  bool isDarkMode;
  @override
  double monthlyBudget;
  @override
  List<AppNotification> notifications;
  @override
  List<Task> tasks;
  @override
  List<Task> priorityMatrixTasks;
  @override
  List<Task> organizeTasks;
  @override
  List<Habit> habits;
  @override
  List<StudySubject> subjects;
  @override
  List<StudyItem> studyItems;
  @override
  List<StudyUnit> studyUnits;
  @override
  List<StudyTopic> studyTopics;
  @override
  List<CalendarEvent> calendarEvents;
  @override
  List<ExpenseTransaction> expenses;
  @override
  List<JournalEntry> journalEntries;
  @override
  List<CareerRoadmapNode> careerNodes;

  bool syncedCloud = false;

  FakeMilkyWorkspace({
    this.isLoggedIn = true,
    this.userName = 'Aarav Sharma',
    this.userEmail = 'aarav@wrindha.app',
    this.currentPlan = SubscriptionPlanType.pro,
    this.focusScore = 82,
    this.activeStreak = 5,
    this.isDarkMode = false,
    this.monthlyBudget = 10000,
    List<AppNotification>? notifications,
    List<Task>? tasks,
    List<Task>? priorityMatrixTasks,
    List<Task>? organizeTasks,
    List<Habit>? habits,
    List<StudySubject>? subjects,
    List<StudyItem>? studyItems,
    List<StudyUnit>? studyUnits,
    List<StudyTopic>? studyTopics,
    List<CalendarEvent>? calendarEvents,
    List<ExpenseTransaction>? expenses,
    List<JournalEntry>? journalEntries,
    List<CareerRoadmapNode>? careerNodes,
  })  : notifications = notifications ?? [],
        tasks = tasks ?? [],
        priorityMatrixTasks = priorityMatrixTasks ?? [],
        organizeTasks = organizeTasks ?? [],
        habits = habits ?? [],
        subjects = subjects ?? [],
        studyItems = studyItems ?? [],
        studyUnits = studyUnits ?? [],
        studyTopics = studyTopics ?? [],
        calendarEvents = calendarEvents ?? [],
        expenses = expenses ?? [],
        journalEntries = journalEntries ?? [],
        careerNodes = careerNodes ?? [];

  @override
  bool hasAccess(AppFeature feature) => FeatureAccessService.hasAccess(feature, plan: currentPlan);

  @override
  int getHabitLimit() => FeatureAccessService.getHabitLimit(currentPlan);

  @override
  int getSubjectLimit() => FeatureAccessService.getSubjectLimit(currentPlan);

  @override
  double get availableBalance {
    final income = expenses.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final spent = expenses.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);
    return monthlyBudget + income - spent;
  }

  @override
  void updateUserName(String newName) => userName = newName;

  @override
  void toggleTheme([bool? isDark]) => isDarkMode = isDark ?? !isDarkMode;

  @override
  Future<void> syncAllDataFromCloud() async => syncedCloud = true;

  @override
  Future<void> logout() async => isLoggedIn = false;

  @override
  void clearAllNotifications() => notifications.clear();

  @override
  void addTask(String title, String category, String dueDateLabel, {int priority = 1, DateTime? dueDate, String? dueTime}) {
    tasks.add(Task(
      id: 't_${tasks.length + 1}',
      title: title,
      category: category,
      dueDateLabel: dueDateLabel,
      dueDate: dueDate ?? DateTime.now(),
      dueTime: dueTime ?? '05:00 PM',
      priority: priority,
    ));
  }

  @override
  void editTask(String taskId, String newTitle, int priority, String category, {DateTime? dueDate, String? dueTime, String? dueDateLabel}) {
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx != -1) {
      tasks[idx].title = newTitle;
      tasks[idx].priority = priority;
      tasks[idx].category = category;
      if (dueDate != null) tasks[idx].dueDate = dueDate;
      if (dueDateLabel != null) tasks[idx].dueDateLabel = dueDateLabel;
    }
  }

  @override
  void toggleTaskCompletion(String taskId) {
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx != -1) tasks[idx].isCompleted = !tasks[idx].isCompleted;
  }

  @override
  Future<void> deleteTask(String taskId) async => tasks.removeWhere((t) => t.id == taskId);

  @override
  void rescheduleOverdueTasksToTomorrow() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    for (final t in tasks.where((t) => !t.isCompleted)) {
      t.dueDate = tomorrow;
      t.dueDateLabel = 'Tomorrow';
    }
  }

  @override
  void addPriorityMatrixTask(String title, String tag, {int priority = 1, DateTime? dueDate, String? dueTime}) {
    priorityMatrixTasks.add(Task(
      id: 'pm_${priorityMatrixTasks.length + 1}',
      title: title,
      category: 'Priority Matrix',
      tag: tag,
      dueDateLabel: 'Today',
      dueDate: dueDate ?? DateTime.now(),
      priority: priority,
    ));
  }

  @override
  void togglePriorityMatrixTaskCompletion(String taskId) {
    final idx = priorityMatrixTasks.indexWhere((t) => t.id == taskId);
    if (idx != -1) priorityMatrixTasks[idx].isCompleted = !priorityMatrixTasks[idx].isCompleted;
  }

  @override
  Future<void> deletePriorityMatrixTask(String taskId) async => priorityMatrixTasks.removeWhere((t) => t.id == taskId);

  @override
  void addOrganizeTask(String title, String category, String dueDateLabel, {int priority = 1, DateTime? dueDate, String? dueTime}) {
    organizeTasks.add(Task(
      id: 'org_${organizeTasks.length + 1}',
      title: title,
      category: category,
      dueDateLabel: dueDateLabel,
      dueDate: dueDate ?? DateTime.now(),
      priority: priority,
    ));
  }

  @override
  void addHabit(Habit habit) => habits.add(habit);

  @override
  void editHabit(String id, {required String title, required String category, required String frequency, required List<int> selectedDays}) {
    final idx = habits.indexWhere((h) => h.id == id);
    if (idx != -1) habits[idx].title = title;
  }

  @override
  void pauseHabit(String id) {
    final idx = habits.indexWhere((h) => h.id == id);
    if (idx != -1) habits[idx].status = 'paused';
  }

  @override
  void resumeHabit(String id) {
    final idx = habits.indexWhere((h) => h.id == id);
    if (idx != -1) habits[idx].status = 'active';
  }

  @override
  void toggleHabit(String id) {
    final idx = habits.indexWhere((h) => h.id == id);
    if (idx != -1) habits[idx].isCompleted = !habits[idx].isCompleted;
  }

  @override
  Future<void> deleteHabit(String id) async => habits.removeWhere((h) => h.id == id);

  @override
  void addSubject(StudySubject subject) => subjects.add(subject);

  @override
  Future<void> deleteSubject(String id) async => subjects.removeWhere((s) => s.id == id);

  @override
  void addStudyItem(StudyItem item) => studyItems.add(item);

  @override
  void toggleStudyItem(String id) {
    final idx = studyItems.indexWhere((s) => s.id == id);
    if (idx != -1) studyItems[idx].isCompleted = !studyItems[idx].isCompleted;
  }

  @override
  void addStudyUnit(StudyUnit unit) => studyUnits.add(unit);

  @override
  void toggleStudyTopic(String topicId) {
    final idx = studyTopics.indexWhere((t) => t.id == topicId);
    if (idx != -1) studyTopics[idx].isCompleted = !studyTopics[idx].isCompleted;
  }

  @override
  void addCalendarEvent(String title, String description, DateTime date, TimeOfDay startTime, TimeOfDay endTime, String location, String type) {
    calendarEvents.add(CalendarEvent(
      id: 'ev_${calendarEvents.length + 1}',
      title: title,
      startTime: DateTime(date.year, date.month, date.day, startTime.hour, startTime.minute),
      endTime: DateTime(date.year, date.month, date.day, endTime.hour, endTime.minute),
    ));
  }

  @override
  void toggleEventCompletion(String eventId) {
    final idx = calendarEvents.indexWhere((e) => e.id == eventId);
    if (idx != -1) calendarEvents[idx].isCompleted = !calendarEvents[idx].isCompleted;
  }

  @override
  Future<void> deleteCalendarEvent(String eventId) async => calendarEvents.removeWhere((e) => e.id == eventId);

  @override
  void recordFocusSession(int minutes) => focusScore += minutes;

  @override
  void addExpense(String title, String category, double amount, {bool isIncome = false, String paymentMethod = 'UPI'}) {
    expenses.insert(0, ExpenseTransaction(id: 'exp_${expenses.length + 1}', title: title, category: category, amount: amount, isIncome: isIncome, date: DateTime.now()));
  }

  @override
  void deleteExpense(String id) => expenses.removeWhere((e) => e.id == id);

  @override
  Future<void> editMonthlyBudget(double amount) async => monthlyBudget = amount;

  @override
  void addJournalEntry(JournalEntry entry) => journalEntries.insert(0, entry);

  @override
  void updateJournalEntry(JournalEntry entry) {
    final idx = journalEntries.indexWhere((j) => j.id == entry.id);
    if (idx != -1) journalEntries[idx] = entry;
  }

  @override
  Future<void> deleteJournalEntry(String id) async => journalEntries.removeWhere((j) => j.id == id);

  @override
  void addCareerNode(CareerRoadmapNode node) => careerNodes.add(node);

  @override
  void toggleCareerNode(String id) {
    final idx = careerNodes.indexWhere((c) => c.id == id);
    if (idx != -1) careerNodes[idx].isCompleted = !careerNodes[idx].isCompleted;
  }

  @override
  Future<void> deleteCareerNode(String id) async => careerNodes.removeWhere((c) => c.id == id);

  @override
  OverviewAnalyticsData calculateOverview(DateRangePeriod period) => AnalyticsService.calculateOverview(
        habits: habits,
        subjects: subjects,
        studyItems: studyItems,
        tasks: tasks,
        expenses: expenses,
        monthlyBudget: monthlyBudget,
        goals: careerNodes,
        period: period,
      );

  @override
  HabitAnalyticsData calculateHabits(DateRangePeriod period) => AnalyticsService.calculateHabits(habits: habits, period: period);

  @override
  StudyAnalyticsData calculateStudies(DateRangePeriod period) => AnalyticsService.calculateStudies(subjects: subjects, studyItems: studyItems, tasks: tasks, period: period);

  @override
  ExpenseAnalyticsData calculateExpenses(DateRangePeriod period) => AnalyticsService.calculateExpenses(expenses: expenses, monthlyBudget: monthlyBudget, period: period);

  @override
  GoalAnalyticsData calculateGoals(DateRangePeriod period) => AnalyticsService.calculateGoals(roadmapNodes: careerNodes);
}

void main() {
  late FakeMilkyWorkspace workspace;
  late MilkyRuleEngine engine;

  setUp(() {
    workspace = FakeMilkyWorkspace(
      tasks: [
        Task(id: 't1', title: 'Revise Physics', category: 'Studies', dueDateLabel: 'Today', dueDate: DateTime.now(), priority: 1),
        Task(id: 't2', title: 'Clean Desk', category: 'Personal', dueDateLabel: 'Today', dueDate: DateTime.now(), priority: 3),
      ],
      habits: [Habit(id: 'h1', title: 'Morning Reading', streakDay: 4)],
      calendarEvents: [
        CalendarEvent(
          id: 'e1',
          title: 'Deep Work Block',
          startTime: DateTime.now().add(const Duration(hours: 1)),
          endTime: DateTime.now().add(const Duration(hours: 2)),
        ),
      ],
      subjects: [StudySubject(id: 's1', name: 'Mathematics', progress: 0.6)],
      careerNodes: [CareerRoadmapNode(id: 'g1', section: 'GOAL', title: 'Complete Flutter App')],
      expenses: [ExpenseTransaction(id: 'ex1', title: 'Lunch', category: 'Food', amount: 150, date: DateTime.now())],
      journalEntries: [JournalEntry(id: 'j1', title: 'Evening Note', content: 'Private secret body', date: DateTime.now())],
    );
    engine = MilkyRuleEngine(workspace: workspace);
  });

  group('Dashboard, To-Do, Matrices & Contextual Follow-Ups', () {
    test('provides real dashboard summary', () async {
      final res = await engine.processInput('How is my day going?');
      expect(res.reply.intentId, MilkyIntentId.dashboardSummary);
      expect(res.reply.text, contains('2 still pending'));
    });

    test('multi-parameter task creation extracts title, date, and time', () async {
      final r1 = await engine.processInput('Add a task to study physics tomorrow at 6 PM');
      expect(r1.nextContext?.awaitingConfirmation, isTrue);
      final r2 = await engine.processInput('Yes', currentContext: r1.nextContext);
      expect(workspace.tasks.length, 3);
      expect(workspace.tasks.last.dueDateLabel, 'Tomorrow');
      expect(workspace.tasks.last.dueTime, '06:00 PM');
      expect(r2.nextContext, isNull);
    });

    test('contextual follow-ups filter urgent tasks and complete by ordinal', () async {
      final r1 = await engine.processInput('Show my tasks');
      final r2 = await engine.processInput('Which ones are urgent?', currentContext: r1.nextContext);
      expect(r2.reply.text, contains('Revise Physics'));
      expect(r2.reply.text, isNot(contains('Clean Desk')));

      await engine.processInput('Mark the first one done', currentContext: r2.nextContext);
      expect(workspace.tasks.first.isCompleted, isTrue);
    });

    test('creates priority matrix task', () async {
      final res = await engine.processInput('Add urgent report to priority matrix');
      expect(res.reply.intentId, MilkyIntentId.createMatrixTask);
      expect(workspace.priorityMatrixTasks.length, 1);
    });
  });

  group('Habits, Studies, Timetable & Focus', () {
    test('creates, pauses, resumes, and enforces Free habit limit', () async {
      final r1 = await engine.processInput('Create a daily walking habit');
      expect(r1.nextContext?.awaitingConfirmation, isTrue);
      await engine.processInput('Yes', currentContext: r1.nextContext);
      expect(workspace.habits.length, 2);

      await engine.processInput('Pause my Morning Reading habit');
      expect(workspace.habits.first.status, 'paused');

      workspace.currentPlan = SubscriptionPlanType.free;
      final blocked = await engine.processInput('Create a daily meditation habit');
      expect(blocked.reply.text, contains('Free Plan limit'));
    });

    test('shows studies and adds subject with confirmation', () async {
      final show = await engine.processInput('How much study work is pending?');
      expect(show.reply.text, contains('Mathematics'));

      final add = await engine.processInput('Add Chemistry to my study plan');
      expect(add.nextContext?.awaitingConfirmation, isTrue);
      await engine.processInput('Yes', currentContext: add.nextContext);
      expect(workspace.subjects.length, 2);
    });

    test('finds free time and logs focus session', () async {
      final free = await engine.processInput('When am I free?');
      expect(free.reply.text, contains('Deep Work Block'));

      final focus = await engine.processInput('Log a 25-minute focus session');
      expect(focus.reply.intentId, MilkyIntentId.logFocusSession);
      expect(workspace.focusScore, 107);
    });
  });

  group('Finance, Analytics, Journal, Goals & Settings', () {
    test('adds expense with confirmation and updates budget', () async {
      final r1 = await engine.processInput('Add an expense of 250 rupees for food');
      expect(r1.nextContext?.awaitingConfirmation, isTrue);
      await engine.processInput('Yes', currentContext: r1.nextContext);
      expect(workspace.expenses.length, 2);
      expect(workspace.expenses.first.amount, 250);

      final summary = await engine.processInput('How much did I spend this month?');
      expect(summary.reply.text, contains('400'));
    });

    test('computes real analytics via AnalyticsService', () async {
      final res = await engine.processInput('Give me my weekly productivity report');
      expect(res.reply.intentId, MilkyIntentId.showAnalytics);
      expect(res.reply.text, contains('Overall Productivity Score'));
    });

    test('protects journal content in spokenText', () async {
      final res = await engine.processInput('Show my journal entries');
      expect(res.reply.text, contains('Evening Note'));
      expect(res.reply.spokenText, isNot(contains('Private secret body')));
    });

    test('multi-turn goal creation sets title and deadline', () async {
      final r1 = await engine.processInput('Create a goal');
      final r2 = await engine.processInput('Complete my certification', currentContext: r1.nextContext);
      final r3 = await engine.processInput('March 30', currentContext: r2.nextContext);
      expect(r3.nextContext?.awaitingConfirmation, isTrue);
      await engine.processInput('Yes', currentContext: r3.nextContext);
      expect(workspace.careerNodes.length, 2);
      expect(workspace.careerNodes.last.title, 'Complete my certification');
    });

    test('toggles theme, explains plan, and enforces Pro gate on Free plan', () async {
      await engine.processInput('Switch to dark mode');
      expect(workspace.isDarkMode, isTrue);

      workspace.currentPlan = SubscriptionPlanType.free;
      final blocked = await engine.processInput('How much did I spend this month?');
      expect(blocked.reply.text, contains('WrindhaOS Pro feature'));

      final plan = await engine.processInput('What is my plan?');
      expect(plan.reply.text, contains('Free Plan'));
    });
  });

  group('Security, Unsupported & NLU Typo Tolerance', () {
    test('blocks unauthenticated access and handles typos', () async {
      expect(MilkyNlu.normalize('show my habbits tommorow'), contains('habits tomorrow'));

      workspace.isLoggedIn = false;
      final blocked = await engine.processInput('How is my day going?');
      expect(blocked.reply.text.toLowerCase(), contains('sign in'));
    });

    test('refuses unsupported external requests honestly', () async {
      final res = await engine.processInput("Show me today's news");
      expect(res.reply.intentId, MilkyIntentId.unsupportedRequest);
    });
  });
}
