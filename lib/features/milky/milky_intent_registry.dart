import 'milky_models.dart';

/// Priority-ordered modular intent registry and entity extractor for Milky.
class MilkyIntentRegistry {
  static const int maxInputLength = 500;

  /// Sanitize raw user input by stripping control characters and enforcing length limits.
  static String sanitizeInput(String raw) {
    final withoutControl = raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), ' ');
    final condensed = withoutControl.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (condensed.length > maxInputLength) {
      return condensed.substring(0, maxInputLength).trim();
    }
    return condensed;
  }

  /// Normalize text for deterministic rule matching.
  static String normalize(String text) {
    var s = sanitizeInput(text).toLowerCase();
    s = s.replaceAll(RegExp(r'[!?,;.]'), ' ');
    s = s.replaceAll(
      RegExp(r'\b(hey milky|hi milky|milky|please|can you|could you|would you|kindly)\b'),
      ' ',
    );
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Priority-ordered registry (higher priority evaluated first).
  static final List<MilkyIntentDefinition> intents = [
    // Category C — Unsupported / External Requests (Priority 100)
    MilkyIntentDefinition(
      id: MilkyIntentId.unsupportedRequest,
      category: MilkyCategory.unsupported,
      priority: 100,
      triggerPatterns: [
        RegExp(r'\b(today.?s news|latest news|breaking news|show me.*news|headlines)\b'),
        RegExp(r'\b(youtube|play .*video|watch .*video)\b'),
        RegExp(r'\b(latest movies|movie showtimes|trending movies|search for .*movies)\b'),
        RegExp(r'\b(live weather|weather forecast|current weather|temperature outside)\b'),
        RegExp(r'\b(search the web|google search|browse internet|current internet|live stock|live score)\b'),
      ],
    ),

    // Category A — Navigation & Focus Centre (Priority 90)
    MilkyIntentDefinition(
      id: MilkyIntentId.focusAssistance,
      category: MilkyCategory.productivity,
      priority: 90,
      triggerPatterns: [
        RegExp(r'\b(open|start|launch|go to)\s+(the\s+)?focus(\s+centre|\s+center|\s+timer)?\b'),
        RegExp(r'\b(pomodoro|stopwatch|deep focus|focus session|focus timer)\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.openScreen,
      category: MilkyCategory.productivity,
      priority: 88,
      triggerPatterns: [
        RegExp(r'\b(open|go to|navigate to|take me to|launch)\s+(my\s+)?(to\s*do|tasks?|habits?|timetable|schedule|calendar|goals?|studies|subjects?|analytics|expenses?|notes?|journal|profile|plans?|pro)\b'),
      ],
      requiredSlots: ['screen'],
    ),

    // Category A — Daily Planning (Priority 85)
    MilkyIntentDefinition(
      id: MilkyIntentId.dailyPlanning,
      category: MilkyCategory.productivity,
      priority: 85,
      triggerPatterns: [
        RegExp(r'\b(help me plan my day|plan my day|organize my day|daily plan|what should i do now|what next)\b'),
      ],
    ),

    // Category A — Tasks (Priority 80)
    MilkyIntentDefinition(
      id: MilkyIntentId.deleteTask,
      category: MilkyCategory.productivity,
      priority: 82,
      requiresConfirmation: true,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(delete|remove|erase)\s+(a\s+|the\s+|my\s+)?task\b'),
        RegExp(r'\b(delete|remove)\s+.+\s+task\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.updateTask,
      category: MilkyCategory.productivity,
      priority: 81,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(mark|complete|finish|done with|check off)\s+.*task\b'),
        RegExp(r'\b(mark|complete|finish)\s+.+\s+(as\s+)?(done|completed?)\b'),
        RegExp(r'\bupdate\s+(a\s+|the\s+|my\s+)?task\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.createTask,
      category: MilkyCategory.productivity,
      priority: 80,
      requiresConfirmation: true,
      requiredSlots: ['title', 'dueDate'],
      triggerPatterns: [
        RegExp(r'\b(create|add|new|make|schedule)\s+(a\s+|an\s+)?(.+\s+)?task\b'),
        RegExp(r'\bremind me to\s+.+'),
        RegExp(r'\badd\s+.+\s+to my tasks?\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.showTasks,
      category: MilkyCategory.productivity,
      priority: 79,
      triggerPatterns: [
        RegExp(r'\b(show|list|view|get|check|what are)\s+(my\s+|today.?s\s+|all\s+|pending\s+)?tasks?\b'),
        RegExp(r'\btoday.?s tasks?\b'),
      ],
    ),

    // Category A — Habits (Priority 75)
    MilkyIntentDefinition(
      id: MilkyIntentId.updateHabit,
      category: MilkyCategory.productivity,
      priority: 76,
      requiredSlots: ['habitTitle'],
      triggerPatterns: [
        RegExp(r'\b(update|mark|complete|log|finish|check)\s+(my\s+)?.*habit\b'),
        RegExp(r'\bhabit\s+(progress|done|completed?)\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.showHabits,
      category: MilkyCategory.productivity,
      priority: 75,
      triggerPatterns: [
        RegExp(r'\b(show|list|view|check|what are)\s+(my\s+)?habits?\b'),
        RegExp(r'\bhabit\s+streak\b'),
      ],
    ),

    // Category A — Timetable, Goals & Progress (Priority 70)
    MilkyIntentDefinition(
      id: MilkyIntentId.showTimetable,
      category: MilkyCategory.productivity,
      priority: 72,
      triggerPatterns: [
        RegExp(r'\b(show|view|check|what is)\s+(my\s+)?(next\s+)?(timetable|schedule|calendar|events?|next class)\b'),
        RegExp(r'\bwhat is my next schedule\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.showGoals,
      category: MilkyCategory.productivity,
      priority: 71,
      triggerPatterns: [
        RegExp(r'\b(show|list|view|check|what are)\s+(my\s+)?goals?\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.showProgress,
      category: MilkyCategory.productivity,
      priority: 70,
      triggerPatterns: [
        RegExp(r'\b(show|view|check)\s+(my\s+)?(productivity\s+progress|study\s+progress|progress|analytics|summary|stats)\b'),
      ],
    ),

    // Category B — General Conversation & Knowledge (Priority 50)
    MilkyIntentDefinition(
      id: MilkyIntentId.greeting,
      category: MilkyCategory.general,
      priority: 55,
      triggerPatterns: [
        RegExp(r'^(hi|hello|hey|good morning|good afternoon|good evening|greetings)$'),
        RegExp(r'\b(hello milky|hi milky|hey milky)\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.generalHelp,
      category: MilkyCategory.general,
      priority: 54,
      triggerPatterns: [
        RegExp(r'\b(help|what can you do|commands|how do i use|guide)\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.smallTalk,
      category: MilkyCategory.general,
      priority: 52,
      triggerPatterns: [
        RegExp(r'\b(how are you|what is your name|who are you|who developed you|who created you|who made you|what is your age|how old are you)\b'),
        RegExp(r'\b(tell me a joke|joke|motivate me|motivation|quote|productivity tip|give me a tip)\b'),
        RegExp(r'\b(thank you|thanks|bye|goodbye|see you)\b'),
      ],
    ),
    MilkyIntentDefinition(
      id: MilkyIntentId.generalKnowledge,
      category: MilkyCategory.general,
      priority: 92,
      triggerPatterns: [
        RegExp(r'\b(what is|explain|define|tell me about)\s+(pomodoro|eisenhower|smart goals?|habit stacking|time blocking|spaced repetition)\b'),
      ],
    ),
  ];

  /// Match normalized text to highest-priority intent definition.
  static MilkyIntentId detectIntent(String normalized) {
    if (normalized.isEmpty) return MilkyIntentId.greeting;

    final sorted = [...intents]..sort((a, b) => b.priority.compareTo(a.priority));
    for (final def in sorted) {
      for (final pattern in def.triggerPatterns) {
        if (pattern.hasMatch(normalized)) {
          return def.id;
        }
      }
    }
    return MilkyIntentId.unknownIntent;
  }

  /// Extract task/habit title from natural variations.
  static String? extractTitle(String rawText) {
    final cleaned = sanitizeInput(rawText);
    final patterns = [
      RegExp(r'(?:called|named|titled)\s+["\x27]?([^"\x27]+?)["\x27]?$', caseSensitive: false),
      RegExp(r'remind me to\s+(.+?)(?:\s+(?:today|tomorrow|tonight|on\s+\w+))?$', caseSensitive: false),
      RegExp(r'(?:create|add|make)\s+(?:a\s+|an\s+|new\s+)?(.+?)\s+(?:study\s+)?task$', caseSensitive: false),
      RegExp(r'(?:create|add|new|make)\s+(?:a\s+|an\s+)?task\s+(?:to|for|about)?\s*(.+?)(?:\s+(?:today|tomorrow|tonight))?$', caseSensitive: false),
      RegExp(r'(?:update|mark|complete|log|finish|check)\s+(?:the\s+|my\s+)?(.+?)\s+habit(?:\s+(?:as\s+)?(?:done|completed?))?$', caseSensitive: false),
      RegExp(r'(?:mark|complete|finish|delete|remove)\s+(?:the\s+|my\s+)?(?:task|habit)\s+["\x27]?(.+?)["\x27]?(?:\s+(?:as\s+)?(?:done|completed?))?$', caseSensitive: false),
      RegExp(r'(?:mark|complete|finish|delete|remove)\s+["\x27]?(.+?)["\x27]?\s+(?:as\s+)?(?:done|completed?)$', caseSensitive: false),
    ];

    const stopWords = {'a', 'an', 'the', 'my', 'new', 'study', 'task', 'habit'};
    for (final p in patterns) {
      final m = p.firstMatch(cleaned);
      if (m != null && m.groupCount >= 1) {
        var candidate = (m.group(1) ?? '').trim();
        candidate = candidate.replaceAll(RegExp(r'^(a|an|the|my)\s+', caseSensitive: false), '').trim();
        if (candidate.isNotEmpty && !stopWords.contains(candidate.toLowerCase())) {
          if (cleaned.toLowerCase().contains('study task') && !candidate.toLowerCase().contains('study')) {
            candidate = 'Study $candidate';
          }
          return _capitalize(candidate);
        }
      }
    }
    return null;
  }

  /// Extract due date label (Today, Tomorrow, etc.).
  static String? extractDateLabel(String rawText) {
    final lower = rawText.toLowerCase();
    if (RegExp(r'\btoday\b|\btonight\b|\bnow\b').hasMatch(lower)) return 'Today';
    if (RegExp(r'\btomorrow\b').hasMatch(lower)) return 'Tomorrow';
    if (RegExp(r'\bnext week\b').hasMatch(lower)) return 'Next Week';
    if (RegExp(r'\bthis week\b').hasMatch(lower)) return 'This Week';
    final dayMatch = RegExp(r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b').firstMatch(lower);
    if (dayMatch != null) {
      return _capitalize(dayMatch.group(1)!);
    }
    return null;
  }

  /// Extract navigation target from OPEN_SCREEN requests.
  static MilkyNavigationTarget? extractScreenTarget(String normalized) {
    if (RegExp(r'\b(focus|pomodoro|stopwatch)\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.focusCentre;
    }
    if (RegExp(r'\b(to\s*do|tasks?)\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.todo;
    }
    if (RegExp(r'\bhabits?\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.habits;
    }
    if (RegExp(r'\b(timetable|schedule|calendar)\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.timetable;
    }
    if (RegExp(r'\bgoals?\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.goals;
    }
    if (RegExp(r'\b(studies|subjects?)\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.studies;
    }
    if (RegExp(r'\banalytics\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.analytics;
    }
    if (RegExp(r'\bexpenses?\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.expenses;
    }
    if (RegExp(r'\b(notes?|journal)\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.notes;
    }
    if (RegExp(r'\bprofile\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.profile;
    }
    if (RegExp(r'\b(plans?|pro)\b').hasMatch(normalized)) {
      return MilkyNavigationTarget.plans;
    }
    return null;
  }

  static bool isAffirmative(String normalized) {
    return RegExp(r'^(yes|yeah|yep|yup|confirm|proceed|ok|okay|sure|do it|create it|delete it)$').hasMatch(normalized);
  }

  static bool isNegative(String normalized) {
    return RegExp(r'^(no|nope|nah|cancel|stop|nevermind|never mind|abort|discard|don.?t)$').hasMatch(normalized);
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
