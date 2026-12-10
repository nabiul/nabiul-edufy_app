import 'package:flutter/material.dart';

import '../services/api_client.dart';

class ClassTestScreen extends StatefulWidget {
  const ClassTestScreen({
    required this.apiClient,
    required this.token,
    this.initialTest,
    super.key,
  });

  final ApiClient apiClient;
  final String token;
  final Map<String, dynamic>? initialTest;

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
  final _fullMarks = TextEditingController(text: '15');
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
      Map<String, dynamic>? selectedChoice;
      final initial = widget.initialTest;
      if (initial != null) {
        for (final raw in choices) {
          if (raw is Map<String, dynamic> &&
              raw['year_id'] == initial['year_id'] &&
              raw['level_id'] == initial['level_id'] &&
              raw['section_id'] == initial['section_id'] &&
              raw['subject_id'] == initial['subject_id']) {
            selectedChoice = raw;
            break;
          }
        }
      }
      if (mounted) {
        setState(() {
          _choices = choices;
          _choice = selectedChoice;
          _test = initial == null ? null : Map<String, dynamic>.from(initial);
        });
        if (selectedChoice != null) await _loadSheet();
      }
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
      _sheet = sheet;
      if (_test != null) {
        final selectedId = (_test!['id'] as num?)?.toInt();
        _test = null;
        for (final raw in (sheet['tests'] as List<dynamic>? ?? const [])) {
          if (raw is Map<String, dynamic> &&
              (raw['id'] as num?)?.toInt() == selectedId) {
            _test = raw;
            break;
          }
        }
      }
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

  void _clampMark(int id, String value) {
    final maximum = double.tryParse(_fullMarks.text.trim());
    final entered = double.tryParse(value.trim());
    if (maximum == null || entered == null || entered <= maximum) return;
    final text = maximum % 1 == 0
        ? maximum.toInt().toString()
        : maximum.toString();
    final controller = _marks[id];
    if (controller == null) return;
    controller.value = controller.value.copyWith(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange.empty,
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFD97706),
          duration: const Duration(milliseconds: 1600),
          content: Text('Marks cannot be more than $text.'),
        ),
      );
  }

  void _clampAllMarks() {
    for (final entry in _marks.entries) {
      _clampMark(entry.key, entry.value.text);
    }
  }

  Future<void> _pickTestDate() async {
    final initial = DateTime.tryParse(_date.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select class test date',
    );
    if (picked == null) return;
    String two(int value) => value.toString().padLeft(2, '0');
    _date.text = '${picked.year}-${two(picked.month)}-${two(picked.day)}';
  }

  List<Map<String, dynamic>> _availableTests() {
    final seen = <int>{};
    final result = <Map<String, dynamic>>[];
    for (final raw in (_sheet?['tests'] as List<dynamic>? ?? const [])) {
      if (raw is! Map<String, dynamic>) continue;
      final id = (raw['id'] as num?)?.toInt();
      if (id == null || seen.add(id)) result.add(raw);
    }
    return result;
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
          const SnackBar(
            backgroundColor: Color(0xFF168A4A),
            content: Text('Class test marks saved successfully.'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (mounted) Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFD32F2F),
            content: Text('$error'),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Class Test Marks'),
        actions: [
          IconButton(
            onPressed: _loadOptions,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading && _choices.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _choices.isEmpty
          ? Center(child: Text(_error!))
          : SafeArea(
              bottom: true,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF263AA8), Color(0xFF4F6CF7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.assignment_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Enter Class Test Marks',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Choose an assigned subject and record marks for your students.',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: DropdownButtonFormField<Map<String, dynamic>>(
                        value: _choice,
                        isExpanded: true,
                        itemHeight: null,
                        menuMaxHeight: 420,
                        dropdownColor: Colors.white,
                        borderRadius: BorderRadius.all(Radius.circular(18)),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        decoration: InputDecoration(
                          labelText: 'Select class and subject',
                          prefixIcon: const Icon(Icons.school_rounded),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E7F0),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFF4F6CF7),
                              width: 1.5,
                            ),
                          ),
                        ),
                        selectedItemBuilder: (context) => _choices.map((raw) {
                          final item = raw as Map<String, dynamic>;
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              item['label'] as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        }).toList(),
                        items: _choices.map((raw) {
                          final item = raw as Map<String, dynamic>;
                          return DropdownMenuItem(
                            value: item,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 4,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2, right: 10),
                                    child: Icon(
                                      Icons.school_outlined,
                                      size: 19,
                                      color: Color(0xFF4F6CF7),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      item['label'] as String,
                                      softWrap: true,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        height: 1.35,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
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
                    ),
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
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: DropdownButtonFormField<Map<String, dynamic>>(
                          value: _test,
                          isExpanded: true,
                          itemHeight: null,
                          menuMaxHeight: 420,
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(18)),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          decoration: InputDecoration(
                            labelText: 'Existing test (optional)',
                            prefixIcon: const Icon(Icons.history_rounded),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E7F0),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: Color(0xFF4F6CF7),
                                width: 1.5,
                              ),
                            ),
                          ),
                          selectedItemBuilder: (context) => [
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'New class test',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            ..._availableTests().map(
                              (item) => Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${item['test_type']} · ${item['name']}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          items: [
                            const DropdownMenuItem<Map<String, dynamic>>(
                              value: null,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 4,
                                ),
                                child: Text(
                                  'New class test',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                            ..._availableTests().map((item) {
                              return DropdownMenuItem(
                                value: item,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 4,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(
                                          top: 2,
                                          right: 10,
                                        ),
                                        child: Icon(
                                          Icons.assignment_outlined,
                                          size: 19,
                                          color: Color(0xFF4F6CF7),
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          '${item['test_type']} · ${item['name']}',
                                          softWrap: true,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            height: 1.35,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _test = value;
                              if (value != null) {
                                _name.text = '${value['name'] ?? ''}';
                                _date.text =
                                    '${value['test_date'] ?? _today()}';
                                _type = '${value['test_type'] ?? 'CT'}';
                                _fullMarks.text =
                                    '${value['full_marks'] ?? 20}';
                              } else {
                                _name.clear();
                                _date.text = _today();
                                _type = 'CT';
                                _fullMarks.text = '15';
                              }
                            });
                            _loadSheet();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _name,
                                    decoration: const InputDecoration(
                                      labelText: 'Class test name',
                                      prefixIcon: Icon(Icons.title_rounded),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 92,
                                  child: DropdownButtonFormField<String>(
                                    value: _type,
                                    decoration: const InputDecoration(
                                      labelText: 'Type',
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'CT',
                                        child: Text('CT'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'ST',
                                        child: Text('ST'),
                                      ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(() {
                                          _type = value;
                                          _fullMarks.text =
                                              value == 'ST' ? '5' : '15';
                                        });
                                        _clampAllMarks();
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _date,
                                    readOnly: true,
                                    onTap: _pickTestDate,
                                    decoration: const InputDecoration(
                                      labelText: 'Date (YYYY-MM-DD)',
                                      prefixIcon: Icon(
                                        Icons.calendar_today_rounded,
                                      ),
                                      suffixIcon: Icon(
                                        Icons.arrow_drop_down_rounded,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 100,
                                  child: TextField(
                                    controller: _fullMarks,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => _clampAllMarks(),
                                    decoration: const InputDecoration(
                                      labelText: 'Full marks',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Student marks',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${(_sheet!['students'] as List<dynamic>? ?? const []).length} students',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if ((_sheet!['students'] as List<dynamic>? ?? const [])
                        .isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'No active students found for this class and section.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ...((_sheet!['students'] as List<dynamic>? ?? const []).map(
                      (raw) {
                        final student = raw as Map<String, dynamic>;
                        final id = (student['id'] as num).toInt();
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 19,
                                  backgroundColor: const Color(0xFFEEF1FF),
                                  child: Text(
                                    '${student['roll_no'] ?? '-'}',
                                    style: const TextStyle(
                                      color: Color(0xFF3D5AF1),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${student['name'] ?? ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        student['registration_no']
                                                ?.toString() ??
                                            '',
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 72,
                                  child: TextField(
                                    controller: _marks[id],
                                    enabled: !_absent.contains(id),
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    onChanged: (value) => _clampMark(id, value),
                                    decoration: const InputDecoration(
                                      labelText: 'Marks',
                                      labelStyle: TextStyle(fontSize: 10),
                                      floatingLabelStyle: TextStyle(
                                        fontSize: 10,
                                      ),
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 8,
                                      ),
                                    ),
                                  ),
                                ),
                                Column(
                                  children: [
                                    const Text(
                                      'Absent',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Checkbox(
                                      value: _absent.contains(id),
                                      visualDensity: VisualDensity.compact,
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
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save_rounded),
                      label: Text(_saving ? 'Saving...' : 'Save marks'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
