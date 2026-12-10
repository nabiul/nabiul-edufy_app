class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.username,
    required this.roles,
    required this.permissions,
    required this.abilities,
    this.email,
    this.phone,
    this.address,
    this.image,
  });

  final int id;
  final String fullName;
  final String username;
  final String? email;
  final String? phone;
  final String? address;
  final String? image;
  final List<String> roles;
  final List<String> permissions;
  final Map<String, bool> abilities;

  bool get isPrivileged => roles.any(
    (role) => const {
      'developer',
      'super admin',
      'master',
      'global',
    }.contains(role.trim().toLowerCase()),
  );

  /// Uses the same permission names configured in the web application.
  bool hasPermission(String permission) =>
      isPrivileged || permissions.any((item) => item.trim() == permission);

  bool get isPortalUser => abilities['portal_access'] ?? false;
  bool get canEditPortalProfile => abilities['portal_profile_edit'] ?? false;

  bool get canCollectFees => hasPermission('fee collection');
  bool get canCreateDeposit => hasPermission('deposit create');
  bool get canCreateWithdrawal => hasPermission('withdraw create');
  bool get canCreateTransfer => hasPermission('transfer create');
  bool get canCreateFeePurpose => hasPermission('fee purpose create');
  bool get canEditFeePurpose => hasPermission('fee purpose edit');
  bool get canDeleteFeePurpose => hasPermission('fee purpose delete');
  bool get canCreateFeeTemplate => hasPermission('fee setup create');
  bool get canEditFeeTemplate => hasPermission('fee setup edit');
  bool get canDeleteFeeTemplate => hasPermission('fee setup delete');
  bool get canViewOptionalCourses => hasPermission('optional course view');
  bool get canCreateOptionalCourse => hasPermission('optional course create');
  bool get canEditOptionalCourse => hasPermission('optional course edit');
  bool get canDeleteOptionalCourse => hasPermission('optional course delete');
  bool get canManageOptionalCourseEnrollment =>
      hasPermission('optional course enrollment');
  bool get canCollectOptionalCourseFees =>
      hasPermission('optional course fee collection');
  bool get canViewOptionalCourseReport =>
      hasPermission('optional course report');
  bool get canManageFees =>
      canCreateFeePurpose ||
      canEditFeePurpose ||
      canDeleteFeePurpose ||
      canCreateFeeTemplate ||
      canEditFeeTemplate ||
      canDeleteFeeTemplate;
  bool get canCreateAccount => hasPermission('bank create');
  bool get canEditAccount => hasPermission('bank edit');
  bool get canDeleteAccount => hasPermission('bank delete');
  bool get canCreateAccountPurpose => hasPermission('purpose create');
  bool get canEditAccountPurpose => hasPermission('purpose edit');
  bool get canDeleteAccountPurpose => hasPermission('purpose delete');
  bool get canManageAccounts =>
      canCreateAccount ||
      canEditAccount ||
      canDeleteAccount ||
      canCreateAccountPurpose ||
      canEditAccountPurpose ||
      canDeleteAccountPurpose;
  bool get canCreateStudent => hasPermission('student create');
  bool get canViewAcademic =>
      isPrivileged ||
      [
        'class view',
        'section view',
        'student view',
        'mark entry',
        'attendance',
        'routine view',
      ].any(hasPermission);
  bool get canViewFees =>
      isPrivileged ||
      [
        'fee collection',
        'fee setup view',
        'fee report',
      ].any(hasPermission);
  bool get canViewAccounts =>
      isPrivileged ||
      [
        'bank view',
        'deposit view',
        'withdraw view',
        'transfer view',
      ].any(hasPermission);
  bool get canViewEnquiries => hasPermission('enquiry view');
  bool get canEnterMarks => hasPermission('mark entry');
  bool get canUpdateMarks => hasPermission('mark update');
  bool get canViewTranscript => hasPermission('transcript');
  bool get canEditStudent => hasPermission('student edit');
  bool get canManageAttendance => hasPermission('attendance');
  bool get canManageSessions => isPrivileged;
  bool get canCreateClass => hasPermission('class create');
  bool get canEditClass => hasPermission('class edit');
  bool get canCreateSection => hasPermission('section create');
  bool get canEditSection => hasPermission('section edit');
  bool get canPromoteStudent => hasPermission('promotion create');
  bool get canTransferStudent => hasPermission('student edit');
  bool get canManageAcademicSetup =>
      canManageSessions ||
      canCreateClass ||
      canEditClass ||
      canCreateSection ||
      canEditSection;
  bool get canViewEnquiry => hasPermission('enquiry view');
  bool get canCreateEnquiry => hasPermission('enquiry create');
  bool get canEditEnquiry => hasPermission('enquiry edit');

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as int,
    fullName: _normalizeName(json['full_name'] as String? ?? ''),
    username: json['username'] as String? ?? '',
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    address: json['address'] as String?,
    image: json['image'] as String?,
    roles: (json['roles'] as List<dynamic>? ?? const [])
        .map((role) => role.toString())
        .toList(),
    permissions: (json['permissions'] as List<dynamic>? ?? const [])
        .map((permission) => permission.toString())
        .toList(),
    abilities: (json['abilities'] as Map<String, dynamic>? ?? const {}).map(
      (key, value) => MapEntry(key, value == true),
    ),
  );

  static String _normalizeName(String value) {
    final name = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    final words = name.split(' ');
    if (words.length.isEven) {
      final half = words.length ~/ 2;
      final first = words.sublist(0, half).join(' ');
      final second = words.sublist(half).join(' ');
      if (first.isNotEmpty && first.toLowerCase() == second.toLowerCase()) {
        return first;
      }
    }
    return name;
  }
}
