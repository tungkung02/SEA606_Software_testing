import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/feedback_service.dart';
import '../utils/app_theme.dart';

class FeedbackScreen extends StatefulWidget {
  final AuthService? authService;
  final FeedbackService? feedbackService;

  const FeedbackScreen({super.key, this.authService, this.feedbackService});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const _types = ['General Comment', 'Bug Report', 'Feature Request', 'Other'];

  late final _authService = widget.authService ?? AuthService();
  late final _feedbackService = widget.feedbackService ?? FeedbackService();

  final _formKey = GlobalKey<FormState>();
  final _messageCtrl = TextEditingController();
  String _selectedType = 'General Comment';
  bool _loading = false;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      final user = _authService.currentUser;
      await _feedbackService.submitFeedback(
        userId: user?.uid ?? 'anonymous',
        userEmail: user?.email ?? '',
        type: _selectedType,
        message: _messageCtrl.text,
      );
      if (mounted) {
        nav.pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Thank you for your feedback!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Send Feedback')),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  const Icon(Icons.feedback_outlined,
                      size: 48, color: AppTheme.primary),
                  const SizedBox(height: 12),
                  const Text('We\'d love to hear from you!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary)),
                  const SizedBox(height: 6),
                  const Text(
                      'Share your thoughts, report a bug, or suggest a feature.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 14)),
                  const SizedBox(height: 32),

                  // Type dropdown
                  DropdownButtonFormField<String>(
                    key: const Key('feedback_type_field'),
                    initialValue: _selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Feedback Type',
                      prefixIcon: Icon(Icons.category_outlined, size: 20),
                    ),
                    items: _types
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedType = v);
                    },
                    validator: (v) =>
                        v == null ? 'Please select a feedback type' : null,
                  ),
                  const SizedBox(height: 16),

                  // Message
                  TextFormField(
                    key: const Key('feedback_message_field'),
                    controller: _messageCtrl,
                    maxLines: 6,
                    minLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Your Message',
                      hintText: 'Write your feedback here...',
                      alignLabelWithHint: true,
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(bottom: 80),
                        child: Icon(Icons.message_outlined, size: 20),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Please enter your message';
                      }
                      if (v.trim().length < 10) {
                        return 'Message must be at least 10 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 28),

                  // Submit button
                  ElevatedButton(
                    key: const Key('submit_feedback_button'),
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('Submit Feedback'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
