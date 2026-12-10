import 'package:flutter/material.dart';

import '../services/api_client.dart';
import 'class_test_screen.dart';

class ClassTestIndexScreen extends StatefulWidget {
  const ClassTestIndexScreen({
    required this.apiClient,
    required this.token,
    this.initialClassName,
    this.initialSubjectName,
    super.key,
  });

  final ApiClient apiClient;
  final String token;
  final String? initialClassName;
  final String? initialSubjectName;

  @override
  State<ClassTestIndexScreen> createState() => _ClassTestIndexScreenState();
}

class _ClassTestIndexScreenState extends State<ClassTestIndexScreen> {
  List<dynamic> _tests = const [];
  bool _loading = true;
  String? _error;
  final _search = TextEditingController();
  String _type = '';
  String _className = '';
  String _sectionName = '';
  String _subjectName = '';

  List<Map<String, dynamic>> get _filteredTests {
    final query = _search.text.trim().toLowerCase();
    return _tests.whereType<Map<String, dynamic>>().where((test) {
      final matchesQuery =
          query.isEmpty ||
          '${test['name'] ?? ''} ${test['section_name'] ?? ''}'
              .toLowerCase()
              .contains(query);
      final matchesType = _type.isEmpty || '${test['test_type']}' == _type;
      final matchesClass =
          _className.isEmpty || '${test['class_name']}' == _className;
      final matchesSection =
          _sectionName.isEmpty || '${test['section_name']}' == _sectionName;
      final matchesSubject =
          _subjectName.isEmpty || '${test['subject_name']}' == _subjectName;
      return matchesQuery &&
          matchesType &&
          matchesClass &&
          matchesSection &&
          matchesSubject;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _className = widget.initialClassName ?? '';
    _subjectName = widget.initialSubjectName ?? '';
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tests = await widget.apiClient.classTestIndex(widget.token);
      if (mounted) setState(() => _tests = tests);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _newTest() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ClassTestScreen(apiClient: widget.apiClient, token: widget.token),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _openTest(Map<String, dynamic> test) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ClassTestScreen(
          apiClient: widget.apiClient,
          token: widget.token,
          initialTest: test,
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text('Saved Class Tests'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newTest,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New test'),
      ),
      body: _loading && _tests.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _tests.isEmpty
          ? _ErrorView(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: _tests.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 180),
                        Center(child: Text('No class tests saved yet.')),
                      ],
                    )
                  : AnimatedBuilder(
                      animation: _search,
                      builder: (context, _) {
                        final filtered = _filteredTests;
                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                          children: [
                            _FilterCard(
                              search: _search,
                              type: _type,
                              className: _className,
                              sectionName: _sectionName,
                              subjectName: _subjectName,
                              tests: _tests,
                              onTypeChanged: (value) =>
                                  setState(() => _type = value ?? ''),
                              onClassChanged: (value) =>
                                  setState(() => _className = value ?? ''),
                              onSectionChanged: (value) =>
                                  setState(() => _sectionName = value ?? ''),
                              onSubjectChanged: (value) =>
                                  setState(() => _subjectName = value ?? ''),
                              onClear: () => setState(() {
                                _search.clear();
                                _type = '';
                                _className = '';
                                _sectionName = '';
                                _subjectName = '';
                              }),
                            ),
                            const SizedBox(height: 12),
                            if (filtered.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 70),
                                child: Center(
                                  child: Text(
                                    'No tests match the selected filter.',
                                  ),
                                ),
                              )
                            else
                              ...filtered.map(
                                (test) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _TestCard(
                                    test: test,
                                    onTap: () => _openTest(test),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard({
    required this.search,
    required this.type,
    required this.className,
    required this.sectionName,
    required this.subjectName,
    required this.tests,
    required this.onTypeChanged,
    required this.onClassChanged,
    required this.onSectionChanged,
    required this.onSubjectChanged,
    required this.onClear,
  });

  final TextEditingController search;
  final String type;
  final String className;
  final String sectionName;
  final String subjectName;
  final List<dynamic> tests;
  final ValueChanged<String?> onTypeChanged;
  final ValueChanged<String?> onClassChanged;
  final ValueChanged<String?> onSectionChanged;
  final ValueChanged<String?> onSubjectChanged;
  final VoidCallback onClear;

  List<String> _values(String key) =>
      tests
          .whereType<Map<String, dynamic>>()
          .map((test) => '${test[key] ?? ''}')
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TextField(
            controller: search,
            decoration: const InputDecoration(
              labelText: 'Search test name or section',
              prefixIcon: Icon(Icons.search_rounded),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _FilterDropdown(
                  label: 'Type',
                  value: type,
                  values: const ['CT', 'ST'],
                  onChanged: onTypeChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FilterDropdown(
                  label: 'Class',
                  value: className,
                  values: _values('class_name'),
                  onChanged: onClassChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _FilterDropdown(
                  label: 'Section',
                  value: sectionName,
                  values: _values('section_name'),
                  onChanged: onSectionChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FilterDropdown(
                  label: 'Subject',
                  value: subjectName,
                  values: _values('subject_name'),
                  onChanged: onSubjectChanged,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.clear_rounded, size: 17),
              label: const Text('Clear filters'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> values;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final uniqueValues = <String>[];
    for (final item in values) {
      final normalized = item.trim();
      if (normalized.isNotEmpty && !uniqueValues.contains(normalized)) {
        uniqueValues.add(normalized);
      }
    }
    final selectedValue = uniqueValues.contains(value) ? value : '';

    return DropdownButtonFormField<String>(
      value: selectedValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
      ),
      items: [
        DropdownMenuItem(value: '', child: Text('All $label')),
        ...uniqueValues.map(
          (item) => DropdownMenuItem(
            value: item,
            child: Text(item, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _TestCard extends StatelessWidget {
  const _TestCard({required this.test, required this.onTap});

  final Map<String, dynamic> test;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = '${test['test_type'] ?? 'CT'}';
    final accent = type == 'ST'
        ? const Color(0xFFD27B13)
        : const Color(0xFF3D5AF1);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    type,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${test['name'] ?? 'Class test'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${test['class_name'] ?? ''} · ${test['section_name'] ?? ''} · ${test['subject_name'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.grade_rounded, size: 14, color: accent),
                        const SizedBox(width: 3),
                        Text(
                          '${test['full_marks'] ?? 0} marks',
                          style: const TextStyle(fontSize: 11),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          Icons.people_alt_rounded,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${test['marked_count'] ?? 0} saved',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${test['test_date'] ?? ''}',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                  ),
                  const SizedBox(height: 7),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.grey.shade500,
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

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFD32F2F)),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
