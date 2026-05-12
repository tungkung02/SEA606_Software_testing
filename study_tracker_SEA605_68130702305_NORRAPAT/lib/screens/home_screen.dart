import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models/study_session.dart';
import '../services/session_service.dart';
import '../services/local_storage_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';

class HomeScreen extends StatefulWidget {
  final AuthService? authService;
  final SessionService? sessionService;
  
  const HomeScreen({super.key, this.authService, this.sessionService});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _sessionService = widget.sessionService ?? SessionService();
  late final _authService = widget.authService ?? AuthService();
  late final Future<LocalStorageService> _storageFuture =
      LocalStorageService.create();
  int _dailyGoal = 60;
  int _navIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadGoal();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPendingDisplayName());
  }

  Future<void> _loadGoal() async {
    final s = await _storageFuture;
    if (mounted) setState(() => _dailyGoal = s.getDailyGoalMinutes());
  }

  Future<void> _checkPendingDisplayName() async {
    final s = await _storageFuture;
    final pending = s.getPendingDisplayName();
    if (pending.isEmpty || !mounted) return;
    await s.clearPendingDisplayName();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
            "Profile name wasn't saved — tap to update it in Profile."),
        action: SnackBarAction(
          label: 'Update',
          onPressed: () => Navigator.pushNamed(context, AppRoutes.profile),
        ),
      ),
    );
  }

  String get _uid => _authService.currentUser?.uid ?? '';
  String get _userName => _authService.currentUser?.displayName ?? 'Student';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _DashboardView(
        uid: _uid,
        userName: _userName,
        sessionService: _sessionService,
        dailyGoal: _dailyGoal,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        backgroundColor: AppTheme.surface,
        indicatorColor: AppTheme.primary.withValues(alpha:0.12),
        onDestinationSelected: (i) {
          if (i == 0) {
            setState(() => _navIndex = 0);
            return;
          }
          setState(() => _navIndex = i);
          final routes = [AppRoutes.sessions, AppRoutes.sharedResources, AppRoutes.profile];
          Navigator.pushNamed(context, routes[i - 1]).then((_) {
            if (mounted) setState(() => _navIndex = 0);
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppTheme.primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt, color: AppTheme.primary),
            label: 'Sessions',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people, color: AppTheme.primary),
            label: 'Community',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppTheme.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dashboard View  – now StatefulWidget to track selected calendar day
// ---------------------------------------------------------------------------
class _DashboardView extends StatefulWidget {
  final String uid;
  final String userName;
  final SessionService sessionService;
  final int dailyGoal;

  const _DashboardView({
    required this.uid,
    required this.userName,
    required this.sessionService,
    required this.dailyGoal,
  });

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  CalendarFormat _calendarFormat = CalendarFormat.month;

  @override
  Widget build(BuildContext context) {
    final today = DateFormat('EEEE, MMM d').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Tracker'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(today,
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13)),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<StudySession>>(
        // Stream ALL sessions so we can derive calendar markers + stats
        stream: widget.sessionService.getSessionsStream(widget.uid),
        builder: (context, snapshot) {
          final allSessions = snapshot.data ?? [];

          // ---------- derived data ----------
          final completedSessions =
              allSessions.where((s) => s.isCompleted).toList();

          // Today's completed
          final now = DateTime.now();
          final todayStart = DateTime(now.year, now.month, now.day);
          final todayCompleted = completedSessions
              .where((s) =>
                  s.date.isAfter(todayStart.subtract(const Duration(seconds: 1))) &&
                  s.date.isBefore(todayStart.add(const Duration(days: 1))))
              .toList();
          final todayMinutes =
              todayCompleted.fold<int>(0, (a, s) => a + s.durationMinutes);
          final todayProgress =
              (todayMinutes / widget.dailyGoal).clamp(0.0, 1.0);

          // All-time stats
          final totalHours =
              completedSessions.fold<int>(0, (a, s) => a + s.durationMinutes) /
                  60;
          final totalCompleted = completedSessions.length;

          // Streak – consecutive days ending today with ≥ 1 completed session
          final streak = SessionService.calcStreak(completedSessions);

          // All sessions per day — used for calendar markers and the selected-day list below.
          final Map<DateTime, List<StudySession>> daySessionsMap = {};
          for (final s in allSessions) {
            final key = DateTime(s.date.year, s.date.month, s.date.day);
            daySessionsMap.putIfAbsent(key, () => []).add(s);
          }

          // Sessions for selected day
          final selectedKey = DateTime(
              _selectedDay.year, _selectedDay.month, _selectedDay.day);
          final selectedDaySessions = daySessionsMap[selectedKey] ?? [];

          return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Greeting
                  Text(
                      'Hello, ${widget.userName.split(' ').first}! 👋',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary)),
                  const SizedBox(height: 4),
                  const Text("Let's see how you're doing today.",
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 14)),
                  const SizedBox(height: 24),

                  // Today progress card
                  _TodayCard(
                    totalMinutes: todayMinutes,
                    dailyGoal: widget.dailyGoal,
                    progress: todayProgress,
                    sessionCount: todayCompleted.length,
                  ),
                  const SizedBox(height: 16),

                  // Stats row
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          icon: Icons.access_time_filled,
                          iconColor: const Color(0xFF6C63FF),
                          label: 'Total Hours',
                          value: totalHours.toStringAsFixed(1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.check_circle,
                          iconColor: AppTheme.success,
                          label: 'Completed',
                          value: '$totalCompleted',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          icon: Icons.local_fire_department,
                          iconColor: const Color(0xFFFF6B6B),
                          label: 'Day Streak',
                          value: '$streak',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Log session button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const Key('add_session_button'),
                      onPressed: () => Navigator.pushNamed(
                          context, AppRoutes.addSession),
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('Log Study Session'),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Calendar
                  const Text('Study Calendar',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: TableCalendar<StudySession>(
                      firstDay: DateTime.utc(2024, 1, 1),
                      lastDay: DateTime.utc(2030, 12, 31),
                      focusedDay: _focusedDay,
                      calendarFormat: _calendarFormat,
                      selectedDayPredicate: (day) =>
                          isSameDay(_selectedDay, day),
                      onDaySelected: (selected, focused) {
                        setState(() {
                          _selectedDay = selected;
                          _focusedDay = focused;
                        });
                      },
                      onFormatChanged: (format) {
                        setState(() => _calendarFormat = format);
                      },
                      onPageChanged: (focused) {
                        _focusedDay = focused;
                      },
                      eventLoader: (day) {
                        final key =
                            DateTime(day.year, day.month, day.day);
                        return daySessionsMap[key] ?? [];
                      },
                      calendarBuilders: CalendarBuilders<StudySession>(
                        markerBuilder: (context, day, events) {
                          if (events.isEmpty) return const SizedBox.shrink();
                          final hasCompleted = events.any((s) => s.isCompleted);
                          return Container(
                            key: Key(hasCompleted
                                ? 'calendar_marker_green'
                                : 'calendar_marker_gray'),
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 0.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasCompleted
                                  ? AppTheme.success
                                  : AppTheme.sessionPending,
                            ),
                          );
                        },
                      ),
                      calendarStyle: CalendarStyle(
                        todayDecoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                        ),
                        selectedDecoration: const BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                        ),
                        outsideDaysVisible: false,
                      ),
                      headerStyle: HeaderStyle(
                        formatButtonVisible: true,
                        titleCentered: true,
                        formatButtonShowsNext: false,
                        formatButtonDecoration: BoxDecoration(
                          border: Border.all(color: AppTheme.divider),
                          borderRadius:
                              const BorderRadius.all(Radius.circular(8)),
                        ),
                        formatButtonTextStyle: TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                        titleTextStyle: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      daysOfWeekStyle: const DaysOfWeekStyle(
                        weekdayStyle: TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                        weekendStyle: TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Sessions for selected day
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isSameDay(_selectedDay, DateTime.now())
                            ? "Today's Sessions"
                            : 'Sessions on ${DateFormat('MMM d').format(_selectedDay)}',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pushNamed(
                            context, AppRoutes.sessions),
                        child: const Text('View all'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Center(child: CircularProgressIndicator())
                  else if (selectedDaySessions.isEmpty)
                    _EmptyState(
                      message: isSameDay(_selectedDay, DateTime.now())
                          ? 'No sessions today'
                          : 'No sessions on this day',
                      onAdd: isSameDay(_selectedDay, DateTime.now())
                          ? () => Navigator.pushNamed(context, AppRoutes.addSession)
                          : null,
                    )
                  else
                    Column(
                      children: selectedDaySessions
                          .map((s) => _SessionCard(
                                session: s,
                                onTap: () => Navigator.pushNamed(
                                    context, AppRoutes.sessionDetail,
                                    arguments: s),
                              ))
                          .toList(),
                    ),
                ],
              ),
          );
        },
      ),
    );
  }

}

// ---------------------------------------------------------------------------
// Today's progress card
// ---------------------------------------------------------------------------
class _TodayCard extends StatelessWidget {
  final int totalMinutes;
  final int dailyGoal;
  final double progress;
  final int sessionCount;

  const _TodayCard({
    required this.totalMinutes,
    required this.dailyGoal,
    required this.progress,
    required this.sessionCount,
  });

  @override
  Widget build(BuildContext context) {
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    final timeStr = h > 0 ? '${h}h ${m}m' : '${m}m';
    final goalH = dailyGoal ~/ 60;
    final goalM = dailyGoal % 60;
    final goalStr = goalH > 0
        ? (goalM > 0 ? '${goalH}h ${goalM}m' : '${goalH}h')
        : '${goalM}m';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Today's Progress",
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${(progress * 100).toInt()}%',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(timeStr,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold)),
          ),
          Text(
              'of $goalStr goal · $sessionCount session${sessionCount != 1 ? 's' : ''} completed',
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white24,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Stat card (Total Hours / Completed / Streak)
// ---------------------------------------------------------------------------
class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(height: 8),
          Text(value,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  color: AppTheme.textSecondary, fontSize: 11)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Session card (with completed indicator)
// ---------------------------------------------------------------------------
class _SessionCard extends StatelessWidget {
  final StudySession session;
  final VoidCallback onTap;

  const _SessionCard({required this.session, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: session.isCompleted
                        ? AppTheme.success.withValues(alpha: 0.1)
                        : AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(
                  session.isCompleted
                      ? Icons.check_circle
                      : Icons.book_outlined,
                  color: session.isCompleted
                      ? AppTheme.success
                      : AppTheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(session.subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppTheme.textPrimary)),
                    const SizedBox(height: 2),
                    Text(
                        DateFormat('MMM d · h:mm a')
                            .format(session.date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(session.formattedDuration,
                        style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12)),
                  ),
                  if (session.isCompleted) ...[
                    const SizedBox(height: 4),
                    const Text('✓ Done',
                        style: TextStyle(
                            color: AppTheme.success,
                            fontSize: 11,
                            fontWeight: FontWeight.w500)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------
class _EmptyState extends StatelessWidget {
  final String message;
  final VoidCallback? onAdd;
  const _EmptyState({this.message = 'No sessions yet', this.onAdd});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 32),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_outlined,
                size: 40,
                color: AppTheme.textSecondary.withValues(alpha: 0.4)),
            const SizedBox(height: 10),
            Text(message,
                style: const TextStyle(color: AppTheme.textSecondary)),
            if (onAdd != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('empty_state_add_button'),
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log Session'),
              ),
            ],
          ],
        ),
      );
}
