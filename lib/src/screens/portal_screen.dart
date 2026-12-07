import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_user.dart';
import '../services/api_client.dart';
import 'portal_profile_screen.dart';
import 'portal_student_edit_screen.dart';

class PortalScreen extends StatefulWidget {
  const PortalScreen({
    required this.apiClient,
    required this.token,
    required this.user,
    required this.data,
    required this.onLogout,
    super.key,
  });

  final ApiClient apiClient;
  final String token;
  final AppUser user;
  final Map<String, dynamic> data;
  final Future<void> Function() onLogout;

  @override
  State<PortalScreen> createState() => _PortalScreenState();
}

class _PortalScreenState extends State<PortalScreen> {
  int? _studentId;
  String? _panel;
  String _section = 'dashboard';
  bool _loading = false;
  bool _detailLoading = false;
  String? _error;
  DateTime? _attendanceFrom;
  DateTime? _attendanceTo;
  late Map<String, dynamic> _portalData = widget.data;

  @override
  void initState() {
    super.initState();
    final students = widget.data['students'];
    if (students is List && students.isNotEmpty && students.first is Map) {
      _studentId = _toInt((students.first as Map)['id']);
    }
  }

  List<Map<String, dynamic>> get _students =>
      (_portalData['students'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => item.cast<String, dynamic>())
          .toList();

  Map<String, dynamic>? get _selected {
    if (_students.isEmpty) return null;
    return _students.firstWhere(
      (student) => _toInt(student['id']) == _studentId,
      orElse: () => _students.first,
    );
  }

  Future<void> _loadPanel(String panel) async {
    final studentId = _studentId;
    if (studentId == null) return;
    setState(() {
      _panel = panel;
      _section = panel;
      _loading = true;
      _error = null;
    });
    try {
      final rows = switch (panel) {
        'results' => await widget.apiClient.portalResults(
          widget.token,
          studentId,
        ),
        'attendance' => await widget.apiClient.portalAttendance(
          widget.token,
          studentId,
          dateFrom: _dateValue(_attendanceFrom),
          dateTo: _dateValue(_attendanceTo),
        ),
        _ => await widget.apiClient.portalFeeStatus(widget.token, studentId),
      };
      if (mounted) setState(() => _cache[panel] = rows);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openTranscript() async {
    final studentId = _studentId;
    if (studentId == null) return;
    try {
      final options = await widget.apiClient.portalTranscriptOptions(
        widget.token,
        studentId,
      );
      final cycles = (options['cycles'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .toList();
      final exams = (options['exams'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .toList();
      if (!mounted) return;
      if (cycles.isEmpty || exams.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No transcript options found.')),
        );
        return;
      }
      final choices = [
        for (final cycle in cycles)
          for (final exam in exams)
            if (exam['year_id'].toString() == cycle['year_id'].toString() &&
                exam['level_id'].toString() == cycle['level_id'].toString())
              {'cycle': cycle, 'exam': exam},
      ];
      if (choices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No published transcript found.')),
        );
        return;
      }
      final choice = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Select transcript'),
          content: SizedBox(
            width: 360,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: choices.length,
              itemBuilder: (context, index) {
                final cycle = choices[index]['cycle'] as Map;
                final exam = choices[index]['exam'] as Map;
                return ListTile(
                  title: Text('${exam['name'] ?? 'Exam'}'),
                  subtitle: Text(
                    '${cycle['year_name'] ?? ''} · ${cycle['level_name'] ?? ''} · ${cycle['section_name'] ?? ''}',
                  ),
                  onTap: () => Navigator.pop(context, choices[index]),
                );
              },
            ),
          ),
        ),
      );
      if (!mounted || choice == null) return;
      setState(() => _section = 'transcript');
      final cycle = choice['cycle'] as Map;
      final exam = choice['exam'] as Map;
      final yearId = _toInt(cycle['year_id']);
      final levelId = _toInt(cycle['level_id']);
      final examId = _toInt(exam['id']);
      if (yearId == null || levelId == null || examId == null) {
        throw const FormatException('Invalid transcript option.');
      }
      final report = await widget.apiClient.portalTranscript(
        widget.token,
        studentId,
        yearId: yearId,
        levelId: levelId,
        sectionId: _toInt(cycle['section_id']),
        examId: examId,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _TranscriptDialog(report: report),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Transcript could not be opened: $error')),
        );
      }
    }
  }

  Future<void> _openFeeReceipt(int paymentId) async {
    try {
      final receipt = await widget.apiClient.portalFeeReceipt(
        widget.token,
        paymentId,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _FeeReceiptDialog(receipt: receipt),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _openFeeReceipts(List<int> paymentIds) async {
    if (paymentIds.length == 1) {
      await _openFeeReceipt(paymentIds.first);
      return;
    }
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Select receipt'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final id in paymentIds)
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text('Receipt #$id'),
                onTap: () => Navigator.pop(dialogContext, id),
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) await _openFeeReceipt(selected);
  }

  final Map<String, dynamic> _cache = {};

  Future<void> _refreshPortalData() async {
    final data = await widget.apiClient.portalDashboard(widget.token);
    if (mounted) setState(() => _portalData = data);
  }

  // Kept for backwards compatibility with older portal state restoration.
  // ignore: unused_element
  Future<void> _editProfile() async {
    final name = TextEditingController(text: widget.user.fullName);
    final email = TextEditingController(text: widget.user.email ?? '');
    final phone = TextEditingController(text: widget.user.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: email,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                final parts = name.text.trim().split(RegExp(r'\s+'));
                await widget.apiClient.updatePortalProfile(widget.token, {
                  'first_name': parts.first,
                  'last_name': parts.length > 1
                      ? parts.sublist(1).join(' ')
                      : null,
                  'email': email.text.trim().isEmpty ? null : email.text.trim(),
                  'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } on ApiException catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(
                    dialogContext,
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
    email.dispose();
    phone.dispose();
    if (saved == true && mounted) {
      await _refreshPortalData();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated.')));
    }
  }

  // Kept for backwards compatibility with older portal state restoration.
  // ignore: unused_element
  Future<void> _changePassword() async {
    final current = TextEditingController();
    final password = TextEditingController();
    final confirmation = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change password'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
              ),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
              ),
              TextField(
                controller: confirmation,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm new password',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (password.text.length < 8) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'New password must be at least 8 characters.',
                    ),
                  ),
                );
                return;
              }
              if (password.text != confirmation.text) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Passwords do not match.')),
                );
                return;
              }
              try {
                await widget.apiClient.changePortalPassword(
                  widget.token,
                  currentPassword: current.text,
                  password: password.text,
                  passwordConfirmation: confirmation.text,
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } on ApiException catch (error) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(
                    dialogContext,
                  ).showSnackBar(SnackBar(content: Text(error.message)));
                }
              }
            },
            child: const Text('Save password'),
          ),
        ],
      ),
    );
    current.dispose();
    password.dispose();
    confirmation.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed successfully.')),
      );
    }
  }

  Future<void> _editStudent(Map<String, dynamic> student) async {
    final pageSaved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PortalStudentEditScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        student: student,
        asBottomSheet: true,
      ),
    );
    if (pageSaved == true && mounted) {
      await _refreshPortalData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Student profile updated. Please refresh to view changes.',
          ),
        ),
      );
    }
    return;

    const editableFields = [
      'name_english',
      'name_bangla',
      'dob',
      'birth_certificate',
      'blood_group',
      'phone',
      'email',
      'religion',
      'gender',
      'nationality',
      'present_village',
      'present_upazila',
      'present_post_office',
      'present_district',
      'permanent_village',
      'permanent_upazila',
      'permanent_post_office',
      'permanent_district',
      'father_name_english',
      'father_name_bangla',
      'father_nid',
      'father_phone',
      'father_occupation',
      'father_monthly_income',
      'mother_name_english',
      'mother_name_bangla',
      'mother_nid',
      'mother_phone',
      'mother_occupation',
      'mother_monthly_income',
      'local_guardian_name',
      'local_guardian_phone',
      'sms_phone',
    ];
    final controllers = <String, TextEditingController>{
      for (final key in editableFields)
        key: TextEditingController(text: student[key]?.toString() ?? ''),
    };
    XFile? pickedImage;
    final labels = <String, String>{
      'name_english': "Student's Name (English)",
      'name_bangla': "Student's Name (Bangla)",
      'dob': 'Date of Birth',
      'birth_certificate': 'Birth certificate',
      'blood_group': 'Blood group',
      'phone': "Student's mobile",
      'email': 'Email',
      'religion': 'Religion',
      'gender': 'Gender',
      'nationality': 'Nationality',
      'present_village': 'Present village / mohalla',
      'present_upazila': 'Present upazila',
      'present_post_office': 'Present post office',
      'present_district': 'Present district',
      'permanent_village': 'Permanent village / mohalla',
      'permanent_upazila': 'Permanent upazila',
      'permanent_post_office': 'Permanent post office',
      'permanent_district': 'Permanent district',
      'father_name_english': "Father's Name (English)",
      'father_name_bangla': "Father's Name (Bangla)",
      'father_nid': "Father's NID",
      'father_phone': "Father's mobile",
      'father_occupation': "Father's occupation",
      'father_monthly_income': "Father's monthly income",
      'mother_name_english': "Mother's Name (English)",
      'mother_name_bangla': "Mother's Name (Bangla)",
      'mother_nid': "Mother's NID",
      'mother_phone': "Mother's mobile",
      'mother_occupation': "Mother's occupation",
      'mother_monthly_income': "Mother's monthly income",
      'local_guardian_name': "Local Guardian's Name",
      'local_guardian_phone': "Local Guardian's mobile",
      'sms_phone': 'SMS mobile',
    };
    Widget field(String key) {
      final label = labels[key]!;
      final options = switch (key) {
        'blood_group' => const [
          'A+',
          'A-',
          'B+',
          'B-',
          'AB+',
          'AB-',
          'O+',
          'O-',
        ],
        'religion' => const [
          'islam',
          'hinduism',
          'christianity',
          'buddhism',
          'other',
        ],
        'gender' => const ['male', 'female', 'other'],
        _ => null,
      };
      if (options != null) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: DropdownButtonFormField<String>(
            initialValue: options.contains(controllers[key]!.text)
                ? controllers[key]!.text
                : null,
            decoration: InputDecoration(labelText: label),
            items: options
                .map(
                  (option) =>
                      DropdownMenuItem(value: option, child: Text(option)),
                )
                .toList(),
            onChanged: (value) => controllers[key]!.text = value ?? '',
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: controllers[key],
          maxLines: key.contains('address') ? 2 : 1,
          keyboardType: key == 'email'
              ? TextInputType.emailAddress
              : key.contains('income')
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(labelText: label),
        ),
      );
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Profile settings'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (pickedImage != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(pickedImage!.path),
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      const SizedBox(
                        width: 64,
                        height: 64,
                        child: Icon(Icons.person_outline, size: 36),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pickedImage?.name ?? 'No new photo selected.',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Camera',
                      onPressed: () async {
                        final image = await ImagePicker().pickImage(
                          source: ImageSource.camera,
                          imageQuality: 85,
                          maxWidth: 300,
                          maxHeight: 300,
                        );
                        if (image != null) {
                          setDialogState(() => pickedImage = image);
                        }
                      },
                      icon: const Icon(Icons.camera_alt_outlined),
                    ),
                    IconButton(
                      tooltip: 'Gallery',
                      onPressed: () async {
                        final image = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 85,
                          maxWidth: 300,
                          maxHeight: 300,
                        );
                        if (image != null) {
                          setDialogState(() => pickedImage = image);
                        }
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                    ),
                  ],
                ),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Photo: maximum 300KB, exact 300×300 pixels, white background and school dress required. Academic information and mobile numbers are read-only.',
                      style: TextStyle(color: Color(0xFF667085), fontSize: 12),
                    ),
                  ),
                ),
                for (final key in editableFields) field(key),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  final studentId = _toInt(student['id']);
                  if (studentId == null) {
                    throw const FormatException('Invalid student ID.');
                  }
                  if (pickedImage != null) {
                    final fileSize = await File(pickedImage!.path).length();
                    if (fileSize > 300 * 1024) {
                      throw const FormatException(
                        'Photo must be 300KB or smaller.',
                      );
                    }
                  }
                  final data = <String, dynamic>{
                    for (final key in editableFields)
                      key: controllers[key]!.text.trim().isEmpty
                          ? null
                          : controllers[key]!.text.trim(),
                  };
                  await widget.apiClient.updatePortalStudent(
                    widget.token,
                    studentId,
                    data,
                    imagePath: pickedImage?.path,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } on ApiException catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(
                      dialogContext,
                    ).showSnackBar(SnackBar(content: Text(error.message)));
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (saved == true && mounted) {
      await _refreshPortalData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Student profile updated. Please refresh to view changes.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = _selected;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Text(
            'Student & Guardian Portal',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'View your academic, attendance and fee information.',
            style: TextStyle(color: Color(0xFF667085)),
          ),
          const SizedBox(height: 16),
          if (_students.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No student profile is linked to this account yet.',
                ),
              ),
            )
          else ...[
            Builder(
              builder: (context) {
                final studentItems = _students
                    .map((item) => (item: item, id: _toInt(item['id'])))
                    .where((item) => item.id != null)
                    .toList();
                final ids = studentItems.map((item) => item.id!).toSet();
                final selectedId = ids.contains(_studentId)
                    ? _studentId
                    : studentItems.first.id;

                return DropdownButtonFormField<int>(
                  initialValue: selectedId,
                  decoration: const InputDecoration(
                    labelText: 'Select student',
                  ),
                  items: studentItems
                      .map(
                        (entry) => DropdownMenuItem<int>(
                          value: entry.id,
                          child: Text(
                            '${entry.item['name_english'] ?? ''} · ${entry.item['relationship'] ?? ''}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    _studentId = value;
                    _panel = null;
                    _cache.clear();
                    _error = null;
                  }),
                );
              },
            ),
            const SizedBox(height: 12),
            if (student != null)
              _StudentSummary(
                student: student,
                onEdit: _canEditStudent(student)
                    ? () => _editStudent(student)
                    : null,
              ),
            const SizedBox(height: 12),
            if (_section == 'dashboard')
              _PortalDashboard(
                student: student!,
                onResults: () => _loadPanel('results'),
                onAttendance: () => _loadPanel('attendance'),
                onFees: () => _loadPanel('fees'),
                onTranscript: _openTranscript,
              ),
            if (_section == 'attendance')
              _AttendanceFilter(
                from: _attendanceFrom,
                to: _attendanceTo,
                onChanged: (from, to) {
                  setState(() {
                    _attendanceFrom = from;
                    _attendanceTo = to;
                  });
                  _loadPanel('attendance');
                },
              ),
            if (_loading)
              _PortalLoadingCard(
                label: _detailLoading
                    ? 'Loading detail result...'
                    : _panel == 'results'
                    ? 'Loading result...'
                    : 'Loading...',
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (!_loading && _panel != null)
              _DataPanel(
                title: _panel!,
                data: _cache[_panel!] ?? const [],
                onResultTap: _panel == 'results' ? _openResult : null,
                onFeeReceipt: _panel == 'fees' ? _openFeeReceipts : null,
              ),
          ],
        ],
      ),
      bottomNavigationBar: _PortalBottomNavigation(
        selected: _section,
        onSelected: (section) {
          switch (section) {
            case 'dashboard':
              setState(() {
                _section = 'dashboard';
                _panel = null;
              });
            case 'results':
              _loadPanel('results');
            case 'attendance':
              _loadPanel('attendance');
            case 'fees':
              _loadPanel('fees');
            case 'transcript':
              _openTranscript();
            case 'profile':
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PortalProfileScreen(
                    apiClient: widget.apiClient,
                    token: widget.token,
                    user: widget.user,
                    onLogout: widget.onLogout,
                  ),
                ),
              );
          }
        },
      ),
    );
  }

  bool _canEditStudent(Map<String, dynamic> student) =>
      widget.user.canEditPortalProfile &&
      student['portal_profile_editable'] != false;

  Future<void> _openResult(Map<String, dynamic> summary) async {
    final studentId = _studentId;
    if (studentId == null) return;
    if (mounted) {
      setState(() {
        _detailLoading = true;
        _loading = true;
        _error = null;
      });
    }
    try {
      final yearId = _toInt(summary['year_id']);
      final levelId = _toInt(summary['level_id']);
      final examId = _toInt(summary['exam_id']);
      if (yearId == null || levelId == null || examId == null) {
        throw const FormatException('Invalid result option.');
      }
      final report = await widget.apiClient.portalTranscript(
        widget.token,
        studentId,
        yearId: yearId,
        levelId: levelId,
        sectionId: _toInt(summary['section_id']),
        examId: examId,
      );
      if (!mounted) return;
      setState(() {
        _detailLoading = false;
        _loading = false;
      });
      await showDialog<void>(
        context: context,
        builder: (_) => _TranscriptDialog(report: report),
      );
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _detailLoading = false;
          _loading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Transcript could not be opened: $error')),
        );
      }
    } finally {
      if (mounted && _detailLoading) {
        setState(() {
          _detailLoading = false;
          _loading = false;
        });
      }
    }
  }
}

int? _toInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

String? _dateValue(DateTime? value) => value == null ? null : _dateLabel(value);

String _dateLabel(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

class _StudentSummary extends StatelessWidget {
  const _StudentSummary({required this.student, this.onEdit});
  final Map<String, dynamic> student;
  final VoidCallback? onEdit;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF3159C8), Color(0xFF5578E7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              _StudentPhoto(image: student['image']),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Student's Name",
                      style: TextStyle(
                        color: Color(0xD9FFFFFF),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${student['name_english'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${student['relationship'] ?? 'Student'} · Student profile',
                      style: const TextStyle(color: Color(0xD9FFFFFF)),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  onPressed: onEdit,
                  color: Colors.white,
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: 'Profile settings',
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.15,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              _StudentInfo(
                label: 'Registration No.',
                value: '${student['registration_no'] ?? 'N/A'}',
                icon: Icons.badge_outlined,
              ),
              _StudentInfo(
                label: 'Date of Birth',
                value: '${student['dob'] ?? 'N/A'}',
                icon: Icons.cake_outlined,
              ),
              _StudentInfo(
                label: 'Class / Section',
                value: _studentClasses(student),
                icon: Icons.school_outlined,
              ),
              _StudentInfo(
                label: 'Current Roll No.',
                value: '${_currentCycle(student)?['roll_no'] ?? 'N/A'}',
                icon: Icons.format_list_numbered_rounded,
              ),
              _StudentInfo(
                label: 'Current Session',
                value: '${_currentCycle(student)?['year_name'] ?? 'N/A'}',
                icon: Icons.event_available_outlined,
              ),
              _StudentInfo(
                label: 'Phone',
                value: '${student['phone'] ?? 'N/A'}',
                icon: Icons.phone_outlined,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

String _studentClasses(Map<String, dynamic> student) =>
    _currentCycle(student) == null
    ? 'N/A'
    : '${_currentCycle(student)!['level_name'] ?? ''} / ${_currentCycle(student)!['section_name'] ?? ''}';

Map<String, dynamic>? _currentCycle(Map<String, dynamic> student) {
  final current = student['current_cycle'];
  if (current is Map) return current.cast<String, dynamic>();
  final cycles = (student['cycles'] as List<dynamic>? ?? const [])
      .whereType<Map>()
      .toList();
  return cycles.isEmpty ? null : cycles.first.cast<String, dynamic>();
}

class _StudentInfo extends StatelessWidget {
  const _StudentInfo({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F9FC),
      border: Border.all(color: const Color(0xFFE1E7F0)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF3159C8)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: Color(0xFF667085)),
              ),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.clip,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _StudentPhoto extends StatelessWidget {
  const _StudentPhoto({this.image});

  final dynamic image;

  @override
  Widget build(BuildContext context) {
    final source = image?.toString();
    ImageProvider<Object>? provider;
    if (source?.startsWith('data:image/') == true) {
      try {
        provider = MemoryImage(base64Decode(source!.split(',').last));
      } catch (_) {}
    } else if (source?.startsWith('http') == true) {
      provider = NetworkImage(source!);
    }
    return CircleAvatar(
      radius: 38,
      backgroundColor: Colors.white.withValues(alpha: .25),
      backgroundImage: provider,
      child: provider == null
          ? const Icon(Icons.person_rounded, color: Colors.white, size: 38)
          : null,
    );
  }
}

class _PortalDashboard extends StatelessWidget {
  const _PortalDashboard({
    required this.student,
    required this.onResults,
    required this.onAttendance,
    required this.onFees,
    required this.onTranscript,
  });

  final Map<String, dynamic> student;
  final VoidCallback onResults;
  final VoidCallback onAttendance;
  final VoidCallback onFees;
  final VoidCallback onTranscript;

  @override
  Widget build(BuildContext context) {
    final currentCycle = _currentCycle(student);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick access',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _PortalActionCard(
              label: 'Results',
              detail: 'View exam summaries',
              icon: Icons.assessment_rounded,
              color: const Color(0xFF3159C8),
              onTap: onResults,
            ),
            _PortalActionCard(
              label: 'Attendance',
              detail: 'Check attendance record',
              icon: Icons.fact_check_rounded,
              color: const Color(0xFF0B8F69),
              onTap: onAttendance,
            ),
            _PortalActionCard(
              label: 'Fees',
              detail: 'Monthly payment status',
              icon: Icons.receipt_long_rounded,
              color: const Color(0xFFD97706),
              onTap: onFees,
            ),
            _PortalActionCard(
              label: 'Transcript',
              detail: 'Open detailed result',
              icon: Icons.description_rounded,
              color: const Color(0xFF7C3AED),
              onTap: onTranscript,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.school_outlined, color: Color(0xFF3159C8)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Academic information',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currentCycle == null
                            ? 'No class information found.'
                            : '${currentCycle['level_name'] ?? ''} · ${currentCycle['section_name'] ?? ''}',
                        style: const TextStyle(color: Color(0xFF667085)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PortalActionCard extends StatelessWidget {
  const _PortalActionCard({
    required this.label,
    required this.detail,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String detail;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 25),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF667085),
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

class _PortalBottomNavigation extends StatelessWidget {
  const _PortalBottomNavigation({
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: Color(0xFFE1E7F0))),
    ),
    child: NavigationBar(
      height: 70,
      selectedIndex: const [
        'dashboard',
        'results',
        'attendance',
        'fees',
        'profile',
      ].indexOf(selected).clamp(0, 4),
      onDestinationSelected: (index) => onSelected(
        const ['dashboard', 'results', 'attendance', 'fees', 'profile'][index],
      ),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.assessment_outlined),
          selectedIcon: Icon(Icons.assessment_rounded),
          label: 'Results',
        ),
        NavigationDestination(
          icon: Icon(Icons.fact_check_outlined),
          selectedIcon: Icon(Icons.fact_check_rounded),
          label: 'Attendance',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'Fees',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profile',
        ),
      ],
    ),
  );
}

class _PortalLoadingCard extends StatefulWidget {
  const _PortalLoadingCard({required this.label});

  final String label;

  @override
  State<_PortalLoadingCard> createState() => _PortalLoadingCardState();
}

class _PortalLoadingCardState extends State<_PortalLoadingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final pulse = .82 + (_controller.value * .18);
            return Column(
              children: [
                Transform.scale(
                  scale: pulse,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7EDFF),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF3159C8).withValues(alpha: .25),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(13),
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.label,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Please wait while we fetch the latest data.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF667085), fontSize: 12),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DataPanel extends StatelessWidget {
  const _DataPanel({
    required this.title,
    required this.data,
    this.onResultTap,
    this.onFeeReceipt,
  });
  final String title;
  final dynamic data;
  final ValueChanged<Map<String, dynamic>>? onResultTap;
  final ValueChanged<List<int>>? onFeeReceipt;
  @override
  Widget build(BuildContext context) {
    if (title == 'fees' && data is Map) return _fees(context, data as Map);
    final rows = (data as List<dynamic>? ?? const []).whereType<Map>().toList();
    if (title == 'results') {
      final grouped = <String, Map<String, dynamic>>{};
      for (final raw in rows) {
        final row = raw.cast<String, dynamic>();
        final key = '${row['year_id']}-${row['exam_id']}';
        if (row['summary'] == true) {
          grouped[key] = row;
          continue;
        }
        final item = grouped.putIfAbsent(
          key,
          () => {
            'year_id': row['year_id'],
            'level_id': row['level_id'],
            'section_id': row['section_id'],
            'exam_id': row['exam_id'],
            'year': row['year'],
            'exam': row['exam'],
            'total': 0.0,
            'subjects': 0,
          },
        );
        item['total'] =
            (item['total'] as double) +
            ((row['total'] as num?)?.toDouble() ?? 0);
        item['subjects'] = (item['subjects'] as int) + 1;
      }
      return _box(
        context,
        'RESULT SUMMARY',
        grouped.values.toList(),
        (row) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFFE9EEFF),
            child: Icon(Icons.assessment_rounded, color: Color(0xFF3159C8)),
          ),
          title: Text(
            '${row['year'] ?? ''} · ${row['exam'] ?? 'Exam'}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              '${row['subjects']} subjects  •  Total marks: ${row['total']}',
            ),
          ),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
          onTap: () => onResultTap?.call(row),
        ),
      );
    }
    return _box(
      context,
      title.toUpperCase(),
      rows,
      (row) => title == 'attendance' ? _attendanceRow(row) : _recordRow(row),
    );
  }

  Widget _attendanceRow(Map<String, dynamic> row) {
    final remark = (row['status'] ?? row['remark'] ?? row['type'] ?? 'Present')
        .toString();
    final present = !remark.toLowerCase().contains('absent');
    final color = present ? const Color(0xFF0B8F69) : Colors.red;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: Icon(Icons.calendar_month_outlined, color: color),
      title: Text(
        (row['date'] ?? 'Attendance record').toString(),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        row['punch_time'] == null
            ? 'Attendance status'
            : 'Punch time: ${row['punch_time']}',
      ),
      trailing: _StatusPill(label: remark.toUpperCase(), color: color),
    );
  }

  Widget _recordRow(Map<String, dynamic> row) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    leading: const Icon(Icons.receipt_long_outlined, color: Color(0xFF667085)),
    title: Text(
      (row['subject'] ?? row['date'] ?? row['payment_date'] ?? 'Record')
          .toString(),
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: Text(
      row['total'] != null
          ? 'Total: ${row['total']}'
          : (row['remark'] ?? row['paid_status'] ?? 'Present').toString(),
    ),
  );

  Widget _fees(BuildContext context, Map value) {
    final months = (value['months'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .toList();
    return _box(context, 'FEES COLLECTION', months, (row) {
      final paymentIdValues = (row['payment_ids'] as List<dynamic>? ?? const [])
          .where((id) => id != null)
          .map(_toInt)
          .whereType<int>()
          .toList();
      final paymentIds = paymentIdValues.map((id) => '#$id').join(', ');
      final status = (row['status'] ?? 'unpaid').toString().toUpperCase();
      final color = status == 'PAID'
          ? Colors.green
          : status == 'PARTIAL'
          ? Colors.orange
          : Colors.red;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_outlined, color: Color(0xFFD97706)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (row['month_label'] ?? row['month'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text('Expected: ${row['expected']}'),
                      Text('Paid: ${row['paid']}'),
                      Text('Due: ${row['due']}'),
                      if (paymentIds.isNotEmpty) Text('Receipt: $paymentIds'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if ((row['payment_ids'] as List<dynamic>? ?? const []).isNotEmpty)
              IconButton(
                tooltip: 'View receipt',
                onPressed: onFeeReceipt == null
                    ? null
                    : () => onFeeReceipt!(paymentIdValues),
                icon: const Icon(Icons.receipt_long_outlined),
                color: const Color(0xFF3159C8),
              ),
            _StatusPill(label: status, color: color),
          ],
        ),
      );
    });
  }

  Widget _box(
    BuildContext context,
    String heading,
    List<dynamic> rows,
    Widget Function(Map<String, dynamic>) builder,
  ) => Card(
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: .4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${rows.length} record${rows.length == 1 ? '' : 's'}',
            style: const TextStyle(fontSize: 11, color: Color(0xFF8A94A6)),
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty) const Text('No records found.'),
          for (final row in rows.whereType<Map>())
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE1E7F0)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: builder(row.cast<String, dynamic>()),
            ),
        ],
      ),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800),
    ),
  );
}

class _AttendanceFilter extends StatelessWidget {
  const _AttendanceFilter({
    required this.from,
    required this.to,
    required this.onChanged,
  });

  final DateTime? from;
  final DateTime? to;
  final void Function(DateTime?, DateTime?) onChanged;

  Future<void> _pick(BuildContext context, {required bool isFrom}) async {
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: (isFrom ? from : to) ?? DateTime.now(),
    );
    if (selected == null) return;
    onChanged(isFrom ? selected : from, isFrom ? to : selected);
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Attendance filter',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(context, isFrom: true),
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(from == null ? 'From date' : _dateLabel(from!)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(context, isFrom: false),
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(to == null ? 'To date' : _dateLabel(to!)),
                ),
              ),
              if (from != null || to != null)
                IconButton(
                  tooltip: 'Clear filter',
                  onPressed: () => onChanged(null, null),
                  icon: const Icon(Icons.clear_rounded),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _FeeReceiptDialog extends StatelessWidget {
  const _FeeReceiptDialog({required this.receipt});

  final Map<String, dynamic> receipt;

  @override
  Widget build(BuildContext context) {
    final items = (receipt['items'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .toList();
    return AlertDialog(
      title: const Text('Fee receipt'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Student's Name: ${receipt['student']?['name_english'] ?? receipt['student_name'] ?? 'N/A'}",
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                'Receipt no: #${receipt['receipt_number'] ?? receipt['id'] ?? 'N/A'}',
              ),
              Text(
                "Registration No.: ${receipt['student']?['registration_no'] ?? receipt['registration_no'] ?? 'N/A'}",
              ),
              Text(
                "Class / Section: ${receipt['student']?['class'] ?? receipt['level'] ?? 'N/A'} / ${receipt['student']?['section'] ?? receipt['section'] ?? 'N/A'}",
              ),
              Text('Roll: ${receipt['student']?['roll_no'] ?? 'N/A'}'),
              Text(
                'Month: ${receipt['month_label'] ?? receipt['month'] ?? 'N/A'}',
              ),
              Text('Voucher: ${receipt['voucher_number'] ?? 'N/A'}'),
              Text('Date: ${_formatReceiptDate(receipt['payment_date'])}'),
              const Divider(height: 24),
              for (final raw in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text('${raw['purpose'] ?? 'Fee'}')),
                      Text('৳${raw['amount'] ?? 0}'),
                    ],
                  ),
                ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total paid',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '৳${receipt['amount'] ?? receipt['total'] ?? 0}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

String _formatReceiptDate(dynamic value) {
  final raw = value?.toString();
  if (raw == null || raw.isEmpty) return 'N/A';
  final date = DateTime.tryParse(raw);
  if (date == null) return raw;
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}

class _TranscriptDialog extends StatelessWidget {
  const _TranscriptDialog({required this.report});
  final Map<String, dynamic> report;
  @override
  Widget build(BuildContext context) {
    final subjects = (report['subjects'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .toList();
    final student = report['student'] is Map
        ? report['student'] as Map
        : const <String, dynamic>{};
    return AlertDialog(
      title: Text((student['name_english'] ?? 'Transcript').toString()),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Detailed result',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ResultMetric(label: 'GPA', value: report['gpa']),
                  _ResultMetric(
                    label: 'Total marks',
                    value: report['totalMarks'],
                  ),
                  _ResultMetric(
                    label: 'Full marks',
                    value: report['totalFullMarks'],
                  ),
                  _ResultMetric(label: 'Grade', value: report['letterGrade']),
                  _ResultMetric(
                    label: 'Section position',
                    value: report['sectionPosition'],
                  ),
                  _ResultMetric(
                    label: 'Class position',
                    value: report['classPosition'],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder.all(color: const Color(0xFFB8C2D1)),
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(color: Color(0xFFE9EEFF)),
                      children: [
                        _resultCell('Subject', header: true),
                        _resultCell('Full', header: true),
                        _resultCell('Highest', header: true),
                        _resultCell('Written', header: true),
                        _resultCell('MCQ', header: true),
                        _resultCell('Practical', header: true),
                        _resultCell('CA', header: true),
                        _resultCell('Total', header: true),
                        _resultCell('Grade', header: true),
                        _resultCell('GP', header: true),
                      ],
                    ),
                    ...subjects.map((raw) {
                      final row = raw.cast<String, dynamic>();
                      return TableRow(
                        children: [
                          _resultCell(row['subject_name']),
                          _resultCell(row['full_marks']),
                          _resultCell(row['highest_marks']),
                          _resultCell(row['written']),
                          _resultCell(row['mcq']),
                          _resultCell(row['practical']),
                          _resultCell(row['ca']),
                          _resultCell(row['total'], strong: true),
                          _resultCell(row['letter_grade'], strong: true),
                          _resultCell(row['grade_point']),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

Widget _resultCell(dynamic value, {bool header = false, bool strong = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      child: Text(
        (value ?? '—').toString(),
        style: TextStyle(
          fontSize: header ? 11 : 12,
          fontWeight: header || strong ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
    );

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({required this.label, required this.value});

  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 92),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F9FC),
      border: Border.all(color: const Color(0xFFE1E7F0)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Color(0xFF667085)),
        ),
        const SizedBox(height: 2),
        Text(
          '${value ?? '—'}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
