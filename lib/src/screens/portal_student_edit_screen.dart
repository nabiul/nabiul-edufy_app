import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_client.dart';

class PortalStudentEditScreen extends StatefulWidget {
  const PortalStudentEditScreen({
    required this.apiClient,
    required this.token,
    required this.student,
    this.asBottomSheet = false,
    super.key,
  });

  final ApiClient apiClient;
  final String token;
  final Map<String, dynamic> student;
  final bool asBottomSheet;

  @override
  State<PortalStudentEditScreen> createState() =>
      _PortalStudentEditScreenState();
}

class _PortalStudentEditScreenState extends State<PortalStudentEditScreen> {
  static const editableFields = [
    'name_english', 'name_bangla', 'dob', 'birth_certificate', 'blood_group',
    'phone', 'email', 'religion', 'gender', 'nationality',
    'present_village', 'present_upazila', 'present_post_office',
    'present_district', 'permanent_village', 'permanent_upazila',
    'permanent_post_office', 'permanent_district', 'father_name_english',
    'father_name_bangla', 'father_nid', 'father_phone', 'father_occupation',
    'father_monthly_income', 'mother_name_english', 'mother_name_bangla',
    'mother_nid', 'mother_phone', 'mother_occupation',
    'mother_monthly_income', 'local_guardian_name', 'local_guardian_phone',
    'sms_phone',
  ];

  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final Map<String, TextEditingController> _controllers;
  XFile? _pickedImage;
  bool _saving = false;

  static const labels = <String, String>{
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

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final key in editableFields)
        key: TextEditingController(text: widget.student[key]?.toString() ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final image = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 300,
      maxHeight: 300,
    );
    if (image != null && mounted) setState(() => _pickedImage = image);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final studentId = int.tryParse('${widget.student['id']}');
    if (studentId == null) {
      _showError('Invalid student ID.');
      return;
    }
    if (_pickedImage != null && await File(_pickedImage!.path).length() > 300 * 1024) {
      _showError('Photo must be 300KB or smaller.');
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm profile update'),
        content: const Text(
          'আপনি কি profile save করতে চান? Save করার পর profile আর update করা যাবে না।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm & Save'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final data = <String, dynamic>{
        for (final key in editableFields)
          key: _controllers[key]!.text.trim().isEmpty
              ? null
              : _controllers[key]!.text.trim(),
      };
      await widget.apiClient.updatePortalStudent(
        widget.token,
        studentId,
        data,
        imagePath: _pickedImage?.path,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _field(String key) {
    final options = switch (key) {
      'blood_group' => const ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'],
      'religion' => const ['islam', 'hinduism', 'christianity', 'buddhism', 'other'],
      'gender' => const ['male', 'female', 'other'],
      _ => null,
    };
    if (options != null) {
      final current = _controllers[key]!.text;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: DropdownButtonFormField<String>(
          initialValue: options.contains(current) ? current : null,
          decoration: InputDecoration(labelText: labels[key]),
          items: options
              .map((option) => DropdownMenuItem(value: option, child: Text(option)))
              .toList(),
          onChanged: (value) => setState(() => _controllers[key]!.text = value ?? ''),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: _controllers[key],
        maxLines: key.contains('address') ? 2 : 1,
        keyboardType: key == 'email'
            ? TextInputType.emailAddress
            : key.contains('income')
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(labelText: labels[key]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Student's Photo", style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (_pickedImage != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(File(_pickedImage!.path), width: 72, height: 72, fit: BoxFit.cover),
                        )
                      else
                        const SizedBox(width: 72, height: 72, child: Icon(Icons.person_outline, size: 40)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_pickedImage?.name ?? 'No new photo selected.')),
                      IconButton(onPressed: _saving ? null : () => _pickImage(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), tooltip: 'Camera'),
                      IconButton(onPressed: _saving ? null : () => _pickImage(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), tooltip: 'Browse'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('ছবির নিয়ম: সর্বোচ্চ ৩০০ কেবি, আকার ঠিক ৩০০×৩০০ পিক্সেল, সাদা ব্যাকগ্রাউন্ড এবং স্কুল ড্রেস পরা ছবি ব্যবহার করুন।', style: TextStyle(color: Color(0xFF667085), fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [for (final key in editableFields) _field(key)]))),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _saving ? null : _save, icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_outlined), label: Text(_saving ? 'Saving...' : 'Save Profile')),
        ],
      ),
    );
    if (widget.asBottomSheet) {
      return Material(
        color: const Color(0xFFF7F9FC),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .92,
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Color(0xFFC7D0DF),
                    borderRadius: BorderRadius.all(Radius.circular(10)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Edit Student Profile',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Update allowed information and save once.',
                              style: TextStyle(color: Color(0xFF667085), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: _saving ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(child: form),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(title: const Text('Student Profile Settings')),
      body: form,
    );
  }
}
