import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/local_storage_service.dart';
import '../services/user_profile_service.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';

class ProfileScreen extends StatefulWidget {
  final AuthService? authService;
  final UserProfileService? userProfileService;

  const ProfileScreen({super.key, this.authService, this.userProfileService});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _authService = widget.authService ?? AuthService();
  late final _profileService =
      widget.userProfileService ?? UserProfileService();
  LocalStorageService? _storage;

  int _dailyGoalMinutes = 60;
  String _studentId = '';
  String _gender = '';
  String _grade = '';
  String _displayName = '';
  bool _isLoading = false;

  static const _genderOptions = ['Male', 'Female', 'Non-binary', 'Prefer not to say'];

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final s = await LocalStorageService.create();
    if (!mounted) return;
    // Show local cache immediately for a snappy UI.
    setState(() {
      _storage = s;
      _dailyGoalMinutes = s.getDailyGoalMinutes();
      _studentId = s.getStudentId() ?? '';
      _gender = s.getGender() ?? '';
      _grade = s.getGrade() ?? '';
      _displayName = s.getDisplayName() ?? '';
    });

    // Fetch from Firestore and override local values if a synced profile exists.
    final uid = _authService.currentUser?.uid;
    if (uid == null) return;
    try {
      final remote = await _profileService.getProfile(uid);
      if (remote != null && mounted) {
        await Future.wait([
          s.setStudentId(remote.studentId),
          s.setGender(remote.gender),
          s.setGrade(remote.grade),
        ]);
        setState(() {
          _studentId = remote.studentId;
          _gender = remote.gender;
          _grade = remote.grade;
        });
        if (remote.displayName.isNotEmpty) {
          await s.setDisplayName(remote.displayName);
          if (mounted) setState(() => _displayName = remote.displayName);
        }
      }
    } catch (_) {
      // Firestore unavailable — local cache remains active.
    }
  }

  Future<void> _setGoal(int minutes) async {
    await _storage?.setDailyGoalMinutes(minutes);
    if (mounted) setState(() => _dailyGoalMinutes = minutes);
  }

  Future<void> _signOut() async {
    setState(() => _isLoading = true);
    try {
      await _authService.signOut();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Failed to sign out')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showGoalPicker() {
    final options = [30, 60, 90, 120, 180, 240];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Daily Study Goal',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: AppTheme.textPrimary)),
            ),
            ...options.map((mins) {
              final h = mins ~/ 60;
              final m = mins % 60;
              final label = h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';
              return ListTile(
                title: Text(label),
                trailing: mins == _dailyGoalMinutes
                    ? const Icon(Icons.check, color: AppTheme.primary)
                    : null,
                onTap: () {
                  _setGoal(mins);
                  Navigator.pop(ctx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog() {
    final user = _authService.currentUser;
    final nameCtrl = TextEditingController(
        text: _displayName.isNotEmpty ? _displayName : (user?.displayName ?? ''));
    final idCtrl = TextEditingController(text: _studentId);
    final gradeCtrl = TextEditingController(text: _grade);
    String? selectedGender = _gender.isEmpty ? null : _gender;
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final nav = Navigator.of(ctx);
          final messenger = ScaffoldMessenger.of(context);
          return GestureDetector(
            onTap: () => FocusScope.of(ctx).unfocus(),
            child: Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 20,
                bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppTheme.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const Text('Edit Profile',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary)),
                    const SizedBox(height: 20),

                    TextFormField(
                      key: const Key('edit_name_field'),
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person_outline, size: 20),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Please enter your name';
                        if (v.trim().length < 2) return 'Name must be at least 2 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      key: const Key('edit_student_id_field'),
                      controller: idCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Student ID',
                        hintText: 'e.g. 67199130004',
                        prefixIcon: Icon(Icons.badge_outlined, size: 20),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Please enter your student ID';
                        if (!RegExp(r'^\d{11}$').hasMatch(v.trim())) {
                          return 'Student ID must be exactly 11 digits';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      key: ValueKey('gender_${selectedGender ?? ''}'),
                      initialValue: selectedGender,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        prefixIcon: Icon(Icons.wc_outlined, size: 20),
                      ),
                      items: _genderOptions
                          .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                          .toList(),
                      onChanged: (v) => setSheetState(() => selectedGender = v),
                      validator: (v) =>
                          v == null ? 'Please select your gender' : null,
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      key: const Key('edit_grade_field'),
                      controller: gradeCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Grade / Level',
                        hintText: 'e.g. Year 1, Master\'s Year 2',
                        prefixIcon: Icon(Icons.school_outlined, size: 20),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Please enter your grade or level';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      initialValue: user?.email ?? '',
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined, size: 20),
                        suffixIcon: Tooltip(
                          message: 'Email cannot be changed here',
                          child: Icon(Icons.lock_outline, size: 18,
                              color: AppTheme.textSecondary),
                        ),
                      ),
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: saving ? null : () => nav.pop(),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: saving
                                ? null
                                : () async {
                                    if (!formKey.currentState!.validate()) return;
                                    setSheetState(() => saving = true);
                                    try {
                                      final uid = _authService.currentUser?.uid ?? '';
                                      final updatedProfile = UserProfile(
                                        uid: uid,
                                        displayName: nameCtrl.text.trim(),
                                        studentId: idCtrl.text.trim(),
                                        gender: selectedGender!,
                                        grade: gradeCtrl.text.trim(),
                                        email: user?.email ?? '',
                                      );
                                      // Step 1: local storage is the reliable path
                                      // — always save first (no network required).
                                      await Future.wait([
                                        _storage?.setDisplayName(nameCtrl.text.trim()) ?? Future.value(),
                                        _storage?.setStudentId(idCtrl.text.trim()) ?? Future.value(),
                                        _storage?.setGender(selectedGender!) ?? Future.value(),
                                        _storage?.setGrade(gradeCtrl.text.trim()) ?? Future.value(),
                                      ]);
                                      // Step 2: update UI and close dialog immediately.
                                      if (mounted) {
                                        setState(() {
                                          _displayName = nameCtrl.text.trim();
                                          _studentId = idCtrl.text.trim();
                                          _gender = selectedGender!;
                                          _grade = gradeCtrl.text.trim();
                                        });
                                        nav.pop();
                                      }
                                      // Step 3a: update display name in Firebase Auth
                                      // (requires network — must not block Firestore
                                      // sync if it fails).
                                      String? nameError;
                                      try {
                                        await _authService.updateDisplayName(nameCtrl.text.trim());
                                      } catch (e) {
                                        nameError = e.toString();
                                      }
                                      // Step 3b: Firestore sync after dialog closes.
                                      // Show distinct snackbar on success or failure.
                                      try {
                                        await _profileService.saveProfile(updatedProfile);
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(nameError ?? 'Profile updated'),
                                          ),
                                        );
                                      } catch (e) {
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text('Saved locally. Sync failed: $e'),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      messenger.showSnackBar(
                                        SnackBar(content: Text(e.toString())),
                                      );
                                      setSheetState(() => saving = false);
                                    }
                                  },
                            child: saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    final name = _displayName.isNotEmpty
        ? _displayName
        : (user?.displayName ?? 'Student');
    final email = user?.email ?? '';
    final h = _dailyGoalMinutes ~/ 60;
    final m = _dailyGoalMinutes % 60;
    final goalLabel = h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Profile header card ───────────────────────────────────────
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primary,
                    AppTheme.primary.withValues(alpha: 0.75),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                children: [
                  // Decorative circle
                  Positioned(
                    right: -20,
                    top: -20,
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'S',
                            style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 18,
                                    color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('edit_profile_button'),
                          icon: const Icon(Icons.edit_outlined, color: Colors.white),
                          tooltip: 'Edit profile',
                          onPressed: _showEditProfileDialog,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Profile details card ──────────────────────────────────────
            const Text(
              'Profile Details',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.5),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.divider),
              ),
              child: Column(
                children: [
                  _DetailRow(
                    key: const Key('detail_name'),
                    icon: Icons.person_outline,
                    label: 'Full Name',
                    value: name,
                  ),
                  _DetailDivider(),
                  _DetailRow(
                    key: const Key('detail_email'),
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: email,
                  ),
                  _DetailDivider(),
                  _DetailRow(
                    key: const Key('detail_student_id'),
                    icon: Icons.badge_outlined,
                    label: 'Student ID',
                    value: _studentId.isNotEmpty ? _studentId : null,
                  ),
                  _DetailDivider(),
                  _DetailRow(
                    key: const Key('detail_gender'),
                    icon: Icons.wc_outlined,
                    label: 'Gender',
                    value: _gender.isNotEmpty ? _gender : null,
                  ),
                  _DetailDivider(),
                  _DetailRow(
                    key: const Key('detail_grade'),
                    icon: Icons.school_outlined,
                    label: 'Grade / Level',
                    value: _grade.isNotEmpty ? _grade : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── Preferences ───────────────────────────────────────────────
            const Text('Preferences',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                    letterSpacing: 0.5)),
            const SizedBox(height: 8),

            Card(
              child: ListTile(
                key: const Key('daily_goal_tile'),
                leading: const Icon(Icons.flag_outlined, color: AppTheme.primary),
                title: const Text('Daily Study Goal'),
                subtitle: const Text('Stored locally on this device',
                    style: TextStyle(fontSize: 12)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(goalLabel,
                        style: const TextStyle(
                            color: AppTheme.primary, fontWeight: FontWeight.w600)),
                    const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                  ],
                ),
                onTap: _showGoalPicker,
              ),
            ),
            const SizedBox(height: 24),

            // ── Account ───────────────────────────────────────────────────
            const Text('Account',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                    letterSpacing: 0.5)),
            const SizedBox(height: 8),

            Card(
              child: ListTile(
                key: const Key('feedback_tile'),
                leading: const Icon(Icons.feedback_outlined, color: AppTheme.primary),
                title: const Text('Send Feedback'),
                subtitle: const Text('Report a bug or suggest a feature',
                    style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                onTap: () => Navigator.pushNamed(context, AppRoutes.feedback),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                key: const Key('sign_out_tile'),
                leading: const Icon(Icons.logout, color: AppTheme.error),
                title: const Text('Sign Out', style: TextStyle(color: AppTheme.error)),
                onTap: _isLoading ? null : _signOut,
                trailing: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
              ),
            ),

            const SizedBox(height: 32),
            const Center(
              child: Text('Study Tracker v1.0.0',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;

  const _DetailRow({super.key, required this.icon, required this.label, this.value});

  @override
  Widget build(BuildContext context) {
    final filled = value != null && value!.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: filled ? AppTheme.primary : AppTheme.textSecondary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.4)),
                const SizedBox(height: 2),
                Text(
                  filled ? value! : 'Not set',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: filled ? AppTheme.textPrimary : AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, indent: 50, endIndent: 0);
  }
}
