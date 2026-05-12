import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/study_session.dart';
import '../services/session_service.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';

class SessionDetailScreen extends StatefulWidget {
  final StudySession session;
  final SessionService? sessionService;

  const SessionDetailScreen({
    super.key,
    required this.session,
    this.sessionService,
  });

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  late final SessionService _service =
      widget.sessionService ?? SessionService();
  bool _loading = false;

  Future<void> _toggleComplete(bool markComplete) async {
    setState(() => _loading = true);
    try {
      final updated = widget.session.copyWith(isCompleted: markComplete);
      await _service.updateSession(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(markComplete
              ? 'Session marked as completed!'
              : 'Session marked as incomplete.'),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update session: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Detail'),
        actions: [
          IconButton(
            key: const Key('edit_button'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.pushReplacementNamed(
                context, AppRoutes.addSession,
                arguments: widget.session),
          ),
          IconButton(
            key: const Key('delete_button'),
            icon: const Icon(Icons.delete_outline, color: AppTheme.error),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Delete Session'),
                  content: const Text(
                      'Are you sure you want to delete this session?'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel')),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete',
                          style: TextStyle(color: AppTheme.error)),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await _service.deleteSession(widget.session.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: constraints.maxWidth * 0.06,
            vertical: 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Header card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.book_outlined,
                      color: Colors.white70, size: 28),
                  const SizedBox(height: 10),
                  Text(widget.session.subject,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(widget.session.formattedDuration,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 15)),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _DetailRow(
                icon: Icons.calendar_today_outlined,
                label: 'Date',
                value: DateFormat('EEEE, MMMM d, yyyy')
                    .format(widget.session.date)),
            const Divider(height: 1),
            _DetailRow(
                icon: Icons.access_time_outlined,
                label: 'Time',
                value: DateFormat('h:mm a').format(widget.session.date)),
            const Divider(height: 1),
            _DetailRow(
                icon: Icons.timer_outlined,
                label: 'Duration',
                value: widget.session.formattedDuration),

            if (widget.session.notes.isNotEmpty) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: const [
                      Icon(Icons.notes_outlined,
                          size: 18, color: AppTheme.textSecondary),
                      SizedBox(width: 8),
                      Text('Notes',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 13)),
                    ]),
                    const SizedBox(height: 8),
                    Text(widget.session.notes,
                        style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 15,
                            height: 1.5)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),

            if (!widget.session.isCompleted)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const Key('complete_button'),
                  onPressed: _loading ? null : () => _toggleComplete(true),
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Mark as Completed'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.success,
                    minimumSize: const Size(double.infinity, 56),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('complete_button'),
                  onPressed: _loading ? null : () => _toggleComplete(false),
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppTheme.success))
                      : const Icon(Icons.undo, color: AppTheme.success),
                  label: const Text(
                    'Unmark as Completed',
                    style: TextStyle(
                      color: AppTheme.success,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 56),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: AppTheme.success),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    backgroundColor: AppTheme.success.withValues(alpha: 0.1),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Text(
                'Created ${DateFormat('MMM d, yyyy').format(widget.session.createdAt)}',
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 12)),
          ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppTheme.textSecondary),
            const SizedBox(width: 12),
            Flexible(
              child: Text(label,
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13)),
            ),
            const SizedBox(width: 12),
            Flexible(
              flex: 2,
              child: Text(value,
                  style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );
}
