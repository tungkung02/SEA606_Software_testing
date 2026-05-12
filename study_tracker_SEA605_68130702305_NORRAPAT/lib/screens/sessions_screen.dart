import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/study_session.dart';
import '../services/session_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../utils/app_routes.dart';

class SessionsScreen extends StatefulWidget {
  final AuthService? authService;
  final SessionService? sessionService;
  
  const SessionsScreen({super.key, this.authService, this.sessionService});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  late final _service = widget.sessionService ?? SessionService();
  late final _authService = widget.authService ?? AuthService();
  String _filter = 'All';
  String get _uid => _authService.currentUser?.uid ?? '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Sessions'),
        actions: [
          IconButton(
            key: const Key('add_session_icon'),
            icon: const Icon(Icons.add),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.addSession),
          ),
        ],
      ),
      body: StreamBuilder<List<StudySession>>(
        stream: _service.getSessionsStream(_uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline, color: AppTheme.error, size: 40),
                    const SizedBox(height: 12),
                    const Text('Error loading sessions',
                        style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
            );
          }
          final all = snapshot.data ?? [];
          final subjects = ['All', ...{...all.map((s) => s.subject)}];
          final filtered = _filter == 'All' ? all : all.where((s) => s.subject == _filter).toList();

          return Column(
            children: [
              if (subjects.length > 1)
                SizedBox(
                  height: 52,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    itemCount: subjects.length,
                    itemBuilder: (_, i) {
                      final s = subjects[i];
                      final sel = s == _filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(s),
                          selected: sel,
                          onSelected: (_) => setState(() => _filter = s),
                          selectedColor: AppTheme.primary.withValues(alpha:0.15),
                          checkmarkColor: AppTheme.primary,
                          labelStyle: TextStyle(
                              color: sel ? AppTheme.primary : AppTheme.textSecondary, fontSize: 13),
                          side: BorderSide(color: sel ? AppTheme.primary : AppTheme.divider),
                        ),
                      );
                    },
                  ),
                ),
              Expanded(
                child: filtered.isEmpty
                    ? _buildEmpty()
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _SessionTile(
                          session: filtered[i],
                          onTap: () => Navigator.pushNamed(
                              context, AppRoutes.sessionDetail, arguments: filtered[i]),
                          onDelete: () => _confirmDelete(filtered[i]),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(StudySession session) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Session'),
        content: Text('Delete "${session.subject}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.deleteSession(session.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Session deleted')));
      }
    }
  }

  Widget _buildEmpty() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.book_outlined, size: 48, color: AppTheme.textSecondary.withValues(alpha:0.3)),
            const SizedBox(height: 12),
            const Text('No sessions yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
            const SizedBox(height: 16),
            SizedBox(
              width: 280,
              child: OutlinedButton.icon(
                key: const Key('empty_add_session_button'),
                onPressed: () => Navigator.pushNamed(context, AppRoutes.addSession),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add your first session'),
              ),
            ),
          ],
        ),
      );
}

class _SessionTile extends StatelessWidget {
  final StudySession session;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _SessionTile({required this.session, required this.onTap, required this.onDelete});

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
                width: 42, height: 42,
                decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha:0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.book_outlined, color: AppTheme.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(session.subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.textPrimary)),
                    const SizedBox(height: 2),
                    Text(DateFormat('MMM d, yyyy · h:mm a').format(session.date),
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    if (session.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(session.notes,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha:0.1),
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(session.formattedDuration,
                        style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                  const SizedBox(height: 4),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: AppTheme.textSecondary),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
