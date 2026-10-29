import 'dart:async';

import 'package:flutter/material.dart';

import '../models/accounts.dart';
import '../models/optional_courses.dart';
import '../services/api_client.dart';
import '../utils/receipt_export.dart';
import '../widgets/form_design.dart';

Future<void> showOptionalCourseFeeCollection({
  required BuildContext context,
  required ApiClient apiClient,
  required String token,
  required List<CourseEnrollment> enrollments,
  CourseEnrollment? initialEnrollment,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final available = enrollments
      .where((item) => item.status == 'active' && item.feePlan != null)
      .toList();
  if (available.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('No active enrollment with a fee plan was found.'),
      ),
    );
    return;
  }

  List<AccountData> accounts;
  try {
    accounts = await apiClient.accounts(token);
  } on ApiException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
    return;
  }
  if (!context.mounted) return;
  if (accounts.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Create an account before collecting fees.'),
      ),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .9,
      minChildSize: .6,
      maxChildSize: .96,
      builder: (context, scrollController) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: _CourseFeeCollectionScreen(
          apiClient: apiClient,
          token: token,
          enrollments: available,
          accounts: accounts,
          initialEnrollment: initialEnrollment,
          scrollController: scrollController,
        ),
      ),
    ),
  );
}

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
        _report = widget.canViewReport ? values[3] as CourseReport : null;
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
    var saving = false;
    String? batchError;
    final changed = await showAppFormSheet<bool>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => AppFormSheet(
          title: FormDialogHeader(
            title: existing == null ? 'Add batch' : 'Edit batch',
            subtitle: 'Configure the batch schedule, room and capacity.',
            icon: Icons.group_work_outlined,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(name, 'Batch name'),
                _field(schedule, 'Schedule'),
                _field(room, 'Room'),
                _field(capacity, 'Capacity', number: true),
                if (batchError != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      batchError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.pop(sheetContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final batchName = name.text.trim();
                      final capacityText = capacity.text.trim();
                      final capacityValue = capacityText.isEmpty
                          ? null
                          : int.tryParse(capacityText);
                      if (batchName.isEmpty) {
                        setSheetState(() => batchError = 'Enter a batch name.');
                        return;
                      }
                      if (capacityText.isNotEmpty &&
                          (capacityValue == null || capacityValue < 1)) {
                        setSheetState(
                          () => batchError =
                              'Capacity must be a positive whole number.',
                        );
                        return;
                      }
                      setSheetState(() {
                        saving = true;
                        batchError = null;
                      });
                      try {
                        await widget.apiClient.saveOptionalCourseBatch(
                          widget.token,
                          courseId: widget.course.id,
                          name: batchName,
                          schedule: schedule.text.trim(),
                          room: room.text.trim(),
                          capacity: capacityValue,
                          id: existing?.id,
                          status: existing?.status ?? 'active',
                        );
                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext, true);
                        }
                      } on ApiException catch (error) {
                        if (sheetContext.mounted) {
                          setSheetState(() {
                            saving = false;
                            batchError = error.message;
                          });
                        }
                      } catch (_) {
                        if (sheetContext.mounted) {
                          setSheetState(() {
                            saving = false;
                            batchError = 'The batch could not be saved.';
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    schedule.dispose();
    room.dispose();
    capacity.dispose();
    if (changed == true) {
      _message(existing == null ? 'Batch created.' : 'Batch updated.');
      _load();
    }
  }

  Future<void> _addPlan([CourseFeePlan? existing]) async {
    final amount = TextEditingController(
      text: existing?.amount.toStringAsFixed(2),
    );
    var type = existing?.feeType ?? 'monthly';
    final changed = await showAppFormSheet<bool>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => AppFormSheet(
          title: FormDialogHeader(
            title: existing == null ? 'Add fee plan' : 'Edit fee plan',
            subtitle: 'Choose monthly or one-time billing and set the amount.',
            icon: Icons.payments_outlined,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Fee type'),
                  items: const [
                    DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                    DropdownMenuItem(
                      value: 'one_time',
                      child: Text('One time'),
                    ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => type = value ?? 'monthly'),
                ),
                const SizedBox(height: 12),
                _field(amount, 'Amount', decimal: true),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(sheetContext, false),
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
                if (ok && sheetContext.mounted) {
                  Navigator.pop(sheetContext, true);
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
    final changed = await showAppFormSheet<bool>(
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
    await showOptionalCourseFeeCollection(
      context: context,
      apiClient: widget.apiClient,
      token: widget.token,
      enrollments: _enrollments,
      initialEnrollment: enrollment,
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
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.course.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: TabBar(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          dividerColor: Colors.transparent,
          labelColor: Theme.of(context).colorScheme.primary,
          unselectedLabelColor: const Color(0xFF667085),
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: const Color(0xFFEEF1FF),
            borderRadius: BorderRadius.circular(14),
          ),
          tabs: [
            const Tab(
              child: _DetailTabLabel(icon: Icons.tune_rounded, label: 'Setup'),
            ),
            const Tab(
              child: _DetailTabLabel(
                icon: Icons.groups_2_outlined,
                label: 'Students',
              ),
            ),
            const Tab(
              child: _DetailTabLabel(
                icon: Icons.insights_outlined,
                label: 'Report',
              ),
            ),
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
                          if (widget.canManageEnrollment &&
                              batch.status == 'active' &&
                              (batch.capacity == null ||
                                  batch.enrollmentCount < batch.capacity!))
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
        if (_enrollments.isNotEmpty) ...[
          _EnrollmentOverview(enrollments: _enrollments),
          const SizedBox(height: 22),
        ],
        _heading('Enrollments', _enrollments.length),
        if (_enrollments.isEmpty)
          const _EmptyCard('No students enrolled.')
        else
          ..._enrollments.map(
            (item) => _CourseEnrollmentCard(
              enrollment: item,
              canManage: widget.canManageEnrollment,
              canCollect: widget.canCollectFees,
              onCollect: () => _collect(item),
              onStatusChanged: (status) => _setEnrollmentStatus(item, status),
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

  Widget _courseHeader() => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF172C73), Color(0xFF4A67E8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [
        BoxShadow(
          color: Color(0x243D5AF1),
          blurRadius: 22,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          right: -25,
          top: -28,
          child: Icon(
            Icons.auto_stories_rounded,
            size: 150,
            color: Colors.white.withValues(alpha: .07),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.course.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (widget.course.description?.isNotEmpty == true) ...[
                          const SizedBox(height: 4),
                          Text(
                            widget.course.description!,
                            style: const TextStyle(
                              color: Color(0xFFDDE5FF),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CourseHeaderStat(
                    icon: Icons.groups_2_outlined,
                    value: '${_batches.length}',
                    label: 'Batches',
                  ),
                  _CourseHeaderStat(
                    icon: Icons.person_outline_rounded,
                    value: '${_enrollments.length}',
                    label: 'Students',
                  ),
                  _CourseHeaderStat(
                    icon: Icons.payments_outlined,
                    value: '${_plans.length}',
                    label: 'Plans',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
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

class _DetailTabLabel extends StatelessWidget {
  const _DetailTabLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 17),
      const SizedBox(width: 5),
      Flexible(
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    ],
  );
}

class _CourseHeaderStat extends StatelessWidget {
  const _CourseHeaderStat({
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
        Icon(icon, color: Colors.white, size: 17),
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

class _EnrollmentOverview extends StatelessWidget {
  const _EnrollmentOverview({required this.enrollments});

  final List<CourseEnrollment> enrollments;

  @override
  Widget build(BuildContext context) {
    final active = enrollments.where((item) => item.status == 'active').length;
    final completed = enrollments
        .where((item) => item.status == 'completed')
        .length;
    final cancelled = enrollments
        .where((item) => item.status == 'cancelled')
        .length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF4F6FF), Color(0xFFF9FAFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE4F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.people_alt_outlined,
                size: 19,
                color: Color(0xFF3D5AF1),
              ),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Student overview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _EnrollmentCount(
                label: 'Total',
                value: enrollments.length,
                color: const Color(0xFF3D5AF1),
              ),
              _EnrollmentCount(
                label: 'Active',
                value: active,
                color: const Color(0xFF087F5B),
              ),
              _EnrollmentCount(
                label: 'Completed',
                value: completed,
                color: const Color(0xFF3567E9),
              ),
              if (cancelled > 0)
                _EnrollmentCount(
                  label: 'Cancelled',
                  value: cancelled,
                  color: const Color(0xFFB54708),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EnrollmentCount extends StatelessWidget {
  const _EnrollmentCount({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$value  ',
            style: TextStyle(color: color, fontWeight: FontWeight.w900),
          ),
          TextSpan(
            text: label,
            style: const TextStyle(
              color: Color(0xFF667085),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class _CourseEnrollmentCard extends StatelessWidget {
  const _CourseEnrollmentCard({
    required this.enrollment,
    required this.canManage,
    required this.canCollect,
    required this.onCollect,
    required this.onStatusChanged,
  });

  final CourseEnrollment enrollment;
  final bool canManage;
  final bool canCollect;
  final VoidCallback onCollect;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final plan = enrollment.feePlan;
    final canCollectThis =
        canCollect && enrollment.status == 'active' && plan != null;
    final statusColor = switch (enrollment.status) {
      'active' => const Color(0xFF087F5B),
      'completed' => const Color(0xFF3567E9),
      _ => const Color(0xFFB54708),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3E9F2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x09172033),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3D5AF1), Color(0xFF7186F3)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text(
                    enrollment.studentName.isEmpty
                        ? '?'
                        : enrollment.studentName[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        enrollment.studentName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (enrollment.registrationNo.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          enrollment.registrationNo,
                          style: const TextStyle(
                            color: Color(0xFF667085),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _EnrollmentTag(
                            icon: Icons.circle,
                            label: _type(enrollment.status),
                            color: statusColor,
                          ),
                          if (enrollment.batchName?.isNotEmpty == true)
                            _EnrollmentTag(
                              icon: Icons.groups_2_outlined,
                              label: enrollment.batchName!,
                              color: const Color(0xFF3D5AF1),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (canManage)
                  PopupMenuButton<String>(
                    tooltip: 'Enrollment status',
                    onSelected: onStatusChanged,
                    itemBuilder: (_) => [
                      if (enrollment.status != 'active')
                        const PopupMenuItem(
                          value: 'active',
                          child: Text('Mark active'),
                        ),
                      if (enrollment.status != 'completed')
                        const PopupMenuItem(
                          value: 'completed',
                          child: Text('Mark completed'),
                        ),
                      if (enrollment.status != 'cancelled')
                        const PopupMenuItem(
                          value: 'cancelled',
                          child: Text('Cancel enrollment'),
                        ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 9),
            const Divider(),
            const SizedBox(height: 9),
            Row(
              children: [
                Icon(
                  plan == null
                      ? Icons.info_outline_rounded
                      : Icons.payments_outlined,
                  size: 18,
                  color: plan == null
                      ? const Color(0xFFB54708)
                      : const Color(0xFF087F5B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan == null
                            ? 'No fee plan assigned'
                            : '${_type(plan.feeType)} • ${_money(plan.amount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: plan == null
                              ? const Color(0xFFB54708)
                              : const Color(0xFF087F5B),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (enrollment.enrolledOn?.isNotEmpty == true)
                        Text(
                          'Enrolled ${enrollment.enrolledOn}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF667085),
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),
                if (canCollectThis) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onCollect,
                    icon: const Icon(Icons.point_of_sale_outlined, size: 16),
                    label: const Text('Collect'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EnrollmentTag extends StatelessWidget {
  const _EnrollmentTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: icon == Icons.circle ? 7 : 14, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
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
    final initialBatch = widget.initialBatch;
    _batchId =
        initialBatch?.status == 'active' &&
            (initialBatch?.capacity == null ||
                initialBatch!.enrollmentCount < initialBatch.capacity!)
        ? initialBatch!.id
        : null;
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
  Widget build(BuildContext context) => AppFormSheet(
    title: const FormDialogHeader(
      title: 'Enroll student',
      subtitle: 'Find a student, then select the batch and fee plan.',
      icon: Icons.person_add_alt_1_outlined,
    ),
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
    required this.scrollController,
    this.initialEnrollment,
  });

  final ApiClient apiClient;
  final String token;
  final List<CourseEnrollment> enrollments;
  final List<AccountData> accounts;
  final ScrollController scrollController;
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
      controller: widget.scrollController,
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
                    '${item.studentName} • ${item.courseName} (${item.registrationNo})',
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
