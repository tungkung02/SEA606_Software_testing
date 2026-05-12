import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/local_storage_service.dart';
import '../services/user_profile_service.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';
import '../utils/app_utils.dart';

class RegisterScreen extends StatefulWidget {
  final AuthService? authService;
  final UserProfileService? userProfileService;
  const RegisterScreen({super.key, this.authService, this.userProfileService});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static const _genderOptions = ['Male', 'Female', 'Non-binary', 'Prefer not to say'];

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _studentIdCtrl = TextEditingController();
  final _gradeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  late final AuthService _authService = widget.authService ?? AuthService();
  late final UserProfileService _profileService =
      widget.userProfileService ?? UserProfileService();

  String? _selectedGender;
  bool _loading = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String? _error;
  int _passwordStrength = 0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _studentIdCtrl.dispose();
    _gradeCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  int _getPasswordStrength(String password) {
    if (password.isEmpty) return 0;
    int score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) score++;
    if (password.length < 6) return 1;
    if (score <= 2) return 1;
    if (score <= 3) return 2;
    if (score <= 4) return 3;
    return 4;
  }

  Widget _buildStrengthIndicator() {
    if (_passwordStrength == 0) return const SizedBox.shrink();
    const labels = ['', 'Weak', 'Fair', 'Strong', 'Very Strong'];
    const colors = [
      Colors.transparent,
      Color(0xFFDC3545),
      Color(0xFFFF8C00),
      Color(0xFF5CB85C),
      Color(0xFF28A745),
    ];
    final color = colors[_passwordStrength];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: List.generate(4, (i) => Expanded(
            child: Container(
              margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
              height: 4,
              decoration: BoxDecoration(
                color: i < _passwordStrength ? color : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          )),
        ),
        const SizedBox(height: 4),
        Text(labels[_passwordStrength],
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      final credential = await _authService.registerWithEmail(
        email: _emailCtrl.text,
        password: _passCtrl.text,
        displayName: _nameCtrl.text,
      );
      final uid = credential.user!.uid;
      final profile = UserProfile(
        uid: uid,
        displayName: _nameCtrl.text.trim(),
        studentId: _studentIdCtrl.text.trim(),
        gender: _selectedGender!,
        grade: _gradeCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
      );
      // Local storage is the reliable path — always succeeds on-device.
      final storage = await LocalStorageService.create();
      await Future.wait([
        storage.setStudentId(profile.studentId),
        storage.setGender(profile.gender),
        storage.setGrade(profile.grade),
      ]);
      await storage.setPendingDisplayName(_nameCtrl.text.trim());
      // Firestore sync is best-effort: a network failure must not block
      // registration, because the Firebase Auth account is already created.
      _profileService.saveProfile(profile).catchError((_) {});
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.onboarding, (_) => false);
      }
    } catch (e) {
      setState(() => _error = AppUtils.formatError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.symmetric(
              horizontal: constraints.maxWidth * 0.07,
              vertical: 24,
            ),
            child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Welcome!',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                      const SizedBox(height: 6),
                      const Text('Create your account to start tracking.',
                          style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.error.withValues(alpha: 0.3)),
                    ),
                    child: Text(_error!, style: const TextStyle(color: AppTheme.error, fontSize: 13)),
                  ),
                  const SizedBox(height: 16),
                ],

                TextFormField(
                  key: const Key('name_field'),
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.person_outline, size: 20)),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your name';
                    if (v.trim().length < 2) return 'Name must be at least 2 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                TextFormField(
                  key: const Key('student_id_field'),
                  controller: _studentIdCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Student ID',
                      hintText: 'e.g. 67199130004',
                      prefixIcon: Icon(Icons.badge_outlined, size: 20)),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your student ID';
                    if (!RegExp(r'^\d{11}$').hasMatch(v.trim())) return 'Student ID must be exactly 11 digits';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                DropdownButtonFormField<String>(
                  key: const Key('gender_field'),
                  initialValue: _selectedGender,
                  decoration: const InputDecoration(
                      labelText: 'Gender',
                      prefixIcon: Icon(Icons.wc_outlined, size: 20)),
                  items: _genderOptions
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedGender = v),
                  validator: (v) =>
                      v == null ? 'Please select your gender' : null,
                ),
                const SizedBox(height: 14),

                TextFormField(
                  key: const Key('grade_field'),
                  controller: _gradeCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Grade / Level',
                      hintText: 'e.g. Year 1, Master\'s Year 2',
                      prefixIcon: Icon(Icons.school_outlined, size: 20)),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your grade or level';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                TextFormField(
                  key: const Key('email_field'),
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined, size: 20)),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Please enter your email';
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) {
                      return 'Please enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                TextFormField(
                  key: const Key('password_field'),
                  controller: _passCtrl,
                  obscureText: _obscurePass,
                  onChanged: (v) => setState(() => _passwordStrength = _getPasswordStrength(v)),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                      onPressed: () => setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please enter a password';
                    if (v.length < 6) return 'Password must be at least 6 characters';
                    return null;
                  },
                ),
                _buildStrengthIndicator(),
                const SizedBox(height: 14),

                TextFormField(
                  key: const Key('confirm_password_field'),
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  decoration: InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                      onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please confirm your password';
                    if (v != _passCtrl.text) return 'Passwords do not match';
                    return null;
                  },
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  key: const Key('register_button'),
                  onPressed: _loading ? null : _register,
                  child: _loading
                      ? const SizedBox(height: 20, width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Create Account'),
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account? ',
                        style: TextStyle(color: AppTheme.textSecondary)),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Sign In'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }
}
