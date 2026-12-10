import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/dashboard_data.dart';
import '../services/api_client.dart';
import 'academic_screen.dart';
import 'class_test_index_screen.dart';
import 'accounts_screen.dart';
import 'fees_screen.dart';
import 'enquiries_screen.dart';
import 'optional_courses_screen.dart';
import 'portal_screen.dart';
import '../widgets/user_avatar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.apiClient,
    required this.token,
    required this.onLoggedOut,
    super.key,
  });

  final ApiClient apiClient;
  final String token;
  final Future<void> Function() onLoggedOut;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  bool _loading = true;
  String? _error;
  AppUser? _user;
  DashboardData? _dashboard;
  Map<String, dynamic>? _portalDashboard;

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
      final user = await widget.apiClient.me(widget.token);
      if (user.isPortalUser) {
        final portal = await widget.apiClient.portalDashboard(widget.token);
        if (!mounted) return;
        setState(() {
          _user = user;
          _portalDashboard = portal;
          _dashboard = null;
          _tabIndex = 0;
        });
        return;
      }
      final dashboard = await widget.apiClient.dashboard(widget.token);
      if (!mounted) return;
      setState(() {
        _user = user;
        _dashboard = dashboard;
        _portalDashboard = null;
        if (!_visibleTabs.contains(_tabIndex)) {
          _tabIndex = 0;
        }
      });
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await widget.onLoggedOut();
        return;
      }
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load app data.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    try {
      await widget.apiClient.logout(widget.token);
    } finally {
      await widget.onLoggedOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Dashboard',
      'Academic',
      'Enquiries',
      'Fees',
      'Optional Courses',
      'Accounts',
      'Profile',
    ];
    final visibleTabs = _visibleTabs;
    final selectedNavigationIndex = visibleTabs.indexOf(_tabIndex);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: 20,
        title: _AppHeaderTitle(
          title: titles[_tabIndex],
          loading: _loading,
          brandName: _user?.isPortalUser == true
              ? ((_portalDashboard?['branding'] as Map?)?['site_name']
                    as String?)
              : _dashboard?.siteName,
          logoData: _user?.isPortalUser == true
              ? ((_portalDashboard?['branding'] as Map?)?['logo'] as String?)
              : _dashboard?.logoData,
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (_user != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, right: 16),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _tabIndex = 6),
                child: UserAvatar(user: _user!, radius: 19),
              ),
            ),
        ],
      ),
      drawer: _user?.isPortalUser == true
          ? null
          : NavigationDrawer(
              selectedIndex: selectedNavigationIndex < 0
                  ? 0
                  : selectedNavigationIndex,
              onDestinationSelected: (index) {
                Navigator.of(context).pop();
                setState(() => _tabIndex = visibleTabs[index]);
              },
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(28, 22, 16, 12),
                  child: Text(
                    'EDUSOL MENU',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const NavigationDrawerDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: Text('Dashboard'),
                ),
                if (_user?.canViewAcademic == true)
                  const NavigationDrawerDestination(
                    icon: Icon(Icons.school_outlined),
                    selectedIcon: Icon(Icons.school_rounded),
                    label: Text('Academic'),
                  ),
                if (_user?.canViewEnquiries == true)
                  const NavigationDrawerDestination(
                    icon: Icon(Icons.phone_in_talk_outlined),
                    selectedIcon: Icon(Icons.phone_in_talk_rounded),
                    label: Text('Enquiries'),
                  ),
                if (_user?.canViewFees == true)
                  const NavigationDrawerDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    selectedIcon: Icon(Icons.receipt_long_rounded),
                    label: Text('Fees'),
                  ),
                if (_user?.canViewOptionalCourses == true)
                  const NavigationDrawerDestination(
                    icon: Icon(Icons.auto_stories_outlined),
                    selectedIcon: Icon(Icons.auto_stories_rounded),
                    label: Text('Optional Courses'),
                  ),
                if (_user?.canViewAccounts == true)
                  const NavigationDrawerDestination(
                    icon: Icon(Icons.account_balance_outlined),
                    selectedIcon: Icon(Icons.account_balance_rounded),
                    label: Text('Accounts'),
                  ),
                const NavigationDrawerDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: Text('Profile'),
                ),
              ],
            ),
      body: _body(),
      bottomNavigationBar: _user?.isPortalUser == true
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE3E9F2))),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0A172033),
                    blurRadius: 20,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: NavigationBar(
                selectedIndex: selectedNavigationIndex < 0
                    ? 0
                    : selectedNavigationIndex,
                onDestinationSelected: (index) =>
                    setState(() => _tabIndex = visibleTabs[index]),
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view_rounded),
                    label: 'Home',
                  ),
                  if (_user?.canViewAcademic == true)
                    const NavigationDestination(
                      icon: Icon(Icons.school_outlined),
                      selectedIcon: Icon(Icons.school_rounded),
                      label: 'Academic',
                    ),
                  if (_user?.canViewEnquiries == true)
                    const NavigationDestination(
                      icon: Icon(Icons.phone_in_talk_outlined),
                      selectedIcon: Icon(Icons.phone_in_talk_rounded),
                      label: 'Enquiries',
                    ),
                  if (_user?.canViewFees == true)
                    const NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long_rounded),
                      label: 'Fees',
                    ),
                  if (_user?.canViewOptionalCourses == true)
                    const NavigationDestination(
                      icon: Icon(Icons.auto_stories_outlined),
                      selectedIcon: Icon(Icons.auto_stories_rounded),
                      label: 'Courses',
                    ),
                  if (_user?.canViewAccounts == true)
                    const NavigationDestination(
                      icon: Icon(Icons.account_balance_outlined),
                      selectedIcon: Icon(Icons.account_balance_rounded),
                      label: 'Accounts',
                    ),
                  const NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
    );
  }

  Widget _body() {
    if (_user?.isPortalUser == true) {
      return PortalScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        user: _user!,
        data: _portalDashboard ?? const {},
        onLogout: _logout,
      );
    }
    if (_loading && _dashboard == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _dashboard == null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }
    return switch (_tabIndex) {
      0 =>
        _isTeacher
            ? _TeacherDashboardTab(
                dashboard: _dashboard!,
                onRefresh: _load,
                onNavigate: (index) => setState(() => _tabIndex = index),
                canViewAcademic: _user!.canViewAcademic,
                canEnterMarks: _user!.canEnterMarks,
                canManageAttendance: _user!.canManageAttendance,
                onSubjectTap: _openClassTestsForSubject,
              )
            : _DashboardTab(
                dashboard: _dashboard!,
                onRefresh: _load,
                onNavigate: (index) => setState(() => _tabIndex = index),
                canViewOptionalCourses: _user!.canViewOptionalCourses,
              ),
      1 => AcademicScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        canCreateStudent: _user!.canCreateStudent,
        canEditStudent: _user!.canEditStudent,
        canManageAttendance: _user!.canManageAttendance,
        canManageSessions: _user!.canManageSessions,
        canCreateClass: _user!.canCreateClass,
        canEditClass: _user!.canEditClass,
        canCreateSection: _user!.canCreateSection,
        canEditSection: _user!.canEditSection,
        canPromoteStudent: _user!.canPromoteStudent,
        canTransferStudent: _user!.canTransferStudent,
        canCollectFees: _user!.canCollectFees,
        canViewOptionalCourses: _user!.canViewOptionalCourses,
        canManageOptionalCourseEnrollment:
            _user!.canManageOptionalCourseEnrollment,
        canCollectOptionalCourseFees: _user!.canCollectOptionalCourseFees,
        canEnterMarks: _user!.canEnterMarks,
        canViewTranscript: _user!.canViewTranscript,
        canUpdateMarks: _user!.canUpdateMarks,
      ),
      3 => FeesScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        canCollectFees: _user!.canCollectFees,
        canCreatePurpose: _user!.canCreateFeePurpose,
        canEditPurpose: _user!.canEditFeePurpose,
        canDeletePurpose: _user!.canDeleteFeePurpose,
        canCreateTemplate: _user!.canCreateFeeTemplate,
        canEditTemplate: _user!.canEditFeeTemplate,
        canDeleteTemplate: _user!.canDeleteFeeTemplate,
      ),
      5 => AccountsScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        canCreateDeposit: _user!.canCreateDeposit,
        canCreateWithdrawal: _user!.canCreateWithdrawal,
        canCreateTransfer: _user!.canCreateTransfer,
        canCreateAccount: _user!.canCreateAccount,
        canEditAccount: _user!.canEditAccount,
        canDeleteAccount: _user!.canDeleteAccount,
        canCreatePurpose: _user!.canCreateAccountPurpose,
        canEditPurpose: _user!.canEditAccountPurpose,
        canDeletePurpose: _user!.canDeleteAccountPurpose,
      ),
      4 => OptionalCoursesScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        canCreate: _user!.canCreateOptionalCourse,
        canEdit: _user!.canEditOptionalCourse,
        canDelete: _user!.canDeleteOptionalCourse,
        canManageEnrollment: _user!.canManageOptionalCourseEnrollment,
        canCollectFees: _user!.canCollectOptionalCourseFees,
        canViewReport: _user!.canViewOptionalCourseReport,
      ),
      2 => EnquiriesScreen(
        apiClient: widget.apiClient,
        token: widget.token,
        canCreate: _user!.canCreateEnquiry,
        canEdit: _user!.canEditEnquiry,
      ),
      _ => _ProfileTab(
        user: _user!,
        onLogout: _logout,
        onEdit: _editOwnProfile,
        onChangePassword: _changePassword,
      ),
    };
  }

  bool get _isTeacher =>
      _user?.roles.any((role) => role.trim().toLowerCase() == 'teacher') ??
      false;

  Future<void> _openClassTestsForSubject(TeacherSubjectInfo subject) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClassTestIndexScreen(
          apiClient: widget.apiClient,
          token: widget.token,
          initialClassName: subject.className,
          initialSubjectName: subject.subjectName,
        ),
      ),
    );
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final password = TextEditingController();
    final confirmation = TextEditingController();
    var saving = false;
    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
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
              onPressed: saving
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (current.text.isEmpty ||
                          password.text.length < 8 ||
                          password.text != confirmation.text) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Enter the current password and matching password of at least 8 characters.',
                            ),
                          ),
                        );
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        await widget.apiClient.changePassword(
                          widget.token,
                          currentPassword: current.text,
                          password: password.text,
                          passwordConfirmation: confirmation.text,
                        );
                        if (dialogContext.mounted)
                          Navigator.pop(dialogContext, true);
                      } on ApiException catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(error.message)),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save password'),
            ),
          ],
        ),
      ),
    );
    current.dispose();
    password.dispose();
    confirmation.dispose();
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed. Please login again.')),
      );
      await widget.onLoggedOut();
    }
  }

  Future<void> _editOwnProfile() async {
    final user = _user;
    if (user == null) return;
    final first = TextEditingController(text: user.fullName.split(' ').first);
    final last = TextEditingController(
      text: user.fullName.split(' ').skip(1).join(' '),
    );
    final email = TextEditingController(text: user.email ?? '');
    final phone = TextEditingController(text: user.phone ?? '');
    final address = TextEditingController(text: user.address ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: first,
                decoration: const InputDecoration(labelText: 'First name'),
              ),
              TextField(
                controller: last,
                decoration: const InputDecoration(labelText: 'Last name'),
              ),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              TextField(
                controller: address,
                decoration: const InputDecoration(labelText: 'Address'),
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
                await widget.apiClient.updateProfile(widget.token, {
                  'first_name': first.text.trim(),
                  'last_name': last.text.trim().isEmpty
                      ? null
                      : last.text.trim(),
                  'email': email.text.trim().isEmpty ? null : email.text.trim(),
                  'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                  'address': address.text.trim().isEmpty
                      ? null
                      : address.text.trim(),
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } on ApiException catch (error) {
                if (dialogContext.mounted)
                  ScaffoldMessenger.of(
                    dialogContext,
                  ).showSnackBar(SnackBar(content: Text(error.message)));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    first.dispose();
    last.dispose();
    email.dispose();
    phone.dispose();
    address.dispose();
    if (saved == true && mounted) {
      await _load();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully.')),
        );
    }
  }

  List<int> get _visibleTabs => [
    0,
    if (_user?.canViewAcademic == true) 1,
    if (_user?.canViewEnquiries == true) 2,
    if (_user?.canViewFees == true) 3,
    if (_user?.canViewOptionalCourses == true) 4,
    if (_user?.canViewAccounts == true) 5,
    6,
  ];
}

class _AppHeaderTitle extends StatelessWidget {
  const _AppHeaderTitle({
    required this.title,
    required this.loading,
    this.logoData,
    this.brandName,
  });

  final String title;
  final bool loading;
  final String? logoData;
  final String? brandName;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final showLogo = constraints.maxWidth >= 285;
      final showWorkspaceLabel = constraints.maxWidth >= 170;
      return Row(
        children: [
          if (showLogo) ...[
            logoData != null && logoData!.contains(',')
                ? Image.memory(
                    base64Decode(logoData!.split(',').last),
                    width: 104,
                    height: 40,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Image.asset(
                      'assets/branding/edusol-logo.png',
                      width: 104,
                      fit: BoxFit.contain,
                    ),
                  )
                : Image.asset(
                    'assets/branding/edusol-logo.png',
                    width: 104,
                    fit: BoxFit.contain,
                  ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showWorkspaceLabel) ...[
                  Text(
                    brandName?.isNotEmpty == true
                        ? brandName!
                        : 'ADMIN WORKSPACE',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (loading) ...[
                      const SizedBox(width: 8),
                      const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.dashboard,
    required this.onRefresh,
    required this.onNavigate,
    required this.canViewOptionalCourses,
  });

  final DashboardData dashboard;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onNavigate;
  final bool canViewOptionalCourses;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF263AA8), Color(0xFF4F6CF7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x263D5AF1),
                  blurRadius: 26,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Stack(
              children: [
                const Positioned(
                  right: -42,
                  top: -58,
                  child: _HeroOrb(size: 170, opacity: .10),
                ),
                const Positioned(
                  right: 52,
                  bottom: -52,
                  child: _HeroOrb(size: 116, opacity: .08),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Text(
                          'SCHOOL MANAGEMENT',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        dashboard.greeting,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dashboard.siteName,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          if (dashboard.teacherClasses.isNotEmpty ||
              dashboard.teacherSubjects.isNotEmpty) ...[
            _TeacherDashboardSections(
              dashboard: dashboard,
              onSubjectTap: (_) {},
            ),
            const SizedBox(height: 24),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  'Workspace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Quick access',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _WorkspaceShortcut(
                  label: 'Academic',
                  caption: 'Students',
                  icon: Icons.school_rounded,
                  color: const Color(0xFF3D5AF1),
                  background: const Color(0xFFEEF1FF),
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WorkspaceShortcut(
                  label: 'Fees',
                  caption: 'Collection',
                  icon: Icons.receipt_long_rounded,
                  color: const Color(0xFF0B9B8E),
                  background: const Color(0xFFE8F8F5),
                  onTap: () => onNavigate(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WorkspaceShortcut(
                  label: 'Accounts',
                  caption: 'Finance',
                  icon: Icons.account_balance_rounded,
                  color: const Color(0xFFD27B13),
                  background: const Color(0xFFFFF4DD),
                  onTap: () => onNavigate(5),
                ),
              ),
            ],
          ),
          if (canViewOptionalCourses) ...[
            const SizedBox(height: 10),
            _WorkspaceShortcut(
              label: 'Courses',
              caption: 'Batches, enrollments and course fees',
              icon: Icons.auto_stories_rounded,
              color: const Color(0xFF7A4BC2),
              background: const Color(0xFFF3ECFF),
              onTap: () => onNavigate(4),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Important summary',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  label: 'Students',
                  value: dashboard.studentCount.toString(),
                  icon: Icons.school_rounded,
                  color: const Color(0xFF3D5AF1),
                  background: const Color(0xFFEEF1FF),
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryMetric(
                  label: 'Accounts',
                  value: dashboard.accountCount.toString(),
                  icon: Icons.account_balance_rounded,
                  color: const Color(0xFFD27B13),
                  background: const Color(0xFFFFF4DD),
                  onTap: () => onNavigate(5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SummaryMetric(
            label: 'Fees collected this month',
            value: _money(dashboard.feesCollectedThisMonth),
            icon: Icons.payments_rounded,
            color: const Color(0xFF0B9B8E),
            background: const Color(0xFFE8F8F5),
            onTap: () => onNavigate(3),
          ),
          const SizedBox(height: 24),
          _ClassStudentChart(data: dashboard.studentsByClass),
        ],
      ),
    );
  }
}

class _TeacherDashboardTab extends StatelessWidget {
  const _TeacherDashboardTab({
    required this.dashboard,
    required this.onRefresh,
    required this.onNavigate,
    required this.canViewAcademic,
    required this.canEnterMarks,
    required this.canManageAttendance,
    required this.onSubjectTap,
  });

  final DashboardData dashboard;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onNavigate;
  final bool canViewAcademic;
  final bool canEnterMarks;
  final bool canManageAttendance;
  final ValueChanged<TeacherSubjectInfo> onSubjectTap;

  @override
  Widget build(BuildContext context) {
    final students = dashboard.teacherClasses.fold<int>(
      0,
      (total, item) => total + item.studentCount,
    );
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D5962), Color(0xFF159A91)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x24159591),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TEACHER WORKSPACE',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  dashboard.greeting,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Your classes and assigned subjects in one place',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xFFE3E9F2)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18),
                    child: Text(
                      'Teaching overview',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _TeacherMetric(
                          label: 'Classes',
                          value: '${dashboard.teacherClasses.length}',
                          icon: Icons.class_rounded,
                          color: const Color(0xFF3D5AF1),
                        ),
                      ),
                      const _MetricDivider(),
                      Expanded(
                        child: _TeacherMetric(
                          label: 'Subjects',
                          value: '${dashboard.teacherSubjects.length}',
                          icon: Icons.menu_book_rounded,
                          color: const Color(0xFF0B9B8E),
                        ),
                      ),
                      const _MetricDivider(),
                      Expanded(
                        child: _TeacherMetric(
                          label: 'Students',
                          value: '$students',
                          icon: Icons.groups_rounded,
                          color: const Color(0xFFD27B13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          _TeacherDashboardSections(
            dashboard: dashboard,
            onSubjectTap: onSubjectTap,
          ),
          if (dashboard.studentsByClass.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Student overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            _ClassStudentChart(data: dashboard.studentsByClass),
          ],
          if (canViewAcademic || canEnterMarks || canManageAttendance) ...[
            const SizedBox(height: 18),
            Text(
              'Quick actions',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (canViewAcademic)
                  OutlinedButton.icon(
                    onPressed: () => onNavigate(1),
                    icon: const Icon(Icons.groups_rounded),
                    label: const Text('My students'),
                  ),
                if (canEnterMarks)
                  OutlinedButton.icon(
                    onPressed: () => onNavigate(1),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('Enter marks'),
                  ),
                if (canManageAttendance)
                  OutlinedButton.icon(
                    onPressed: () => onNavigate(1),
                    icon: const Icon(Icons.fact_check_rounded),
                    label: const Text('Attendance'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TeacherMetric extends StatelessWidget {
  const _TeacherMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      const SizedBox(height: 9),
      Text(
        value,
        style: TextStyle(
          color: color,
          fontSize: 23,
          height: 1,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.grey.shade700,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 72, color: const Color(0xFFE3E9F2));
}

class _TeacherDashboardSections extends StatelessWidget {
  const _TeacherDashboardSections({
    required this.dashboard,
    required this.onSubjectTap,
  });

  final DashboardData dashboard;
  final ValueChanged<TeacherSubjectInfo> onSubjectTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (dashboard.teacherClasses.isNotEmpty) ...[
          Text('My Classes', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          ...dashboard.teacherClasses.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEEF1FF),
                  child: Icon(Icons.class_rounded, color: Color(0xFF3D5AF1)),
                ),
                title: Text('${item.className} · ${item.sectionName}'),
                subtitle: Text(item.yearName),
                trailing: Text(
                  '${item.studentCount} students',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
        if (dashboard.teacherSubjects.isNotEmpty) ...[
          if (dashboard.teacherClasses.isNotEmpty) const SizedBox(height: 12),
          Text('My Subjects', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          ...dashboard.teacherSubjects.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSubjectTap(item),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE8F8F5),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: Color(0xFF0B9B8E),
                    ),
                  ),
                  title: Text(item.subjectName),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.className} · ${item.sectionName} · ${item.yearName}',
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          _SubjectTestCountBadge(
                            label: 'CT',
                            count: item.ctCount,
                            color: const Color(0xFF3D5AF1),
                          ),
                          _SubjectTestCountBadge(
                            label: 'ST',
                            count: item.stCount,
                            color: const Color(0xFFD27B13),
                          ),
                          _SubjectExamStatusBadge(subject: item),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SubjectTestCountBadge extends StatelessWidget {
  const _SubjectTestCountBadge({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      '$label: $count',
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800),
    ),
  );
}

class _SubjectExamStatusBadge extends StatelessWidget {
  const _SubjectExamStatusBadge({required this.subject});

  final TeacherSubjectInfo subject;

  @override
  Widget build(BuildContext context) {
    final color = switch (subject.examStatus) {
      'Complete' => const Color(0xFF168A4A),
      'Partial' => const Color(0xFFD97706),
      'Pending' => const Color(0xFFD32F2F),
      _ => Colors.grey,
    };
    final label = subject.examCount == 0
        ? 'Exam: No Exam'
        : 'Exam: ${subject.examStatus} (${subject.examCompletedCount}/${subject.examCount})';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ClassStudentChart extends StatelessWidget {
  const _ClassStudentChart({required this.data});

  final List<ClassStudentCount> data;

  @override
  Widget build(BuildContext context) {
    final maxCount = data.fold<int>(
      0,
      (max, item) => item.studentCount > max ? item.studentCount : max,
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE3E9F2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_rounded, color: Color(0xFF3D5AF1)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Students by class',
                  style: TextStyle(
                    color: Color(0xFF172033),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const Text(
                'Current session',
                style: TextStyle(color: Color(0xFF667085), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (data.isEmpty)
            const Text(
              'No class-wise student data available.',
              style: TextStyle(color: Color(0xFF667085)),
            )
          else
            ...data.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      child: Text(
                        item.className,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF344054),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          minHeight: 12,
                          value: maxCount == 0
                              ? 0
                              : item.studentCount / maxCount,
                          backgroundColor: const Color(0xFFEEF1FF),
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFF4F6CF7),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 28,
                      child: Text(
                        item.studentCount.toString(),
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: Color(0xFF172033),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroOrb extends StatelessWidget {
  const _HeroOrb({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
      border: Border.all(color: Colors.white.withValues(alpha: opacity)),
    ),
  );
}

class _WorkspaceShortcut extends StatelessWidget {
  const _WorkspaceShortcut({
    required this.label,
    required this.caption,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String label;
  final String caption;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 10, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 13),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    ),
  );
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF667085),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 13, color: color),
          ],
        ),
      ),
    ),
  );
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.user,
    required this.onLogout,
    required this.onEdit,
    required this.onChangePassword,
  });

  final AppUser user;
  final VoidCallback onLogout;
  final VoidCallback onEdit;
  final VoidCallback onChangePassword;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF172033), Color(0xFF344267)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x20172033),
                blurRadius: 26,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .18),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  user.fullName.isEmpty
                      ? '?'
                      : user.fullName.substring(0, 1).toUpperCase(),
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(color: Colors.white),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '@${user.username}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    if (user.roles.isNotEmpty) ...[
                      const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          user.roles.first.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onEdit,
                color: Colors.white,
                tooltip: 'Edit profile',
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Account details', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              _ProfileRow(
                icon: Icons.badge_outlined,
                label: 'Role',
                value: user.roles.join(', '),
              ),
              _ProfileRow(
                icon: Icons.email_outlined,
                label: 'Email',
                value: user.email,
              ),
              _ProfileRow(
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: user.phone,
              ),
              _ProfileRow(
                icon: Icons.location_on_outlined,
                label: 'Address',
                value: user.address,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit profile'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => onChangePassword(),
          icon: const Icon(Icons.lock_outline_rounded),
          label: const Text('Change password'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
          ),
        ),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.icon, required this.label, this.value});

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value?.isNotEmpty == true ? value! : 'Not provided'),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 52,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

String _money(double value) => '৳${value.toStringAsFixed(2)}';
