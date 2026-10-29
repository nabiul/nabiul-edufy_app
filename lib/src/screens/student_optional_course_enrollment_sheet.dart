import 'package:flutter/material.dart';

import '../models/optional_courses.dart';
import '../services/api_client.dart';
import '../widgets/form_design.dart';

Future<bool> showStudentOptionalCourseEnrollment({
  required BuildContext context,
  required ApiClient apiClient,
  required String token,
  required int studentId,
  required String studentName,
  required Set<int> activeCourseIds,
}) async =>
    await showAppFormSheet<bool>(
      context: context,
      builder: (_) => _StudentOptionalCourseEnrollmentSheet(
        apiClient: apiClient,
        token: token,
        studentId: studentId,
        studentName: studentName,
        activeCourseIds: activeCourseIds,
      ),
    ) ??
    false;

class _StudentOptionalCourseEnrollmentSheet extends StatefulWidget {
  const _StudentOptionalCourseEnrollmentSheet({
    required this.apiClient,
    required this.token,
    required this.studentId,
    required this.studentName,
    required this.activeCourseIds,
  });

  final ApiClient apiClient;
  final String token;
  final int studentId;
  final String studentName;
  final Set<int> activeCourseIds;

  @override
  State<_StudentOptionalCourseEnrollmentSheet> createState() =>
      _StudentOptionalCourseEnrollmentSheetState();
}

class _StudentOptionalCourseEnrollmentSheetState
    extends State<_StudentOptionalCourseEnrollmentSheet> {
  bool _loadingCourses = true;
  bool _loadingOptions = false;
  bool _saving = false;
  String? _error;
  List<OptionalCourse> _courses = const [];
  List<CourseBatch> _batches = const [];
  List<CourseFeePlan> _plans = const [];
  int? _courseId;
  int? _batchId;
  int? _planId;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    try {
      final courses = await widget.apiClient.optionalCourses(widget.token);
      final available = courses
          .where(
            (course) =>
                course.status == 'active' &&
                !widget.activeCourseIds.contains(course.id),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _courses = available;
        _courseId = available.isEmpty ? null : available.first.id;
        _loadingCourses = false;
      });
      if (_courseId != null) await _loadCourseOptions(_courseId!);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadingCourses = false;
          _error = error.message;
        });
      }
    }
  }

  Future<void> _loadCourseOptions(int courseId) async {
    setState(() {
      _courseId = courseId;
      _batchId = null;
      _planId = null;
      _batches = const [];
      _plans = const [];
      _loadingOptions = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        widget.apiClient.optionalCourseBatches(widget.token, courseId),
        widget.apiClient.optionalCourseFeePlans(widget.token, courseId),
      ]);
      if (!mounted || _courseId != courseId) return;
      final batches = (results[0] as List<CourseBatch>)
          .where(
            (batch) =>
                batch.status == 'active' &&
                (batch.capacity == null ||
                    batch.enrollmentCount < batch.capacity!),
          )
          .toList();
      final plans = results[1] as List<CourseFeePlan>;
      setState(() {
        _batches = batches;
        _plans = plans;
        _batchId = batches.isEmpty ? null : batches.first.id;
        _planId = plans.isEmpty ? null : plans.first.id;
      });
    } on ApiException catch (error) {
      if (mounted && _courseId == courseId) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted && _courseId == courseId) {
        setState(() => _loadingOptions = false);
      }
    }
  }

  Future<void> _save() async {
    if (_courseId == null) {
      setState(() => _error = 'Select an optional course.');
      return;
    }
    if (_planId == null) {
      setState(
        () => _error = 'This course needs a fee plan before enrollment.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.apiClient.enrollStudentInCourse(
        widget.token,
        studentId: widget.studentId,
        courseId: _courseId!,
        batchId: _batchId,
        feePlanId: _planId,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'The student could not be enrolled.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: FormDialogHeader(
      title: 'Enroll in optional course',
      subtitle: widget.studentName,
      icon: Icons.person_add_alt_1_rounded,
    ),
    content: _loadingCourses
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_courses.isEmpty)
                  const _EnrollmentNotice(
                    icon: Icons.check_circle_outline_rounded,
                    message:
                        'No new active course is available for this student.',
                  )
                else ...[
                  DropdownButtonFormField<int>(
                    initialValue: _courseId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Optional course *',
                      prefixIcon: Icon(Icons.auto_stories_outlined),
                    ),
                    items: _courses
                        .map(
                          (course) => DropdownMenuItem(
                            value: course.id,
                            child: Text(
                              course.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _loadingOptions || _saving
                        ? null
                        : (value) {
                            if (value != null) _loadCourseOptions(value);
                          },
                  ),
                  const SizedBox(height: 12),
                  if (_loadingOptions)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    DropdownButtonFormField<int?>(
                      key: ValueKey('batch-$_courseId-$_batchId'),
                      initialValue: _batchId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Batch (optional)',
                        prefixIcon: Icon(Icons.groups_2_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('No batch'),
                        ),
                        ..._batches.map(
                          (batch) => DropdownMenuItem<int?>(
                            value: batch.id,
                            child: Text(
                              batch.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _batchId = value),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey('plan-$_courseId-$_planId'),
                      initialValue: _planId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Fee plan *',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      items: _plans
                          .map(
                            (plan) => DropdownMenuItem(
                              value: plan.id,
                              child: Text(
                                '${plan.feeType == 'one_time' ? 'One time' : 'Monthly'} — ৳${plan.amount.toStringAsFixed(2)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _planId = value),
                    ),
                    if (_plans.isEmpty) ...[
                      const SizedBox(height: 10),
                      const _EnrollmentNotice(
                        icon: Icons.info_outline_rounded,
                        message:
                            'Create a fee plan for this course before enrollment.',
                      ),
                    ],
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton.icon(
        onPressed:
            _saving || _loadingCourses || _loadingOptions || _courses.isEmpty
            ? null
            : _save,
        icon: _saving
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.check_rounded),
        label: Text(_saving ? 'Enrolling…' : 'Enroll'),
      ),
    ],
  );
}

class _EnrollmentNotice extends StatelessWidget {
  const _EnrollmentNotice({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F7FC),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFE1E7F0)),
    ),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xFF3D5AF1)),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ],
    ),
  );
}
