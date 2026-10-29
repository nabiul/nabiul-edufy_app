import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nabiul_edufy_app/src/models/accounts.dart';
import 'package:nabiul_edufy_app/src/models/academic.dart';
import 'package:nabiul_edufy_app/src/models/optional_courses.dart';
import 'package:nabiul_edufy_app/src/screens/academic_screen.dart';
import 'package:nabiul_edufy_app/src/services/api_client.dart';

void main() {
  testWidgets('student profile shows optional course and opens collection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final apiClient = _StudentProfileApiClient();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AcademicScreen(
            apiClient: apiClient,
            token: 'token',
            canCreateStudent: false,
            canEditStudent: false,
            canManageAttendance: false,
            canManageSessions: false,
            canCreateClass: false,
            canEditClass: false,
            canCreateSection: false,
            canEditSection: false,
            canPromoteStudent: false,
            canTransferStudent: false,
            canViewOptionalCourses: true,
            canManageOptionalCourseEnrollment: true,
            canCollectOptionalCourseFees: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nabiul Amin'));
    await tester.pumpAndSettle();

    expect(apiClient.requestedStudentId, 12);
    expect(find.text('Optional courses'), findsOneWidget);
    expect(find.text('Spoken English'), findsOneWidget);
    await tester.ensureVisible(find.text('Enroll in optional course'));
    await tester.tap(find.text('Enroll in optional course'));
    await tester.pumpAndSettle();

    expect(find.text('Computer Basics'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Enroll'));
    await tester.pumpAndSettle();

    expect(apiClient.enrolledCourseId, 8);
    expect(find.text('Computer Basics'), findsOneWidget);
    await tester.ensureVisible(find.text('Collect course fee').first);
    await tester.tap(find.text('Collect course fee').first);
    await tester.pumpAndSettle();

    expect(find.text('Collect optional course fee'), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _StudentProfileApiClient extends ApiClient {
  int? requestedStudentId;
  int? enrolledCourseId;

  static const _student = StudentDetails(
    id: 12,
    registrationNo: 'ST-12',
    name: 'Nabiul Amin',
    cycles: [],
    transferHistory: [],
  );

  static const _plan = CourseFeePlan(
    id: 5,
    courseId: 7,
    feeType: 'monthly',
    amount: 1000,
  );

  static const _enrollment = CourseEnrollment(
    id: 9,
    studentId: 12,
    courseId: 7,
    status: 'active',
    courseName: 'Spoken English',
    studentName: 'Nabiul Amin',
    registrationNo: 'ST-12',
    batchId: 3,
    batchName: 'Morning batch',
    feePlan: _plan,
    enrolledOn: '2026-10-01',
  );

  static const _computerPlan = CourseFeePlan(
    id: 6,
    courseId: 8,
    feeType: 'one_time',
    amount: 2500,
  );

  static const _computerEnrollment = CourseEnrollment(
    id: 10,
    studentId: 12,
    courseId: 8,
    status: 'active',
    courseName: 'Computer Basics',
    studentName: 'Nabiul Amin',
    registrationNo: 'ST-12',
    batchId: 4,
    batchName: 'Weekend batch',
    feePlan: _computerPlan,
    enrolledOn: '2026-10-30',
  );

  @override
  Future<AcademicSummary> academicSummary(String token) async =>
      const AcademicSummary(
        studentCount: 1,
        levelCount: 1,
        sectionCount: 1,
        currentYear: AcademicOption(id: 1, name: '2026', isCurrent: true),
      );

  @override
  Future<List<AcademicOption>> academicYears(String token) async => const [
    AcademicOption(id: 1, name: '2026', isCurrent: true),
  ];

  @override
  Future<List<AcademicOption>> academicLevels(String token) async => const [
    AcademicOption(id: 1, name: 'Class 8'),
  ];

  @override
  Future<AcademicStudentsPage> academicStudentsPage(
    String token, {
    int? yearId,
    int? levelId,
    int? sectionId,
    String? search,
    int page = 1,
  }) async => const AcademicStudentsPage(
    students: [
      StudentSummary(
        id: 12,
        registrationNo: 'ST-12',
        name: 'Nabiul Amin',
        yearName: '2026',
        levelName: 'Class 8',
        sectionName: 'A',
        rollNo: 4,
      ),
    ],
    page: 1,
    lastPage: 1,
  );

  @override
  Future<StudentDetails> academicStudent(String token, int studentId) async =>
      _student;

  @override
  Future<List<CourseEnrollment>> courseEnrollments(
    String token, {
    int? courseId,
    int? studentId,
    String? status,
  }) async {
    requestedStudentId = studentId;
    return enrolledCourseId == null
        ? const [_enrollment]
        : const [_enrollment, _computerEnrollment];
  }

  @override
  Future<List<OptionalCourse>> optionalCourses(String token) async => const [
    OptionalCourse(id: 7, name: 'Spoken English'),
    OptionalCourse(id: 8, name: 'Computer Basics'),
  ];

  @override
  Future<List<CourseBatch>> optionalCourseBatches(
    String token,
    int courseId,
  ) async => const [
    CourseBatch(id: 4, courseId: 8, name: 'Weekend batch', capacity: 20),
  ];

  @override
  Future<List<CourseFeePlan>> optionalCourseFeePlans(
    String token,
    int courseId,
  ) async => const [_computerPlan];

  @override
  Future<void> enrollStudentInCourse(
    String token, {
    required int studentId,
    required int courseId,
    int? batchId,
    int? feePlanId,
    String? enrolledOn,
  }) async {
    enrolledCourseId = courseId;
  }

  @override
  Future<List<AccountData>> accounts(String token) async => const [
    AccountData(
      id: 2,
      bankName: 'Cash',
      openingBalance: 0,
      currentBalance: 5000,
    ),
  ];

  @override
  Future<CourseEnrollmentFees> optionalCourseEnrollmentFees(
    String token,
    int enrollmentId, {
    required int year,
  }) async => CourseEnrollmentFees(
    year: year,
    enrollment: _enrollment,
    fees: const [
      CourseFeeStatus(
        period: '2026-10',
        label: 'October 2026',
        amount: 1000,
        paidAmount: 0,
        due: 1000,
        status: 'unpaid',
      ),
    ],
  );
}
