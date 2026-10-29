import 'package:flutter_test/flutter_test.dart';
import 'package:nabiul_edufy_app/src/models/app_user.dart';

void main() {
  AppUser userWith(
    Map<String, bool> abilities, {
    List<String> roles = const [],
  }) => AppUser.fromJson({
    'id': 1,
    'full_name': 'Permission User',
    'username': 'permission-user',
    'roles': roles,
    'abilities': abilities,
  });

  test('regular fee permissions do not grant optional course access', () {
    final user = userWith({
      'collect_fees': true,
      'create_fee_template': true,
      'edit_student': true,
    });

    expect(user.canViewOptionalCourses, isFalse);
    expect(user.canCreateOptionalCourse, isFalse);
    expect(user.canManageOptionalCourseEnrollment, isFalse);
    expect(user.canCollectOptionalCourseFees, isFalse);
  });

  test('optional course abilities are mapped independently', () {
    final user = userWith({
      'view_optional_courses': true,
      'create_optional_course': true,
      'edit_optional_course': true,
      'delete_optional_course': true,
      'manage_optional_course_enrollment': true,
      'collect_optional_course_fees': true,
      'view_optional_course_report': true,
    });

    expect(user.canViewOptionalCourses, isTrue);
    expect(user.canCreateOptionalCourse, isTrue);
    expect(user.canEditOptionalCourse, isTrue);
    expect(user.canDeleteOptionalCourse, isTrue);
    expect(user.canManageOptionalCourseEnrollment, isTrue);
    expect(user.canCollectOptionalCourseFees, isTrue);
    expect(user.canViewOptionalCourseReport, isTrue);
  });

  for (final role in ['developer', 'global', 'master', 'super admin']) {
    test('$role role receives all optional course access in the app', () {
      final user = userWith(const {}, roles: [role]);

      expect(user.canViewOptionalCourses, isTrue);
      expect(user.canCreateOptionalCourse, isTrue);
      expect(user.canEditOptionalCourse, isTrue);
      expect(user.canDeleteOptionalCourse, isTrue);
      expect(user.canManageOptionalCourseEnrollment, isTrue);
      expect(user.canCollectOptionalCourseFees, isTrue);
      expect(user.canViewOptionalCourseReport, isTrue);
    });
  }
}
