import 'package:flutter/material.dart';

import '../services/api_client.dart';

class ClassTestScreen extends StatefulWidget {
  const ClassTestScreen({
    required this.apiClient,
    required this.token,
    super.key,
  });

  final ApiClient apiClient;
  final String token;

  @override
  State<ClassTestScreen> createState() => _ClassTestScreenState();
}

class _ClassTestScreenState extends State<ClassTestScreen> {
  List<dynamic> _choices = const [];
  Map<String, dynamic>? _choice;
  Map<String, dynamic>? _sheet;
  Map<String, dynamic>? _test;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  final _name = TextEditingController();
  final _date = TextEditingController(text: _today());
  final _fullMarks = TextEditingController(text: '20');
  String _type = 'CT';
  final Map<int, TextEditingController> _marks = {};
  final Set<int> _absent = {};

  static String _today() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _name.dispose();
    _date.dispose();
    _fullMarks.dispose();
    for (final controller in _marks.values) controller.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final choices = await widget.apiClient.classTestOptions(widget.token);
      if (mounted) setState(() => _choices = choices);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSheet() async {
    final choice = _choice;
    if (choice == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sheet = await widget.apiClient.classTestSheet(
        widget.token,
        yearId: (choice['year_id'] as num).toInt(),
        levelId: (choice['level_id'] as num).toInt(),
        sectionId: (choice['section_id'] as num).toInt(),
        subjectId: (choice['subject_id'] as num).toInt(),
        testId: _test == null ? null : (_test!['id'] as num).toInt(),
      );
      // Use the same teacher-scoped roster as the Academic student list. This
      // keeps Class Test and web student views consistent even if an older
      // deployment returns an empty class-test roster.
      final fallback = await widget.apiClient.academicStudents(
        widget.token,
        yearId: (choice['year_id'] as num).toInt(),
        levelId: (choice['level_id'] as num).toInt(),
        sectionId: (choice['section_id'] as num).toInt(),
      );
      if (fallback.isNotEmpty) {
        final existing = {
          for (final raw in (sheet['students'] as List<dynamic>? ?? const []))
            if (raw is Map<String, dynamic>)
              (raw['id'] as num).toInt(): raw['marks'],
        };
        sheet['students'] = fallback
            .map(
              (student) => {
                'id': student.id,
                'roll_no': student.rollNo,
                'registration_no': student.registrationNo,
                'name': student.name,
                'marks': existing[student.id] ?? <String, dynamic>{},
              },
            )
            .toList();
      }
      _sheet = sheet;
      _resetInputs((sheet['students'] as List<dynamic>? ?? const []));
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _resetInputs(List<dynamic> students) {
    for (final controller in _marks.values) controller.dispose();
    _marks.clear();
    _absent.clear();
    for (final raw in students) {
      final student = raw as Map<String, dynamic>;
      final id = (student['id'] as num).toInt();
      final existing = student['marks'];
      _marks[id] = TextEditingController(
        text: existing is Map && existing['marks'] != null
            ? '${existing['marks']}'
            : '',
      );
      if (existing is Map && existing['absent'] == true) _absent.add(id);
    }
  }

  Future<void> _save() async {
    if (_choice == null || _name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final entries = <String, dynamic>{};
    for (final entry in _marks.entries) {
      final value = entry.value.text.trim();
      if (value.isEmpty && !_absent.contains(entry.key)) continue;
      entries['${entry.key}'] = {
        if (value.isNotEmpty) 'marks': double.tryParse(value),
        'absent': _absent.contains(entry.key),
      };
    }
    final data = <String, dynamic>{
      if (_test != null) 'test_id': _test!['id'],
      'year_id': _choice!['year_id'],
      'level_id': _choice!['level_id'],
      'section_id': _choice!['section_id'],
      'subject_id': _choice!['subject_id'],
      'name': _name.text.trim(),
      'test_date': _date.text.trim(),
      'test_type': _type,
      'full_marks': double.tryParse(_fullMarks.text.trim()) ?? 20,
      'entries': entries,
    };
    try {
      await widget.apiClient.saveClassTest(widget.token, data);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Class test marks saved successfully.')),
        );
        await _loadSheet();
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Class Test Marks')),
      body: _loading && _choices.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _choices.isEmpty
          ? Center(child: Text(_error!))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Only your assigned subjects are shown.',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<Map<String, dynamic>>(
                  value: _choice,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Session · Class · Section · Subject',
                  ),
                  items: _choices.map((raw) {
                    final item = raw as Map<String, dynamic>;
                    return DropdownMenuItem(
                      value: item,
                      child: Text(
                        item['label'] as String,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _choice = value;
                      _sheet = null;
                      _test = null;
                    });
                    _loadSheet();
                  },
                ),
                if (_choice != null && _loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_choice != null && !_loading && _error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (_sheet != null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Map<String, dynamic>>(
                    value: _test,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Existing test (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<Map<String, dynamic>>(
                        value: null,
                        child: Text('New class test'),
                      ),
                      ...((_sheet!['tests'] as List<dynamic>? ?? const []).map((
                        raw,
                      ) {
                        final item = raw as Map<String, dynamic>;
                        return DropdownMenuItem(
                          value: item,
                          child: Text('${item['test_type']} · ${item['name']}'),
                        );
                      })),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _test = value;
                        if (value != null) {
                          _name.text = '${value['name'] ?? ''}';
                          _date.text = '${value['test_date'] ?? _today()}';
                          _type = '${value['test_type'] ?? 'CT'}';
                          _fullMarks.text = '${value['full_marks'] ?? 20}';
                        } else {
                          _name.clear();
                          _date.text = _today();
                          _type = 'CT';
                          _fullMarks.text = '20';
                        }
                      });
                      _loadSheet();
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                            labelText: 'Class test name',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 92,
                        child: DropdownButtonFormField<String>(
                          value: _type,
                          decoration: const InputDecoration(labelText: 'Type'),
                          items: const [
                            DropdownMenuItem(value: 'CT', child: Text('CT')),
                            DropdownMenuItem(value: 'ST', child: Text('ST')),
                          ],
                          onChanged: (value) {
                            if (value != null) setState(() => _type = value);
                          },
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _date,
                          decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: _fullMarks,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Full marks',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if ((_sheet!['students'] as List<dynamic>? ?? const [])
                      .isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        'No active students found for this class and section.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ...((_sheet!['students'] as List<dynamic>? ?? const []).map((
                    raw,
                  ) {
                    final student = raw as Map<String, dynamic>;
                    final id = (student['id'] as num).toInt();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${student['roll_no'] ?? '-'} · ${student['name'] ?? ''}',
                      ),
                      subtitle: Text(
                        student['registration_no']?.toString() ?? '',
                      ),
                      leading: SizedBox(
                        width: 70,
                        child: TextField(
                          controller: _marks[id],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Marks'),
                        ),
                      ),
                      trailing: Checkbox(
                        value: _absent.contains(id),
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _absent.add(id);
                              _marks[id]!.clear();
                            } else {
                              _absent.remove(id);
                            }
                          });
                        },
                      ),
                    );
                  })),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Saving...' : 'Save marks'),
                  ),
                ],
              ],
            ),
    );
  }
}
