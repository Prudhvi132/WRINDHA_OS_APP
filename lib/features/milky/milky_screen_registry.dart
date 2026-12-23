import 'package:flutter/material.dart';
import '../../config/subscription_config.dart';
import '../../screens/about_us_screen.dart';
import '../../screens/analytics_screen.dart';
import '../../screens/calendar_screen.dart';
import '../../screens/career_roadmap_screen.dart';
import '../../screens/expense_tracker_screen.dart';
import '../../screens/focus_timer_screen.dart';
import '../../screens/habit_tracker_screen.dart';
import '../../screens/milestones_screen.dart';
import '../../screens/notes_screen.dart';
import '../../screens/organize_matrix_screen.dart';
import '../../screens/payment_history_screen.dart';
import '../../screens/personal_growth_screen.dart';
import '../../screens/pricing_screen.dart';
import '../../screens/priority_matrix_screen.dart';
import '../../screens/pro_plans_screen.dart';
import '../../screens/profile_screen.dart';
import '../../screens/studies_screen.dart';
import '../../screens/terms_conditions_screen.dart';
import '../../screens/todo_screen.dart';
import 'milky_models.dart';

class MilkyScreenEntry {
  final MilkyNavigationTarget target;
  final String label;
  final AppFeature? requiredFeature;
  final WidgetBuilder builder;

  const MilkyScreenEntry({
    required this.target,
    required this.label,
    this.requiredFeature,
    required this.builder,
  });
}

/// Centralized screen registry so Milky can route to any WrindhaOS screen cleanly.
class MilkyScreenRegistry {
  static final Map<MilkyNavigationTarget, MilkyScreenEntry> entries = {
    MilkyNavigationTarget.focusCentre: MilkyScreenEntry(
      target: MilkyNavigationTarget.focusCentre,
      label: 'Focus Centre',
      requiredFeature: AppFeature.focusTimer,
      builder: (_) => const FocusTimerScreen(),
    ),
    MilkyNavigationTarget.todo: MilkyScreenEntry(
      target: MilkyNavigationTarget.todo,
      label: 'To-Do',
      builder: (_) => const TodoScreen(),
    ),
    MilkyNavigationTarget.priorityMatrix: MilkyScreenEntry(
      target: MilkyNavigationTarget.priorityMatrix,
      label: 'Priority Matrix',
      requiredFeature: AppFeature.priorityMatrix,
      builder: (_) => const PriorityMatrixScreen(),
    ),
    MilkyNavigationTarget.organizeMatrix: MilkyScreenEntry(
      target: MilkyNavigationTarget.organizeMatrix,
      label: 'Organize Matrix',
      requiredFeature: AppFeature.eisenhowerMatrix,
      builder: (_) => const OrganizeMatrixScreen(),
    ),
    MilkyNavigationTarget.habits: MilkyScreenEntry(
      target: MilkyNavigationTarget.habits,
      label: 'Habits',
      builder: (_) => const HabitTrackerScreen(),
    ),
    MilkyNavigationTarget.timetable: MilkyScreenEntry(
      target: MilkyNavigationTarget.timetable,
      label: 'Timetable',
      builder: (_) => const CalendarScreen(),
    ),
    MilkyNavigationTarget.goals: MilkyScreenEntry(
      target: MilkyNavigationTarget.goals,
      label: 'Personal Growth & Goals',
      requiredFeature: AppFeature.goals,
      builder: (_) => const PersonalGrowthScreen(),
    ),
    MilkyNavigationTarget.careerRoadmap: MilkyScreenEntry(
      target: MilkyNavigationTarget.careerRoadmap,
      label: 'Career Roadmap',
      requiredFeature: AppFeature.careerRoadmap,
      builder: (_) => const CareerRoadmapScreen(),
    ),
    MilkyNavigationTarget.milestones: MilkyScreenEntry(
      target: MilkyNavigationTarget.milestones,
      label: 'Milestones',
      requiredFeature: AppFeature.milestones,
      builder: (_) => const MilestonesScreen(),
    ),
    MilkyNavigationTarget.studies: MilkyScreenEntry(
      target: MilkyNavigationTarget.studies,
      label: 'Studies',
      builder: (_) => const StudiesScreen(),
    ),
    MilkyNavigationTarget.analytics: MilkyScreenEntry(
      target: MilkyNavigationTarget.analytics,
      label: 'Analytics',
      requiredFeature: AppFeature.analytics,
      builder: (_) => const AnalyticsScreen(),
    ),
    MilkyNavigationTarget.expenses: MilkyScreenEntry(
      target: MilkyNavigationTarget.expenses,
      label: 'Finance & Expenses',
      requiredFeature: AppFeature.expenseTracker,
      builder: (_) => const ExpenseTrackerScreen(),
    ),
    MilkyNavigationTarget.notes: MilkyScreenEntry(
      target: MilkyNavigationTarget.notes,
      label: 'Notes & Journal',
      requiredFeature: AppFeature.notes,
      builder: (_) => const NotesScreen(),
    ),
    MilkyNavigationTarget.profile: MilkyScreenEntry(
      target: MilkyNavigationTarget.profile,
      label: 'Profile & Settings',
      builder: (_) => const ProfileScreen(),
    ),
    MilkyNavigationTarget.plans: MilkyScreenEntry(
      target: MilkyNavigationTarget.plans,
      label: 'WrindhaOS Plans',
      builder: (_) => const ProPlansScreen(),
    ),
    MilkyNavigationTarget.pricing: MilkyScreenEntry(
      target: MilkyNavigationTarget.pricing,
      label: 'Pricing',
      builder: (_) => const PricingScreen(),
    ),
    MilkyNavigationTarget.paymentHistory: MilkyScreenEntry(
      target: MilkyNavigationTarget.paymentHistory,
      label: 'Payment History',
      builder: (_) => const PaymentHistoryScreen(),
    ),
    MilkyNavigationTarget.aboutUs: MilkyScreenEntry(
      target: MilkyNavigationTarget.aboutUs,
      label: 'About Us',
      builder: (_) => const AboutUsScreen(),
    ),
    MilkyNavigationTarget.terms: MilkyScreenEntry(
      target: MilkyNavigationTarget.terms,
      label: 'Terms & Conditions',
      builder: (_) => const TermsConditionsScreen(),
    ),
  };

  static MilkyScreenEntry? get(MilkyNavigationTarget target) => entries[target];
}
