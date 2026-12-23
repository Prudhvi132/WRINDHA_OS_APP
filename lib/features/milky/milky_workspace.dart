import 'package:flutter/material.dart';
import '../../config/subscription_config.dart';
import '../../models/analytics_models.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../services/analytics_service.dart';

/// Complete application-wide workspace abstraction for Milky.
/// Production uses [AppProviderMilkyWorkspace]; tests can implement [MilkyWorkspace].
abstract class MilkyWorkspace {
  // Auth, Profile & Plan
  bool get isLoggedIn;
  String get userName;
  String get userEmail;
  SubscriptionPlanType get currentPlan;
  bool hasAccess(AppFeature feature);
  int getHabitLimit();
  int getSubjectLimit();
  int get focusScore;
  int get activeStreak;
  bool get isDarkMode;

  void updateUserName(String newName);
  void toggleTheme([bool? isDark]);
  Future<void> syncAllDataFromCloud();
  Future<void> logout();

  // Notifications
  List<AppNotification> get notifications;
  void clearAllNotifications();

  // To-Do & Matrices
  List<Task> get tasks;
  List<Task> get priorityMatrixTasks;
  List<Task> get organizeTasks;
  void addTask(String title, String category, String dueDateLabel, {int priority = 1, DateTime? dueDate, String? dueTime});
  void editTask(String taskId, String newTitle, int priority, String category, {DateTime? dueDate, String? dueTime, String? dueDateLabel});
  void toggleTaskCompletion(String taskId);
  Future<void> deleteTask(String taskId);
  void rescheduleOverdueTasksToTomorrow();
  void addPriorityMatrixTask(String title, String tag, {int priority = 1, DateTime? dueDate, String? dueTime});
  void togglePriorityMatrixTaskCompletion(String taskId);
  Future<void> deletePriorityMatrixTask(String taskId);
  void addOrganizeTask(String title, String category, String dueDateLabel, {int priority = 1, DateTime? dueDate, String? dueTime});

  // Habits
  List<Habit> get habits;
  void addHabit(Habit habit);
  void editHabit(String id, {required String title, required String category, required String frequency, required List<int> selectedDays});
  void pauseHabit(String id);
  void resumeHabit(String id);
  void toggleHabit(String id);
  Future<void> deleteHabit(String id);

  // Studies & Syllabus
  List<StudySubject> get subjects;
  List<StudyItem> get studyItems;
  List<StudyUnit> get studyUnits;
  List<StudyTopic> get studyTopics;
  void addSubject(StudySubject subject);
  Future<void> deleteSubject(String id);
  void addStudyItem(StudyItem item);
  void toggleStudyItem(String id);
  void addStudyUnit(StudyUnit unit);
  void toggleStudyTopic(String topicId);

  // Timetable & Calendar
  List<CalendarEvent> get calendarEvents;
  void addCalendarEvent(String title, String description, DateTime date, TimeOfDay startTime, TimeOfDay endTime, String location, String type);
  void toggleEventCompletion(String eventId);
  Future<void> deleteCalendarEvent(String eventId);

  // Focus Centre
  void recordFocusSession(int minutes);

  // Finance & Expenses
  List<ExpenseTransaction> get expenses;
  double get monthlyBudget;
  double get availableBalance;
  void addExpense(String title, String category, double amount, {bool isIncome = false, String paymentMethod = 'UPI'});
  void deleteExpense(String id);
  Future<void> editMonthlyBudget(double amount);

  // Journal & Notes
  List<JournalEntry> get journalEntries;
  void addJournalEntry(JournalEntry entry);
  void updateJournalEntry(JournalEntry entry);
  Future<void> deleteJournalEntry(String id);

  // Goals, Milestones & Career Roadmap
  List<CareerRoadmapNode> get careerNodes;
  void addCareerNode(CareerRoadmapNode node);
  void toggleCareerNode(String id);
  Future<void> deleteCareerNode(String id);

  // Analytics
  OverviewAnalyticsData calculateOverview(DateRangePeriod period);
  HabitAnalyticsData calculateHabits(DateRangePeriod period);
  StudyAnalyticsData calculateStudies(DateRangePeriod period);
  ExpenseAnalyticsData calculateExpenses(DateRangePeriod period);
  GoalAnalyticsData calculateGoals(DateRangePeriod period);
}

/// Production workspace backed directly by WrindhaOS [AppProvider] & [AnalyticsService].
class AppProviderMilkyWorkspace implements MilkyWorkspace {
  final AppProvider _p;

  AppProviderMilkyWorkspace(this._p);

  @override
  bool get isLoggedIn => _p.isLoggedIn;
  @override
  String get userName => _p.user.name;
  @override
  String get userEmail => _p.user.email;
  @override
  SubscriptionPlanType get currentPlan => _p.currentPlan;
  @override
  bool hasAccess(AppFeature feature) => _p.hasAccess(feature);
  @override
  int getHabitLimit() => _p.getHabitLimit();
  @override
  int getSubjectLimit() => _p.getSubjectLimit();
  @override
  int get focusScore => _p.user.focusScore;
  @override
  int get activeStreak => _p.user.activeStreak;
  @override
  bool get isDarkMode => _p.isDarkMode;

  @override
  void updateUserName(String newName) => _p.updateUserName(newName);
  @override
  void toggleTheme([bool? isDark]) => _p.toggleTheme(isDark);
  @override
  Future<void> syncAllDataFromCloud() => _p.syncAllDataFromCloud();
  @override
  Future<void> logout() => _p.logout();

  @override
  List<AppNotification> get notifications => _p.notifications;
  @override
  void clearAllNotifications() => _p.clearAllNotifications();

  @override
  List<Task> get tasks => _p.tasks;
  @override
  List<Task> get priorityMatrixTasks => _p.priorityMatrixTasks;
  @override
  List<Task> get organizeTasks => _p.organizeTasks;

  @override
  void addTask(String title, String category, String dueDateLabel, {int priority = 1, DateTime? dueDate, String? dueTime}) {
    _p.addTask(title, category, dueDateLabel, priority: priority, dueDate: dueDate, dueTime: dueTime);
  }

  @override
  void editTask(String taskId, String newTitle, int priority, String category, {DateTime? dueDate, String? dueTime, String? dueDateLabel}) {
    _p.editTask(taskId, newTitle, priority, category, dueDate: dueDate, dueTime: dueTime, dueDateLabel: dueDateLabel);
  }

  @override
  void toggleTaskCompletion(String taskId) => _p.toggleTaskCompletion(taskId);
  @override
  Future<void> deleteTask(String taskId) => _p.deleteTask(taskId);
  @override
  void rescheduleOverdueTasksToTomorrow() => _p.rescheduleOverdueTasksToTomorrow();

  @override
  void addPriorityMatrixTask(String title, String tag, {int priority = 1, DateTime? dueDate, String? dueTime}) {
    _p.addPriorityMatrixTask(title, tag, priority: priority, dueDate: dueDate, dueTime: dueTime);
  }

  @override
  void togglePriorityMatrixTaskCompletion(String taskId) => _p.togglePriorityMatrixTaskCompletion(taskId);
  @override
  Future<void> deletePriorityMatrixTask(String taskId) => _p.deletePriorityMatrixTask(taskId);

  @override
  void addOrganizeTask(String title, String category, String dueDateLabel, {int priority = 1, DateTime? dueDate, String? dueTime}) {
    _p.addOrganizeTask(title, category, dueDateLabel, priority: priority, dueDate: dueDate, dueTime: dueTime);
  }

  @override
  List<Habit> get habits => _p.habits;
  @override
  void addHabit(Habit habit) => _p.addHabit(habit);
  @override
  void editHabit(String id, {required String title, required String category, required String frequency, required List<int> selectedDays}) {
    _p.editHabit(id, title: title, category: category, frequency: frequency, selectedDays: selectedDays);
  }

  @override
  void pauseHabit(String id) => _p.pauseHabit(id);
  @override
  void resumeHabit(String id) => _p.resumeHabit(id);
  @override
  void toggleHabit(String id) => _p.toggleHabit(id);
  @override
  Future<void> deleteHabit(String id) => _p.deleteHabit(id);

  @override
  List<StudySubject> get subjects => _p.subjects;
  @override
  List<StudyItem> get studyItems => _p.studyItems;
  @override
  List<StudyUnit> get studyUnits => _p.studyUnits;
  @override
  List<StudyTopic> get studyTopics => _p.studyTopics;
  @override
  void addSubject(StudySubject subject) => _p.addSubject(subject);
  @override
  Future<void> deleteSubject(String id) => _p.deleteSubject(id);
  @override
  void addStudyItem(StudyItem item) => _p.addStudyItem(item);
  @override
  void toggleStudyItem(String id) => _p.toggleStudyItem(id);
  @override
  void addStudyUnit(StudyUnit unit) => _p.addStudyUnit(unit);
  @override
  void toggleStudyTopic(String topicId) => _p.toggleStudyTopic(topicId);

  @override
  List<CalendarEvent> get calendarEvents => _p.calendarEvents;
  @override
  void addCalendarEvent(String title, String description, DateTime date, TimeOfDay startTime, TimeOfDay endTime, String location, String type) {
    _p.addCalendarEvent(title, description, date, startTime, endTime, location, type);
  }

  @override
  void toggleEventCompletion(String eventId) => _p.toggleEventCompletion(eventId);
  @override
  Future<void> deleteCalendarEvent(String eventId) => _p.deleteCalendarEvent(eventId);

  @override
  void recordFocusSession(int minutes) => _p.recordFocusSession(minutes);

  @override
  List<ExpenseTransaction> get expenses => _p.expenses;
  @override
  double get monthlyBudget => _p.monthlyBudget;
  @override
  double get availableBalance => _p.availableBalance;
  @override
  void addExpense(String title, String category, double amount, {bool isIncome = false, String paymentMethod = 'UPI'}) {
    _p.addExpense(title, category, amount, isIncome: isIncome, paymentMethod: paymentMethod);
  }

  @override
  void deleteExpense(String id) => _p.deleteExpense(id);
  @override
  Future<void> editMonthlyBudget(double amount) => _p.editMonthlyBudget(amount);

  @override
  List<JournalEntry> get journalEntries => _p.journalEntries;
  @override
  void addJournalEntry(JournalEntry entry) => _p.addJournalEntry(entry);
  @override
  void updateJournalEntry(JournalEntry entry) => _p.updateJournalEntry(entry);
  @override
  Future<void> deleteJournalEntry(String id) => _p.deleteJournalEntry(id);

  @override
  List<CareerRoadmapNode> get careerNodes => _p.careerNodes;
  @override
  void addCareerNode(CareerRoadmapNode node) => _p.addCareerNode(node);
  @override
  void toggleCareerNode(String id) => _p.toggleCareerNode(id);
  @override
  Future<void> deleteCareerNode(String id) => _p.deleteCareerNode(id);

  @override
  OverviewAnalyticsData calculateOverview(DateRangePeriod period) => AnalyticsService.calculateOverview(
        habits: _p.habits,
        subjects: _p.subjects,
        studyItems: _p.studyItems,
        tasks: _p.tasks,
        expenses: _p.expenses,
        monthlyBudget: _p.monthlyBudget,
        goals: _p.careerNodes,
        period: period,
      );

  @override
  HabitAnalyticsData calculateHabits(DateRangePeriod period) =>
      AnalyticsService.calculateHabits(habits: _p.habits, period: period);

  @override
  StudyAnalyticsData calculateStudies(DateRangePeriod period) => AnalyticsService.calculateStudies(
        subjects: _p.subjects,
        studyItems: _p.studyItems,
        tasks: _p.tasks,
        period: period,
      );

  @override
  ExpenseAnalyticsData calculateExpenses(DateRangePeriod period) => AnalyticsService.calculateExpenses(
        expenses: _p.expenses,
        monthlyBudget: _p.monthlyBudget,
        period: period,
      );

  @override
  GoalAnalyticsData calculateGoals(DateRangePeriod period) =>
      AnalyticsService.calculateGoals(roadmapNodes: _p.careerNodes);
}
