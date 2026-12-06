import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/api_client.dart';
import '../widgets/user_avatar.dart';

class PortalProfileScreen extends StatefulWidget {
  const PortalProfileScreen({
    required this.apiClient,
    required this.token,
    required this.user,
    required this.onLogout,
    super.key,
  });

  final ApiClient apiClient;
  final String token;
  final AppUser user;
  final Future<void> Function() onLogout;

  @override
  State<PortalProfileScreen> createState() => _PortalProfileScreenState();
}

class _PortalProfileScreenState extends State<PortalProfileScreen> {
  Future<void> _editProfile() async {
    final name = TextEditingController(text: widget.user.fullName);
    final email = TextEditingController(text: widget.user.email ?? '');
    final phone = TextEditingController(text: widget.user.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update profile'),
        content: SingleChildScrollView(
          child: Column(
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated.')));
    }
  }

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
              if (password.text.length < 8 ||
                  password.text != confirmation.text) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text(
                      password.text.length < 8
                          ? 'New password must be at least 8 characters.'
                          : 'Passwords do not match.',
                    ),
                  ),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F9FC),
    appBar: AppBar(title: const Text('My profile')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                UserAvatar(user: widget.user, radius: 42),
                const SizedBox(height: 12),
                Text(
                  widget.user.fullName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '@${widget.user.username}',
                  style: const TextStyle(color: Color(0xFF667085)),
                ),
                const SizedBox(height: 18),
                _ProfileItem(
                  label: 'Email',
                  value: widget.user.email ?? 'Not provided',
                  icon: Icons.email_outlined,
                ),
                _ProfileItem(
                  label: 'Phone',
                  value: widget.user.phone ?? 'Not provided',
                  icon: Icons.phone_outlined,
                ),
                _ProfileItem(
                  label: 'Account type',
                  value: widget.user.roles.join(', '),
                  icon: Icons.verified_user_outlined,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _editProfile,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit account profile'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _changePassword,
          icon: const Icon(Icons.lock_outline_rounded),
          label: const Text('Change password'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            await widget.onLogout();
            if (!context.mounted) return;
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out'),
        ),
      ],
    ),
  );
}

class _ProfileItem extends StatelessWidget {
  const _ProfileItem({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: const Color(0xFF3159C8)),
    title: Text(
      label,
      style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
    ),
    subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
  );
}
