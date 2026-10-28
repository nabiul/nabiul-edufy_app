import 'dart:async';

import 'package:flutter/material.dart';

import '../models/accounts.dart';
import '../models/optional_courses.dart';
import '../services/api_client.dart';
import '../utils/receipt_export.dart';

class OptionalCourseDetailsScreen extends StatefulWidget {
  const OptionalCourseDetailsScreen({
    required this.apiClient,
    required this.token,
    required this.course,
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
  final OptionalCourse course;
  final bool canCreate;
  final bool canEdit;
  final bool canDelete;
  final bool canManageEnrollment;
  final bool canCollectFees;
  final bool canViewReport;

  @override
  State<OptionalCourseDetailsScreen> createState() =>
      _OptionalCourseDetailsScreenState();
}

class _OptionalCourseDetailsScreenState
    extends State<OptionalCourseDetailsScreen> {
  bool _loading = true;
  String? _error;
  int _reportYear = DateTime.now().year;
  List<CourseBatch> _batches = const [];
  List<CourseFeePlan> _plans = const [];
  List<CourseEnrollment> _enrollments = const [];
  List<AccountData> _accounts = const [];
  CourseReport? _report;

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
      final requests = <Future<dynamic>>[
        widget.apiClient.optionalCourseBatches(widget.token, widget.course.id),
        widget.apiClient.optionalCourseFeePlans(widget.token, widget.course.id),
        widget.apiClient.courseEnrollments(
          widget.token,
          courseId: widget.course.id,
        ),
        widget.apiClient.accounts(widget.token),
      ];
      if (widget.canViewReport) {
        requests.add(
          widget.apiClient.courseReport(
            widget.token,
            courseId: widget.course.id,
            year: _reportYear,
          ),
        );
      }
      final values = await Future.wait<dynamic>(requests);
      if (!mounted) return;
      setState(() {
        _batches = values[0] as List<CourseBatch>;
        _plans = values[1] as List<CourseFeePlan>;
        _enrollments = values[2] as List<CourseEnrollment>;
        _accounts = values[3] as List<AccountData>;
        _report = widget.canViewReport ? values[4] as CourseReport : null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load course details.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeReportYear(int difference) async {
    if (!widget.canViewReport) return;
    final year = _reportYear + difference;
    setState(() => _reportYear = year);
    try {
      final report = await widget.apiClient.courseReport(
        widget.token,
        courseId: widget.course.id,
        year: year,
      );
      if (mounted && _reportYear == year) setState(() => _report = report);
    } on ApiException catch (error) {
      _message(error.message);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  Future<bool> _submit(Future<void> Function() request, String success) async {
    try {
      await request();
      _message(success);
      return true;
    } on ApiException catch (error) {
      _message(error.message);
    } catch (_) {
      _message('The request could not be completed.');
    }
    return false;
  }

  Future<void> _addBatch([CourseBatch? existing]) async {
    final name = TextEditingController(text: existing?.name);
    final schedule = TextEditingController(text: existing?.schedule);
    final room = TextEditingController(text: existing?.room);
    final capacity = TextEditingController(
      text: existing?.capacity?.toString(),
    );
    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'Add batch' : 'Edit batch'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(name, 'Batch name'),
              _field(schedule, 'Schedule'),
              _field(room, 'Room'),
              _field(capacity, 'Capacity', number: true),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) {
                _message('Enter a batch name.');
                return;
              }
              final ok = await _submit(
                () => widget.apiClient.saveOptionalCourseBatch(
                  widget.token,
                  courseId: widget.course.id,
                  name: name.text.trim(),
                  schedule: schedule.text.trim(),
                  room: room.text.trim(),
                  capacity: int.tryParse(capacity.text.trim()),
                  id: existing?.id,
                  status: existing?.status ?? 'active',
                ),
                existing == null ? 'Batch created.' : 'Batch updated.',
              );
              if (ok && dialogContext.mounted) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    schedule.dispose();
    room.dispose();
    capacity.dispose();
    if (changed == true) _load();
  }

  Future<void> _addPlan([CourseFeePlan? existing]) async {
    final amount = TextEditingController(
      text: existing?.amount.toStringAsFixed(2),
    );
    var type = existing?.feeType ?? 'monthly';
    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add fee plan' : 'Edit fee plan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Fee type'),
                items: const [
                  DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                  DropdownMenuItem(value: 'one_time', child: Text('One time')),
                ],
                onChanged: (value) =>
                    setDialogState(() => type = value ?? 'monthly'),
              ),
              const SizedBox(height: 12),
              _field(amount, 'Amount', decimal: true),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final value = double.tryParse(amount.text.trim());
                if (value == null || value < 0) {
                  _message('Enter a valid amount.');
                  return;
                }
                final ok = await _submit(
                  () => widget.apiClient.saveOptionalCourseFeePlan(
                    widget.token,
                    courseId: widget.course.id,
                    feeType: type,
                    amount: value,
                    id: existing?.id,
                  ),
                  existing == null ? 'Fee plan created.' : 'Fee plan updated.',
                );
                if (ok && dialogContext.mounted) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    if (changed == true) _load();
  }

  Future<void> _enroll([CourseBatch? initialBatch]) async {
    if (_plans.isEmpty) {
      _message('Create a fee plan before enrolling a student.');
      return;
    }
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _EnrollmentDialog(
        apiClient: widget.apiClient,
        token: widget.token,
        course: widget.course,
        batches: _batches,
        plans: _plans,
        initialBatch: initialBatch,
      ),
    );
    if (changed == true) {
      _message('Student enrolled successfully.');
      _load();
    }
  }

  Future<void> _collect([CourseEnrollment? enrollment]) async {
    final available = _enrollments
        .where((item) => item.status == 'active' && item.feePlan != null)
        .toList();
    if (available.isEmpty) {
      _message('No active enrollment with a fee plan was found.');
      return;
    }
    if (_accounts.isEmpty) {
      _message('Create an account before collecting fees.');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CourseFeeCollectionScreen(
          apiClient: widget.apiClient,
          token: widget.token,
          enrollments: available,
          accounts: _accounts,
          initialEnrollment: enrollment,
        ),
      ),
    );
    _load();
  }

  Future<void> _setEnrollmentStatus(
    CourseEnrollment enrollment,
    String status,
  ) async {
    final ok = await _submit(
      () => widget.apiClient.updateCourseEnrollment(
        widget.token,
        enrollment.id,
        status: status,
      ),
      'Enrollment updated.',
    );
    if (ok) _load();
  }

  Future<bool> _confirmDelete(String label) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Delete $label?'),
          content: const Text('This action cannot be undone.'),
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

  Future<void> _deleteBatch(CourseBatch batch) async {
    if (!await _confirmDelete('batch')) return;
    final ok = await _submit(
      () => widget.apiClient.deleteOptionalCourseBatch(
        widget.token,
        widget.course.id,
        batch.id,
      ),
      'Batch deleted.',
    );
    if (ok) _load();
  }

  Future<void> _deletePlan(CourseFeePlan plan) async {
    if (!await _confirmDelete('fee plan')) return;
    final ok = await _submit(
      () => widget.apiClient.deleteOptionalCourseFeePlan(
        widget.token,
        widget.course.id,
        plan.id,
      ),
      'Fee plan deleted.',
    );
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.course.name),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Setup'),
            Tab(text: 'Students'),
            Tab(text: 'Report'),
          ],
        ),
      ),
      body: _body(),
    ),
  );

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    return TabBarView(children: [_setupTab(), _studentsTab(), _reportTab()]);
  }

  Widget _setupTab() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _courseHeader(),
        const SizedBox(height: 16),
        if (widget.canCreate) ...[
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _addBatch,
                  icon: const Icon(Icons.group_work_outlined),
                  label: const Text('Add batch'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _addPlan,
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Add fee plan'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
        _heading('Fee plans', _plans.length),
        if (_plans.isEmpty)
          const _EmptyCard('No fee plan created.')
        else
          ..._plans.map(
            (plan) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.price_change_outlined),
                ),
                title: Text(_money(plan.amount)),
                subtitle: Text(_type(plan.feeType)),
                trailing: widget.canEdit || widget.canDelete
                    ? PopupMenuButton<String>(
                        onSelected: (value) => value == 'edit'
                            ? _addPlan(plan)
                            : _deletePlan(plan),
                        itemBuilder: (_) => [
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
        const SizedBox(height: 22),
        _heading('Batches', _batches.length),
        if (_batches.isEmpty)
          const _EmptyCard('No batch created.')
        else
          ..._batches.map(
            (batch) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.groups_2_outlined),
                ),
                title: Text(batch.name),
                subtitle: Text(
                  [
                    '${batch.enrollmentCount} student(s)',
                    if (batch.capacity != null) 'Capacity ${batch.capacity}',
                    if (batch.schedule?.isNotEmpty == true) batch.schedule!,
                    if (batch.room?.isNotEmpty == true) 'Room ${batch.room}',
                  ].join(' • '),
                ),
                trailing:
                    widget.canManageEnrollment ||
                        widget.canEdit ||
                        widget.canDelete
                    ? PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'enroll') _enroll(batch);
                          if (value == 'edit') _addBatch(batch);
                          if (value == 'delete') _deleteBatch(batch);
                        },
                        itemBuilder: (_) => [
                          if (widget.canManageEnrollment)
                            const PopupMenuItem(
                              value: 'enroll',
                              child: Text('Enroll student'),
                            ),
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

  Widget _studentsTab() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.canManageEnrollment || widget.canCollectFees) ...[
          Row(
            children: [
              if (widget.canManageEnrollment)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _enroll,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Enroll student'),
                  ),
                ),
              if (widget.canManageEnrollment && widget.canCollectFees)
                const SizedBox(width: 10),
              if (widget.canCollectFees)
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _collect,
                    icon: const Icon(Icons.point_of_sale_outlined),
                    label: const Text('Collect fee'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
        ],
        _heading('Enrollments', _enrollments.length),
        if (_enrollments.isEmpty)
          const _EmptyCard('No students enrolled.')
        else
          ..._enrollments.map(
            (item) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    item.studentName.isEmpty
                        ? '?'
                        : item.studentName[0].toUpperCase(),
                  ),
                ),
                title: Text(item.studentName),
                subtitle: Text(
                  [
                    if (item.registrationNo.isNotEmpty) item.registrationNo,
                    if (item.batchName?.isNotEmpty == true) item.batchName!,
                    if (item.feePlan != null)
                      '${_type(item.feePlan!.feeType)} ${_money(item.feePlan!.amount)}',
                    item.status,
                  ].join(' • '),
                ),
                trailing: widget.canManageEnrollment || widget.canCollectFees
                    ? PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'collect') _collect(item);
                          if (value.startsWith('status:')) {
                            _setEnrollmentStatus(item, value.substring(7));
                          }
                        },
                        itemBuilder: (_) => [
                          if (widget.canCollectFees &&
                              item.status == 'active' &&
                              item.feePlan != null)
                            const PopupMenuItem(
                              value: 'collect',
                              child: Text('Collect fee'),
                            ),
                          if (widget.canManageEnrollment) ...[
                            const PopupMenuItem(
                              value: 'status:active',
                              child: Text('Mark active'),
                            ),
                            const PopupMenuItem(
                              value: 'status:completed',
                              child: Text('Mark completed'),
                            ),
                            const PopupMenuItem(
                              value: 'status:cancelled',
                              child: Text('Cancel enrollment'),
                            ),
                          ],
                        ],
                      )
                    : null,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _reportTab() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!widget.canViewReport)
          const _EmptyCard(
            'You do not have permission to view Optional Course reports.',
          )
        else ...[
          Row(
            children: [
              IconButton(
                tooltip: 'Previous year',
                onPressed: () => _changeReportYear(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '$_reportYear collection & due',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Next year',
                onPressed: () => _changeReportYear(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_report != null) ...[
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.7,
              children: [
                _metric(
                  'Expected',
                  _money(_report!.expected),
                  Icons.event_note,
                ),
                _metric(
                  'Collected',
                  _money(_report!.collected),
                  Icons.check_circle_outline,
                ),
                _metric('Due', _money(_report!.due), Icons.pending_actions),
                _metric(
                  'Fee items',
                  _report!.invoiceCount.toString(),
                  Icons.receipt_long_outlined,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  _reportRow('Paid', _report!.paidCount),
                  const Divider(height: 1),
                  _reportRow('Partially paid', _report!.partialCount),
                  const Divider(height: 1),
                  _reportRow('Unpaid', _report!.unpaidCount),
                ],
              ),
            ),
          ],
        ],
      ],
    ),
  );

  Widget _courseHeader() => Card(
    color: Theme.of(context).colorScheme.primaryContainer,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Icon(
            Icons.auto_stories_rounded,
            size: 34,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.course.name,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (widget.course.description?.isNotEmpty == true)
                  Text(widget.course.description!),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _heading(String label, int count) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Text('$count'),
      ],
    ),
  );

  Widget _metric(String label, String value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );

  Widget _reportRow(String label, int value) => ListTile(
    title: Text(label),
    trailing: Text(
      '$value',
      style: const TextStyle(fontWeight: FontWeight.w800),
    ),
  );
}

class _EnrollmentDialog extends StatefulWidget {
  const _EnrollmentDialog({
    required this.apiClient,
    required this.token,
    required this.course,
    required this.batches,
    required this.plans,
    this.initialBatch,
  });

  final ApiClient apiClient;
  final String token;
  final OptionalCourse course;
  final List<CourseBatch> batches;
  final List<CourseFeePlan> plans;
  final CourseBatch? initialBatch;

  @override
  State<_EnrollmentDialog> createState() => _EnrollmentDialogState();
}

class _EnrollmentDialogState extends State<_EnrollmentDialog> {
  final _search = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  bool _saving = false;
  String? _error;
  List<CourseStudentSearchResult> _results = const [];
  CourseStudentSearchResult? _student;
  int? _batchId;
  int? _planId;

  @override
  void initState() {
    super.initState();
    _batchId = widget.initialBatch?.id;
    _planId = widget.plans.isEmpty ? null : widget.plans.first.id;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final results = await widget.apiClient.searchOptionalCourseStudents(
          widget.token,
          value,
        );
        if (mounted && _search.text == value) {
          setState(() {
            _results = results;
            _searching = false;
          });
        }
      } on ApiException catch (error) {
        if (mounted) {
          setState(() {
            _error = error.message;
            _searching = false;
          });
        }
      }
    });
  }

  Future<void> _save() async {
    if (_student == null) {
      setState(() => _error = 'Search and select a student.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.apiClient.enrollStudentInCourse(
        widget.token,
        studentId: _student!.id,
        courseId: widget.course.id,
        batchId: _batchId,
        feePlanId: _planId,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Enroll student'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _search,
              autofocus: true,
              onChanged: _onSearch,
              decoration: InputDecoration(
                labelText: 'Name, registration, phone or roll',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
            if (_student != null)
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(_student!.name),
                  subtitle: Text(
                    [
                      _student!.registrationNo,
                      if (_student!.academic.isNotEmpty) _student!.academic,
                    ].join(' • '),
                  ),
                ),
              )
            else if (_results.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _results.length,
                  itemBuilder: (_, index) {
                    final item = _results[index];
                    return ListTile(
                      dense: true,
                      title: Text(item.name),
                      subtitle: Text(
                        [
                          item.registrationNo,
                          if (item.academic.isNotEmpty) item.academic,
                          if (item.phone?.isNotEmpty == true) item.phone!,
                        ].join(' • '),
                      ),
                      onTap: () => setState(() {
                        _student = item;
                        _results = const [];
                      }),
                    );
                  },
                ),
              )
            else if (_search.text.length >= 2 && !_searching)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No matching student found.'),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _batchId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Batch (optional)'),
              items: widget.batches
                  .where((item) => item.status == 'active')
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _batchId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _planId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Fee plan'),
              items: widget.plans
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(
                        '${_type(item.feeType)} — ${_money(item.amount)}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _planId = value),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Enrolling…' : 'Enroll'),
      ),
    ],
  );
}

class _CourseFeeCollectionScreen extends StatefulWidget {
  const _CourseFeeCollectionScreen({
    required this.apiClient,
    required this.token,
    required this.enrollments,
    required this.accounts,
    this.initialEnrollment,
  });

  final ApiClient apiClient;
  final String token;
  final List<CourseEnrollment> enrollments;
  final List<AccountData> accounts;
  final CourseEnrollment? initialEnrollment;

  @override
  State<_CourseFeeCollectionScreen> createState() =>
      _CourseFeeCollectionScreenState();
}

class _CourseFeeCollectionScreenState
    extends State<_CourseFeeCollectionScreen> {
  final _note = TextEditingController();
  late int _enrollmentId;
  late int _accountId;
  int _year = DateTime.now().year;
  String _method = 'cash';
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<CourseFeeStatus> _fees = const [];
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _enrollmentId = widget.initialEnrollment?.id ?? widget.enrollments.first.id;
    _accountId = widget.accounts.first.id;
    _loadFees();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadFees() async {
    setState(() {
      _loading = true;
      _error = null;
      _selected.clear();
    });
    try {
      final result = await widget.apiClient.optionalCourseEnrollmentFees(
        widget.token,
        _enrollmentId,
        year: _year,
      );
      if (mounted) setState(() => _fees = result.fees);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _selectedTotal => _fees
      .where((item) => _selected.contains(item.period))
      .fold(0, (total, item) => total + item.due);

  Future<void> _collect() async {
    if (_selected.isEmpty) {
      _message('Select at least one due fee.');
      return;
    }
    setState(() => _saving = true);
    try {
      final receipt = await widget.apiClient.collectOptionalCourseFees(
        widget.token,
        enrollmentId: _enrollmentId,
        periods: _selected.toList(),
        accountId: _accountId,
        paymentMethod: _method,
        note: _note.text,
      );
      if (!mounted) return;
      await _showReceipt(receipt);
      await _loadFees();
    } on ApiException catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showReceipt(CourseCollectionReceipt receipt) async {
    final rows = <MapEntry<String, String?>>[
      MapEntry('Student', receipt.studentName),
      MapEntry('Registration', receipt.registrationNo),
      MapEntry('Course', receipt.courseName),
      MapEntry('Fee items', receipt.items.map((item) => item.label).join(', ')),
      MapEntry('Account', receipt.account),
      MapEntry('Method', _type(receipt.paymentMethod ?? '')),
      MapEntry('Paid at', receipt.paidAt),
    ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Optional course receipt',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(receipt.reference),
              const SizedBox(height: 12),
              ...rows.map(
                (row) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(row.key),
                  subtitle: Text(
                    row.value?.isNotEmpty == true ? row.value! : '-',
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Total'),
                trailing: Text(
                  _money(receipt.total),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => printReceiptPdf(
                        title: 'Optional course receipt',
                        reference: receipt.reference,
                        amount: _money(receipt.total),
                        rows: rows,
                      ),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('Print'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => shareReceiptPdf(
                        title: 'Optional course receipt',
                        reference: receipt.reference,
                        amount: _money(receipt.total),
                        rows: rows,
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Collect optional course fee')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<int>(
          initialValue: _enrollmentId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Student'),
          items: widget.enrollments
              .map(
                (item) => DropdownMenuItem(
                  value: item.id,
                  child: Text(
                    '${item.studentName} (${item.registrationNo})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            _enrollmentId = value;
            _loadFees();
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            IconButton(
              onPressed: () {
                _year--;
                _loadFees();
              },
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                'Fee status — $_year',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: () {
                _year++;
                _loadFees();
              },
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(36),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _EmptyCard(_error!)
        else if (_fees.isEmpty)
          const _EmptyCard('No fee applies for this year.')
        else ...[
          Card(
            child: Column(
              children: _fees.map((fee) {
                final selected = _selected.contains(fee.period);
                return CheckboxListTile(
                  value: selected,
                  enabled: fee.isDue,
                  onChanged: (value) => setState(() {
                    value == true
                        ? _selected.add(fee.period)
                        : _selected.remove(fee.period);
                  }),
                  title: Text(fee.label),
                  subtitle: Text(
                    fee.isDue
                        ? 'Due ${_money(fee.due)}'
                        : 'Paid ${_money(fee.paidAmount)}',
                  ),
                  secondary: _StatusChip(fee.status),
                );
              }).toList(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() {
                _selected
                  ..clear()
                  ..addAll(
                    _fees
                        .where((item) => item.isDue)
                        .map((item) => item.period),
                  );
              }),
              child: const Text('Select all due'),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: _accountId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Deposit account'),
            items: widget.accounts
                .map(
                  (item) => DropdownMenuItem(
                    value: item.id,
                    child: Text(item.bankName),
                  ),
                )
                .toList(),
            onChanged: (value) =>
                setState(() => _accountId = value ?? _accountId),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: const InputDecoration(labelText: 'Payment method'),
            items: const [
              DropdownMenuItem(value: 'cash', child: Text('Cash')),
              DropdownMenuItem(value: 'check', child: Text('Cheque')),
              DropdownMenuItem(
                value: 'online_banking',
                child: Text('Online banking'),
              ),
              DropdownMenuItem(
                value: 'mobile_banking',
                child: Text('Mobile banking'),
              ),
            ],
            onChanged: (value) => setState(() => _method = value ?? 'cash'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
            maxLines: 2,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving || _selected.isEmpty ? null : _collect,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.payments_outlined),
            label: Text(
              _saving ? 'Collecting…' : 'Collect ${_money(_selectedTotal)}',
            ),
          ),
        ],
      ],
    ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final String status;

  @override
  Widget build(BuildContext context) => Chip(
    visualDensity: VisualDensity.compact,
    label: Text(_type(status)),
    avatar: Icon(
      status == 'paid' ? Icons.check_circle_outline : Icons.schedule_outlined,
      size: 17,
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Center(child: Text(message, textAlign: TextAlign.center)),
    ),
  );
}

Widget _field(
  TextEditingController controller,
  String label, {
  bool number = false,
  bool decimal = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: controller,
    keyboardType: number || decimal
        ? TextInputType.numberWithOptions(decimal: decimal)
        : null,
    decoration: InputDecoration(labelText: label),
  ),
);

String _money(double value) => '৳${value.toStringAsFixed(2)}';

String _type(String value) => value
    .split('_')
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');
