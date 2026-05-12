import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/study_session.dart';
import '../services/session_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';

class AddEditSessionScreen extends StatefulWidget {
  final StudySession? session;
  final SessionService? sessionService;
  final AuthService? authService;
  const AddEditSessionScreen({super.key, this.session, this.sessionService, this.authService});

  @override
  State<AddEditSessionScreen> createState() => _AddEditSessionScreenState();
}

class _AddEditSessionScreenState extends State<AddEditSessionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  late final SessionService _service = widget.sessionService ?? SessionService();
  late final AuthService _authService = widget.authService ?? AuthService();

  int _hours = 1;
  int _mins = 0;
  DateTime _date = DateTime.now();
  bool _loading = false;
  String? _error;

  bool get _isEditing => widget.session != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final s = widget.session!;
      _subjectCtrl.text = s.subject;
      _notesCtrl.text = s.notes;
      _hours = s.durationMinutes ~/ 60;
      _mins = s.durationMinutes % 60;
      _date = s.date;
    }
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_date),
      );
      if (time != null && mounted) {
        setState(() => _date = DateTime(picked.year, picked.month, picked.day, time.hour, time.minute));
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final total = _hours * 60 + _mins;
    if (total == 0) {
      setState(() => _error = 'Duration must be greater than 0.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final uid = _authService.currentUser?.uid ?? '';
      if (uid.isEmpty) throw Exception('Not logged in');
      
      if (_isEditing) {
        final updated = widget.session!.copyWith(
          subject: _subjectCtrl.text.trim(),
          durationMinutes: total,
          date: _date,
          notes: _notesCtrl.text.trim(),
        );
        await _service.updateSession(updated);
      } else {
        final newSession = StudySession(
          id: const Uuid().v4(),
          userId: uid,
          subject: _subjectCtrl.text.trim(),
          durationMinutes: total,
          date: _date,
          notes: _notesCtrl.text.trim(),
          createdAt: DateTime.now(),
        );
        await _service.createSession(newSession);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = 'Failed to save: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Session' : 'Log Session')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                  key: const Key('subject_field'),
                  controller: _subjectCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Subject',
                      hintText: 'e.g. Mathematics, Physics...',
                      prefixIcon: Icon(Icons.book_outlined, size: 20)),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a subject' : null,
                ),
                const SizedBox(height: 16),

                const Text('Duration', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _DurationPicker(label: 'Hours', value: _hours, max: 12,
                        onChanged: (v) => setState(() => _hours = v))),
                    const SizedBox(width: 12),
                    Expanded(child: _DurationPicker(label: 'Minutes', value: _mins, max: 55, step: 5,
                        onChanged: (v) => setState(() => _mins = v))),
                  ],
                ),
                const SizedBox(height: 16),

                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.divider),
                      borderRadius: BorderRadius.circular(10),
                      color: AppTheme.surface,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 20, color: AppTheme.textSecondary),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Date & Time', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                            Text(DateFormat('MMM d, yyyy · h:mm a').format(_date),
                                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14)),
                          ],
                        ),
                        const Spacer(),
                        const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  key: const Key('notes_field'),
                  controller: _notesCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'What did you study?',
                    alignLabelWithHint: true,
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(bottom: 60),
                      child: Icon(Icons.notes_outlined, size: 20),
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                ElevatedButton(
                  key: const Key('save_button'),
                  onPressed: _loading ? null : _save,
                  child: _loading
                      ? const SizedBox(height: 20, width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_isEditing ? 'Save Changes' : 'Log Session'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationPicker extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  const _DurationPicker({
    required this.label, required this.value, required this.max,
    this.step = 1, required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
          border: Border.all(color: AppTheme.divider),
          borderRadius: BorderRadius.circular(10),
          color: AppTheme.surface),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove, size: 20),
                onPressed: value >= step ? () => onChanged(value - step) : null,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
              const SizedBox(width: 8),
              Text(value.toString().padLeft(2, '0'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.add, size: 20),
                onPressed: value < max ? () => onChanged(value + step) : null,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
