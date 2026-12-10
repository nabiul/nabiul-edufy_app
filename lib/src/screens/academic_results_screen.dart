// ignore_for_file: curly_braces_in_flow_control_structures, deprecated_member_use

import 'package:flutter/material.dart';

import '../services/api_client.dart';
import 'pdf_transcript_screen.dart';

class AcademicResultsScreen extends StatefulWidget {
  const AcademicResultsScreen({
    required this.apiClient,
    required this.token,
    required this.canEnterMarks,
    required this.canViewTranscript,
    required this.canUpdateMarks,
    this.transcriptMode = false,
    super.key,
  });
  final ApiClient apiClient;
  final String token;
  final bool canEnterMarks;
  final bool canViewTranscript;
  final bool canUpdateMarks;
  final bool transcriptMode;
  @override
  State<AcademicResultsScreen> createState() => _AcademicResultsScreenState();
}

class _AcademicResultsScreenState extends State<AcademicResultsScreen> {
  List<dynamic> _groups = const [];
  int? _groupIndex;
  Map<String, dynamic>? _exam;
  Map<String, dynamic>? _subject;
  Map<String, dynamic>? _marks;
  List<dynamic>? _transcript;
  bool _loading = true;
  String? _error;
  final Map<String, TextEditingController> _inputs = {};
  final _transcriptRollController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    for (final c in _inputs.values) c.dispose();
    _transcriptRollController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      _groups = await widget.apiClient.markOptions(widget.token);
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Map<String, dynamic>? get _group => _groupIndex == null
      ? null
      : _groups[_groupIndex!] as Map<String, dynamic>;
  List<dynamic> get _exams => (_group?['exams'] as List<dynamic>?) ?? const [];
  List<dynamic> get _subjects {
    final raw = _exam?['subjects'];
    if (raw is List<dynamic>) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      final ids = raw
          .split(',')
          .map((value) => int.tryParse(value.trim()))
          .whereType<int>()
          .toSet();
      return ((_group?['subjects'] as List<dynamic>?) ?? const [])
          .where((subject) => ids.contains((subject['id'] as num).toInt()))
          .toList();
    }
    return (_group?['subjects'] as List<dynamic>?) ?? const [];
  }

  Future<void> _loadMarks() async {
    final group = _group;
    final exam = _exam;
    final subject = _subject;
    if (group == null || exam == null || subject == null) return;
    try {
      final data = await widget.apiClient.marks(
        widget.token,
        yearId: (group['year']['id'] as num).toInt(),
        levelId: (group['level']['id'] as num).toInt(),
        sectionId: (group['section']['id'] as num).toInt(),
        examId: (exam['id'] as num).toInt(),
        subjectId: (subject['id'] as num).toInt(),
      );
      for (final controller in _inputs.values) {
        controller.dispose();
      }
      _inputs.clear();
      if (mounted) setState(() => _marks = data);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFFD32F2F),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              content: Text('$e'),
            ),
          );
      }
    }
  }

  Future<void> _save() async {
    final group = _group!;
    final exam = _exam!;
    final subject = _subject!;
    final values = <String, Map<String, dynamic>>{};
    for (final entry in _inputs.entries) {
      final parts = entry.key.split('|');
      if (parts.length != 2 || entry.value.text.trim().isEmpty) continue;
      final studentId = parts[0];
      final field = parts[1];
      values.putIfAbsent(studentId, () => {})[field] = double.tryParse(
        entry.value.text.trim(),
      );
    }
    try {
      await widget.apiClient.saveMarks(widget.token, {
        'year_id': group['year']['id'],
        'level_id': group['level']['id'],
        'section_id': group['section']['id'],
        'exam_id': exam['id'],
        'subject_id': subject['id'],
        'marks': values,
      });
      for (final controller in _inputs.values) {
        controller.dispose();
      }
      _inputs.clear();
      if (mounted) {
        setState(() {
          _groupIndex = null;
          _exam = null;
          _subject = null;
          _marks = null;
          _transcript = null;
        });
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Marks saved successfully.')),
          );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _loadTranscript() async {
    final group = _group;
    final exam = _exam;
    if (group == null || exam == null) return;
    final query = <String, dynamic>{
      'year_id': group['year']['id'],
      'level_id': group['level']['id'],
      'section_id': group['section']['id'],
      'exam_id': exam['id'],
    };
    final roll = _transcriptRollController.text.trim();
    if (roll.isNotEmpty) query['roll_no'] = roll;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfTranscriptScreen(token: widget.token, query: query),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Academic Results')),
      body: _error != null
          ? Center(child: Text(_error!))
          : SafeArea(
              bottom: true,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  DropdownButtonFormField<int>(
                    value: _groupIndex,
                    decoration: const InputDecoration(
                      labelText: 'Class / Section',
                    ),
                    items: [
                      for (var i = 0; i < _groups.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            '${_groups[i]['year']['name']} · ${_groups[i]['level']['name']} · ${_groups[i]['section']['name']}',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _groupIndex = v;
                      _exam = null;
                      _subject = null;
                      _marks = null;
                    }),
                  ),
                  if (_group != null)
                    DropdownButtonFormField<Map<String, dynamic>>(
                      value: _exam,
                      decoration: const InputDecoration(labelText: 'Exam'),
                      items: [
                        for (final e in _exams)
                          DropdownMenuItem(
                            value: e as Map<String, dynamic>,
                            child: Text(e['name'] as String),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _exam = v;
                        _subject = null;
                        _marks = null;
                        _transcript = null;
                      }),
                    ),
                  if (_exam != null && widget.transcriptMode)
                    Column(
                      children: [
                        TextField(
                          controller: _transcriptRollController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Roll (optional)',
                            hintText: 'Leave blank to show all students',
                            prefixIcon: Icon(Icons.filter_alt_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: _loadTranscript,
                          icon: const Icon(Icons.receipt_long),
                          label: const Text('View Transcript'),
                        ),
                      ],
                    ),
                  if (_exam != null && !widget.transcriptMode)
                    DropdownButtonFormField<Map<String, dynamic>>(
                      value: _subject,
                      decoration: const InputDecoration(labelText: 'Subject'),
                      items: [
                        for (final s in _subjects)
                          DropdownMenuItem(
                            value: s as Map<String, dynamic>,
                            child: Text(s['name'] as String),
                          ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _subject = v;
                          _marks = null;
                        });
                        _loadMarks();
                      },
                    ),
                  if (_marks != null && !widget.transcriptMode) ...[
                    const SizedBox(height: 18),
                    for (final student in _mapList(_marks!['students']))
                      _studentRow(student),
                    if (widget.canEnterMarks)
                      FilledButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.save),
                        label: const Text('Save Marks'),
                      ),
                  ],
                  if (_transcript != null) ...[
                    const SizedBox(height: 18),
                    for (final row in _mapList(_transcript))
                      _transcriptCard(row),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _transcriptCard(Map<String, dynamic> row) {
    final student = _asMap(row['student']);
    final cycle = _asMap(row['student_cycle']);
    final subjects = _mapList(row['subjects']);
    final total = row['total_marks'];
    final full = row['total_full_marks'];
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xff252525), width: 3),
        color: Colors.white,
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xff252525), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 82,
                  height: 82,
                  child: Image.asset(
                    'assets/branding/edusol-logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'EDUSOL',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: const Color(0xff1a237e),
                              letterSpacing: 1.2,
                            ),
                      ),
                      const Text(
                        'ACADEMIC PROGRESS REPORT',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xff388e3c),
                        ),
                      ),
                      Text(
                        '${cycle['year_name'] ?? ''} · ${cycle['level_name'] ?? ''} · ${cycle['section_name'] ?? ''}',
                        style: const TextStyle(
                          color: Color(0xffd84315),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 145, child: _gradingScale()),
              ],
            ),
            const Divider(),
            Container(
              padding: const EdgeInsets.all(10),
              color: const Color(0xfff8f9fa),
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _infoItem('NAME OF STUDENT', student['name_english']),
                  _infoItem('STUDENT ID', student['registration_no']),
                  _infoItem("FATHER'S NAME", student['father_name_english']),
                  _infoItem("MOTHER'S NAME", student['mother_name_english']),
                  _infoItem('CLASS', cycle['level_name']),
                  _infoItem('SECTION', cycle['section_name']),
                  _infoItem('ROLL', cycle['roll_no']),
                  _infoItem('GROUP', cycle['group'] ?? 'N/A'),
                  _infoItem('YEAR', cycle['year_name']),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(
                  Colors.blueGrey.shade50,
                ),
                columnSpacing: 14,
                columns: const [
                  DataColumn(label: Text('Subject')),
                  DataColumn(label: Text('Full')),
                  DataColumn(label: Text('Highest')),
                  DataColumn(label: Text('Written')),
                  DataColumn(label: Text('MCQ')),
                  DataColumn(label: Text('CA')),
                  DataColumn(label: Text('Practical')),
                  DataColumn(label: Text('Total')),
                  DataColumn(label: Text('Grade')),
                  DataColumn(label: Text('GP')),
                ],
                rows: subjects
                    .map(
                      (subject) => DataRow(
                        cells: [
                          DataCell(
                            SizedBox(
                              width: 150,
                              child: Text('${subject['subject_name'] ?? ''}'),
                            ),
                          ),
                          DataCell(Text('${subject['full_marks'] ?? ''}')),
                          DataCell(Text('${subject['highest_marks'] ?? '-'}')),
                          DataCell(Text('${subject['written'] ?? '-'}')),
                          DataCell(Text('${subject['mcq'] ?? '-'}')),
                          DataCell(Text('${subject['ca'] ?? '-'}')),
                          DataCell(Text('${subject['practical'] ?? '-'}')),
                          DataCell(Text('${subject['total'] ?? '-'}')),
                          DataCell(Text('${subject['letter_grade'] ?? '-'}')),
                          DataCell(Text('${subject['grade_point'] ?? '-'}')),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
            const Divider(),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black),
              ),
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _resultMetric('Total', '$total / $full'),
                  _resultMetric('GPA', '${row['gpa'] ?? '-'}'),
                  _resultMetric(
                    'GPA Without 4th',
                    '${row['gpa_without_fourth'] ?? '-'}',
                  ),
                  _resultMetric('Grade', '${row['letter_grade'] ?? '-'}'),
                  _resultMetric(
                    'Section Position',
                    '${row['section_position'] ?? '-'}',
                  ),
                  _resultMetric(
                    'Class Position',
                    '${row['class_position'] ?? '-'}',
                  ),
                  _resultMetric(
                    'Status',
                    (row['gpa'] ?? 0) > 0 ? 'PASSED' : 'FAILED',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultMetric(String label, String value) => Chip(
    label: Text('$label: $value'),
    backgroundColor: const Color(0xffeef3ff),
  );

  Widget _infoItem(String label, dynamic value) => SizedBox(
    width: 210,
    child: Text(
      '$label\n: ${value ?? 'N/A'}',
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );

  Widget _gradingScale() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      headingRowHeight: 28,
      dataRowMinHeight: 24,
      dataRowMaxHeight: 28,
      columnSpacing: 18,
      headingRowColor: const WidgetStatePropertyAll(Color(0xfff2f2f2)),
      columns: const [
        DataColumn(label: Text('RANGE')),
        DataColumn(label: Text('GRADE')),
        DataColumn(label: Text('GPA')),
      ],
      rows: const [
        DataRow(
          cells: [
            DataCell(Text('80-100')),
            DataCell(Text('A+')),
            DataCell(Text('5.0')),
          ],
        ),
        DataRow(
          cells: [
            DataCell(Text('70-79')),
            DataCell(Text('A')),
            DataCell(Text('4.0')),
          ],
        ),
        DataRow(
          cells: [
            DataCell(Text('60-69')),
            DataCell(Text('A-')),
            DataCell(Text('3.5')),
          ],
        ),
        DataRow(
          cells: [
            DataCell(Text('50-59')),
            DataCell(Text('B')),
            DataCell(Text('3.0')),
          ],
        ),
        DataRow(
          cells: [
            DataCell(Text('40-49')),
            DataCell(Text('C')),
            DataCell(Text('2.0')),
          ],
        ),
        DataRow(
          cells: [
            DataCell(Text('33-39')),
            DataCell(Text('D')),
            DataCell(Text('1.0')),
          ],
        ),
        DataRow(
          cells: [
            DataCell(Text('00-32')),
            DataCell(Text('F')),
            DataCell(Text('0.0')),
          ],
        ),
      ],
    ),
  );

  Widget _studentRow(Map<String, dynamic> student) {
    final id = '${student['id']}';
    final marks = _asMap(student['marks']);
    final components = _mapList(_marks?['components']).where((component) {
      final fullMarks = num.tryParse('${component['full_marks']}') ?? 0;
      return fullMarks > 0;
    }).toList();
    final fields = components.map((component) {
      final name = '${component['name']}';
      final maximum = num.tryParse('${component['full_marks']}') ?? 0;
      final maximumLabel = maximum % 1 == 0
          ? maximum.toInt().toString()
          : maximum.toString();
      final key = '$id|$name';
      return SizedBox(
        width: 100,
        child: TextField(
          controller: _inputs.putIfAbsent(
            key,
            () => TextEditingController(text: '${marks[name] ?? ''}'),
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (value) => _clampExamMark(key, value, maximum),
          decoration: InputDecoration(
            labelText: '${_componentLabel(name)} (Max $maximumLabel)',
            hintText: '0 - $maximumLabel',
            labelStyle: const TextStyle(fontSize: 10),
            floatingLabelStyle: const TextStyle(fontSize: 10),
            isDense: true,
          ),
        ),
      );
    }).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Roll ${student['roll_no']}  ·  ${student['name'] as String? ?? ''}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: fields),
            ],
          ),
        ),
      ),
    );
  }

  void _clampExamMark(String key, String value, num maximum) {
    final entered = double.tryParse(value.trim());
    if (entered == null || entered <= maximum) return;
    final limit = maximum % 1 == 0 ? maximum.toInt().toString() : '$maximum';
    final controller = _inputs[key];
    if (controller == null) return;
    controller.value = controller.value.copyWith(
      text: limit,
      selection: TextSelection.collapsed(offset: limit.length),
      composing: TextRange.empty,
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFD97706),
          duration: const Duration(milliseconds: 1600),
          content: Text('Marks cannot be more than $limit.'),
        ),
      );
  }

  String _componentLabel(dynamic name) {
    switch ('$name') {
      case 'written':
        return 'CQ / Written';
      case 'mcq':
        return 'MCQ';
      case 'practical':
        return 'Practical';
      case 'ca':
        return 'Viva / CA';
      default:
        return '$name';
    }
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) return value.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value.whereType<Map>().map(_asMap).toList();
  }
}
