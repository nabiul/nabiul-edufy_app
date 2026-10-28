import 'package:flutter/material.dart';

import '../models/optional_courses.dart';
import '../services/api_client.dart';
import 'optional_course_details_screen.dart';

class OptionalCoursesScreen extends StatefulWidget {
  const OptionalCoursesScreen({
    required this.apiClient,
    required this.token,
    required this.canCreate,
    required this.canEdit,
    required this.canDelete,
    required this.canManageEnrollment,
    required this.canCollectFees,
    required this.canViewReport,
    super.key,
  });
  final ApiClient apiClient;
  final String token;
  final bool canCreate;
  final bool canEdit;
  final bool canDelete;
  final bool canManageEnrollment;
  final bool canCollectFees;
  final bool canViewReport;
  @override
  State<OptionalCoursesScreen> createState() => _OptionalCoursesScreenState();
}

class _OptionalCoursesScreenState extends State<OptionalCoursesScreen> {
  bool _loading = true;
  String? _error;
  List<OptionalCourse> _courses = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final courses = await widget.apiClient.optionalCourses(widget.token);
      if (mounted) setState(() => _courses = courses);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load courses.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createCourse([OptionalCourse? existing]) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: existing?.name);
    final description = TextEditingController(text: existing?.description);
    final duration = TextEditingController(
      text: existing?.durationMonths?.toString(),
    );
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          existing == null ? 'Add optional course' : 'Edit optional course',
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Course name'),
                  validator: (value) => value?.trim().isEmpty == true
                      ? 'Enter a course name'
                      : null,
                ),
                TextFormField(
                  controller: description,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 2,
                ),
                TextFormField(
                  controller: duration,
                  decoration: const InputDecoration(
                    labelText: 'Duration in months',
                  ),
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await widget.apiClient.saveOptionalCourse(
                  widget.token,
                  id: existing?.id,
                  name: name.text.trim(),
                  description: description.text.trim(),
                  durationMonths: int.tryParse(duration.text.trim()),
                  status: existing?.status ?? 'active',
                );
                if (context.mounted) Navigator.pop(context, true);
              } on ApiException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(error.message)));
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    duration.dispose();
    if (created == true) _load();
  }

  Future<void> _deleteCourse(OptionalCourse course) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete course?'),
            content: Text(
              'Delete ${course.name}? This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    try {
      await widget.apiClient.deleteOptionalCourse(widget.token, course.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Course deleted.')));
      }
      _load();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Optional courses',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
            ),
            if (widget.canCreate)
              FilledButton.icon(
                onPressed: _createCourse,
                icon: const Icon(Icons.add),
                label: const Text('Add course'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Manage courses students can take alongside their regular classes.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_error != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(_error!),
              trailing: TextButton(
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ),
          )
        else if (_courses.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: Text('No optional courses created yet.')),
            ),
          )
        else
          ..._courses.map(
            (course) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => OptionalCourseDetailsScreen(
                        apiClient: widget.apiClient,
                        token: widget.token,
                        course: course,
                        canCreate: widget.canCreate,
                        canEdit: widget.canEdit,
                        canDelete: widget.canDelete,
                        canManageEnrollment: widget.canManageEnrollment,
                        canCollectFees: widget.canCollectFees,
                        canViewReport: widget.canViewReport,
                      ),
                    ),
                  );
                  _load();
                },
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                leading: CircleAvatar(
                  child: Text(course.name.isEmpty ? '?' : course.name[0]),
                ),
                title: Text(
                  course.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${course.batchCount} batch(es) • '
                  '${course.enrollmentCount} enrolled'
                  '${course.durationMonths == null ? '' : ' • ${course.durationMonths} month(s)'}',
                ),
                trailing: widget.canEdit || widget.canDelete
                    ? PopupMenuButton<String>(
                        onSelected: (value) => value == 'edit'
                            ? _createCourse(course)
                            : _deleteCourse(course),
                        itemBuilder: (context) => [
                          if (widget.canEdit)
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit'),
                            ),
                          if (widget.canDelete)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                        ],
                      )
                    : null,
              ),
            ),
          ),
      ],
    ),
  );
}
