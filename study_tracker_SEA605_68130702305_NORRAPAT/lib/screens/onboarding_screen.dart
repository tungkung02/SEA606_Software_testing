import 'package:flutter/material.dart';
import '../services/local_storage_service.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _selectedGoal = 60;
  bool _saving = false;

  static const _goalOptions = [30, 60, 90, 120, 180, 240];

  String _label(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    try {
      final storage = await LocalStorageService.create();
      await storage.setDailyGoalMinutes(_selectedGoal);
      await storage.setOnboardingDone(true);
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),

              const Icon(Icons.school_rounded, size: 72, color: AppTheme.primary),
              const SizedBox(height: 24),

              const Text(
                'Welcome to Study Tracker',
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              const Text(
                'Log your study sessions, track your progress, and stay consistent. '
                'Start by setting a daily goal.',
                style: TextStyle(fontSize: 15, color: AppTheme.textSecondary),
                textAlign: TextAlign.center,
              ),

              const Spacer(),

              const Text(
                'Daily Study Goal',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                    letterSpacing: 0.5),
              ),
              const SizedBox(height: 4),
              const Text(
                'How much time do you want to study each day?',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _goalOptions.map((mins) {
                  final selected = mins == _selectedGoal;
                  return ChoiceChip(
                    key: Key('goal_chip_$mins'),
                    label: Text(_label(mins)),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedGoal = mins),
                  );
                }).toList(),
              ),

              const Spacer(),

              FilledButton(
                key: const Key('get_started_button'),
                onPressed: _saving ? null : _finish,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Get Started'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
