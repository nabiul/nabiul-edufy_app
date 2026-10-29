import 'package:flutter/material.dart';

import '../models/optional_courses.dart';
import '../services/api_client.dart';
import '../widgets/form_design.dart';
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
    final created = await showAppFormSheet<bool>(
      context: context,
      builder: (sheetContext) => AppFormSheet(
        title: FormDialogHeader(
          title: existing == null
              ? 'Add optional course'
              : 'Edit optional course',
          subtitle: 'Set the course name, description and duration.',
          icon: Icons.auto_stories_rounded,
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
            onPressed: () => Navigator.pop(sheetContext, false),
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
                if (sheetContext.mounted) {
                  Navigator.pop(sheetContext, true);
                }
              } on ApiException catch (error) {
                if (sheetContext.mounted) {
                  ScaffoldMessenger.of(
                    sheetContext,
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

  Future<void> _openCourse(OptionalCourse course) async {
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
  }

  @override
  Widget build(BuildContext context) {
    final activeCourses = _courses
        .where((course) => course.status == 'active')
        .length;
    final totalEnrollments = _courses.fold<int>(
      0,
      (total, course) => total + course.enrollmentCount,
    );
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          _CourseOverviewHeader(
            courseCount: _courses.length,
            activeCount: activeCourses,
            enrollmentCount: totalEnrollments,
            canCreate: widget.canCreate,
            onCreate: _createCourse,
          ),
          const SizedBox(height: 24),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            _CourseStateCard(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load courses',
              message: _error!,
              actionLabel: 'Try again',
              onAction: _load,
            )
          else if (_courses.isEmpty)
            _CourseStateCard(
              icon: Icons.auto_stories_outlined,
              title: 'Your course catalogue is empty',
              message:
                  'Create the first optional course, then add batches and a fee plan.',
              actionLabel: widget.canCreate ? 'Add first course' : null,
              onAction: widget.canCreate ? _createCourse : null,
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Course catalogue',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF1FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_courses.length} total',
                    style: const TextStyle(
                      color: Color(0xFF3D5AF1),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._courses.map(
              (course) => _OptionalCourseCard(
                course: course,
                onTap: () => _openCourse(course),
                onEdit: widget.canEdit ? () => _createCourse(course) : null,
                onDelete: widget.canDelete ? () => _deleteCourse(course) : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CourseOverviewHeader extends StatelessWidget {
  const _CourseOverviewHeader({
    required this.courseCount,
    required this.activeCount,
    required this.enrollmentCount,
    required this.canCreate,
    required this.onCreate,
  });

  final int courseCount;
  final int activeCount;
  final int enrollmentCount;
  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF172C73), Color(0xFF4A67E8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(28),
      boxShadow: const [
        BoxShadow(
          color: Color(0x293D5AF1),
          blurRadius: 26,
          offset: Offset(0, 12),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          right: -30,
          top: -35,
          child: Icon(
            Icons.auto_stories_rounded,
            size: 175,
            color: Colors.white.withValues(alpha: .07),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.auto_stories_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Optional courses',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Skills beyond the regular classroom',
                          style: TextStyle(color: Color(0xFFDDE5FF)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _OverviewPill(
                    icon: Icons.library_books_outlined,
                    value: '$courseCount',
                    label: 'Courses',
                  ),
                  _OverviewPill(
                    icon: Icons.check_circle_outline_rounded,
                    value: '$activeCount',
                    label: 'Active',
                  ),
                  _OverviewPill(
                    icon: Icons.groups_2_outlined,
                    value: '$enrollmentCount',
                    label: 'Enrolled',
                  ),
                ],
              ),
              if (canCreate) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF294FBA),
                  ),
                  onPressed: onCreate,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add course'),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _OverviewPill extends StatelessWidget {
  const _OverviewPill({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: .1)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: Colors.white),
        const SizedBox(width: 7),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Color(0xFFDDE5FF))),
      ],
    ),
  );
}

class _OptionalCourseCard extends StatelessWidget {
  const _OptionalCourseCard({
    required this.course,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final OptionalCourse course;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final active = course.status == 'active';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE3E9F2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A172033),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3D5AF1), Color(0xFF7186F3)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Text(
                    course.name.isEmpty ? '?' : course.name[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              course.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? const Color(0xFFE8F7F1)
                                  : const Color(0xFFFFF2E5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              active ? 'Active' : 'Inactive',
                              style: TextStyle(
                                color: active
                                    ? const Color(0xFF087F5B)
                                    : const Color(0xFFB54708),
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (course.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 5),
                        Text(
                          course.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 11),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _CourseMeta(
                            icon: Icons.groups_2_outlined,
                            label: '${course.batchCount} batches',
                          ),
                          _CourseMeta(
                            icon: Icons.person_outline_rounded,
                            label: '${course.enrollmentCount} students',
                          ),
                          if (course.durationMonths != null)
                            _CourseMeta(
                              icon: Icons.schedule_rounded,
                              label: '${course.durationMonths} months',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (onEdit != null || onDelete != null)
                  PopupMenuButton<String>(
                    tooltip: 'Course actions',
                    onSelected: (value) =>
                        value == 'edit' ? onEdit?.call() : onDelete?.call(),
                    itemBuilder: (_) => [
                      if (onEdit != null)
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                    ],
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF98A2B3),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CourseMeta extends StatelessWidget {
  const _CourseMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: const Color(0xFF667085)),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF667085),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class _CourseStateCard extends StatelessWidget {
  const _CourseStateCard({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFE3E9F2)),
    ),
    child: Column(
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: const Color(0xFFEEF1FF),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Icon(icon, color: const Color(0xFF3D5AF1), size: 28),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF667085), height: 1.4),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}
