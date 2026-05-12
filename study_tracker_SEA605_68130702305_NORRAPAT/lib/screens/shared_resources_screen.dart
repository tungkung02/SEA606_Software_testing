import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/shared_resource.dart';
import '../services/shared_resource_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';

class SharedResourcesScreen extends StatefulWidget {
  final AuthService? authService;
  final SharedResourceService? sharedResourceService;
  
  const SharedResourcesScreen({super.key, this.authService, this.sharedResourceService});

  @override
  State<SharedResourcesScreen> createState() => _SharedResourcesScreenState();
}

class _SharedResourcesScreenState extends State<SharedResourcesScreen> {
  late final _service = widget.sharedResourceService ?? SharedResourceService();
  late final _authService = widget.authService ?? AuthService();
  String get _uid => _authService.currentUser?.uid ?? '';
  String get _userName => _authService.currentUser?.displayName ?? 'Anonymous';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community Resources'),
        actions: [
          IconButton(
            key: const Key('add_resource_button'),
            icon: const Icon(Icons.add),
            onPressed: () => _showAddEditDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Info banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha:0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.primary.withValues(alpha:0.2)),
            ),
            child: Row(
              children: const [
                Icon(Icons.info_outline, size: 18, color: AppTheme.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Study tips and resources shared by all users. Contribute your own!',
                    style: TextStyle(color: AppTheme.primary, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Resources list
          Expanded(
            child: StreamBuilder<List<SharedResource>>(
              stream: _service.getResourcesStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error loading resources',
                        style: TextStyle(color: AppTheme.error)),
                  );
                }
                final resources = snapshot.data ?? [];
                if (resources.isEmpty) {
                  return _EmptyState(onAdd: () => _showAddEditDialog(context));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: resources.length,
                  itemBuilder: (_, i) => _ResourceCard(
                    resource: resources[i],
                    isOwner: resources[i].authorId == _uid,
                    onEdit: () => _showAddEditDialog(context, resource: resources[i]),
                    onDelete: () => _confirmDelete(resources[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showAddEditDialog(BuildContext context, {SharedResource? resource}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _ResourceForm(
        resource: resource,
        onSave: (title, content, subject) async {
          if (resource == null) {
            // CREATE
            final newResource = SharedResource(
              id: const Uuid().v4(),
              authorId: _uid,
              authorName: _userName,
              title: title,
              content: content,
              subject: subject,
              createdAt: DateTime.now(),
            );
            await _service.createResource(newResource);
          } else {
            // UPDATE
            final updated = resource.copyWith(
              title: title, content: content, subject: subject);
            await _service.updateResource(updated);
          }
          if (ctx.mounted) Navigator.pop(ctx);
        },
      ),
    );
  }

  Future<void> _confirmDelete(SharedResource resource) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Resource'),
        content: Text('Delete "${resource.title}"? This cannot be undone.'),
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
      await _service.deleteResource(resource.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Resource deleted')));
      }
    }
  }
}

// ── Resource Card ──────────────────────────────────────────────────────────────
class _ResourceCard extends StatelessWidget {
  final SharedResource resource;
  final bool isOwner;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ResourceCard({
    required this.resource,
    required this.isOwner,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha:0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(resource.subject,
                      style: const TextStyle(
                          color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
                const Spacer(),
                if (isOwner) ...[
                  InkWell(
                    key: const Key('edit_resource_button'),
                    onTap: onEdit,
                    child: const Icon(Icons.edit_outlined, size: 18, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    key: const Key('delete_resource_button'),
                    onTap: onDelete,
                    child: const Icon(Icons.delete_outline, size: 18, color: AppTheme.error),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(resource.title,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 15, color: AppTheme.textPrimary)),
            const SizedBox(height: 6),
            Text(resource.content,
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.5)),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 14, color: AppTheme.textSecondary),
                const SizedBox(width: 4),
                Text(resource.authorName,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                const Spacer(),
                Text(DateFormat('MMM d, yyyy').format(resource.createdAt),
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Add / Edit Form ────────────────────────────────────────────────────────────
class _ResourceForm extends StatefulWidget {
  final SharedResource? resource;
  final Future<void> Function(String title, String content, String subject) onSave;

  const _ResourceForm({this.resource, required this.onSave});

  @override
  State<_ResourceForm> createState() => _ResourceFormState();
}

class _ResourceFormState extends State<_ResourceForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  bool get _isEditing => widget.resource != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _titleCtrl.text = widget.resource!.title;
      _contentCtrl.text = widget.resource!.content;
      _subjectCtrl.text = widget.resource!.subject;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _subjectCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_isEditing ? 'Edit Resource' : 'Share a Resource',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
            const SizedBox(height: 4),
            const Text('Help your peers with a study tip or resource.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
            const SizedBox(height: 20),

            TextFormField(
              key: const Key('resource_title_field'),
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Title', prefixIcon: Icon(Icons.title, size: 20)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a title' : null,
            ),
            const SizedBox(height: 14),

            TextFormField(
              key: const Key('resource_subject_field'),
              controller: _subjectCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Subject', prefixIcon: Icon(Icons.book_outlined, size: 20)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a subject' : null,
            ),
            const SizedBox(height: 14),

            TextFormField(
              key: const Key('resource_content_field'),
              controller: _contentCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Content',
                hintText: 'Share your tip, link, or explanation...',
                alignLabelWithHint: true,
                prefixIcon: Padding(
                  padding: EdgeInsets.only(bottom: 60),
                  child: Icon(Icons.notes_outlined, size: 20),
                ),
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter content' : null,
            ),
            const SizedBox(height: 20),

            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.error.withValues(alpha: 0.3)),
                ),
                child: Text(_error!,
                    style: const TextStyle(color: AppTheme.error, fontSize: 13)),
              ),
              const SizedBox(height: 12),
            ],

            ElevatedButton(
              key: const Key('save_resource_button'),
              onPressed: _loading ? null : () async {
                if (!_formKey.currentState!.validate()) return;
                setState(() { _loading = true; _error = null; });
                try {
                  await widget.onSave(
                    _titleCtrl.text.trim(),
                    _contentCtrl.text.trim(),
                    _subjectCtrl.text.trim(),
                  );
                } catch (e) {
                  if (mounted) setState(() => _error = 'Failed to save: $e');
                } finally {
                  if (mounted) setState(() => _loading = false);
                }
              },
              child: _loading
                  ? const SizedBox(height: 20, width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_isEditing ? 'Save Changes' : 'Share Resource'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ── Empty State ────────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 48, color: AppTheme.textSecondary.withValues(alpha:0.3)),
            const SizedBox(height: 12),
            const Text('No resources yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
            const SizedBox(height: 6),
            const Text('Be the first to share a study tip!',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Share Resource'),
            ),
          ],
        ),
      );
}
