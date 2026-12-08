import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nabiul_edufy_app/src/models/app_user.dart';
import 'package:nabiul_edufy_app/src/models/dashboard_data.dart';
import 'package:nabiul_edufy_app/src/models/optional_courses.dart';
import 'package:nabiul_edufy_app/src/screens/home_screen.dart';
import 'package:nabiul_edufy_app/src/services/api_client.dart';

void main() {
  testWidgets('optional courses header fits on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          apiClient: _HomeApiClient(),
          token: 'token',
          onLoggedOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Courses'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Optional Courses'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -360));
    await tester.pumpAndSettle();
    expect(find.text('Spoken English'), findsOneWidget);
    await tester.tap(find.text('Spoken English'));
    await tester.pumpAndSettle();

    final tabs = find.byType(TabBar);
    expect(
      find.descendant(of: tabs, matching: find.text('Setup')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tabs, matching: find.text('Students')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tabs, matching: find.text('Report')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: tabs, matching: find.text('Students')),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('Nabiul Amin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _HomeApiClient extends ApiClient {
  @override
  Future<AppUser> me(String token) async => const AppUser(
    id: 1,
    fullName: 'Developer',
    username: 'developer',
    roles: ['developer'],
    permissions: [],
    abilities: {},
  );

  @override
  Future<DashboardData> dashboard(String token) async => const DashboardData(
    greeting: 'Welcome',
    siteName: 'EDUSOL',
    noticeCount: 0,
    latestNotices: [],
  );

  @override
  Future<List<OptionalCourse>> optionalCourses(String token) async => const [
    OptionalCourse(
      id: 7,
      name: 'Spoken English',
      description: 'Practical communication for everyday confidence.',
      durationMonths: 6,
      batchCount: 2,
      enrollmentCount: 24,
    ),
  ];

  @override
  Future<List<CourseBatch>> optionalCourseBatches(
    String token,
    int courseId,
  ) async => const [];

  @override
  Future<List<CourseFeePlan>> optionalCourseFeePlans(
    String token,
    int courseId,
  ) async => const [];

  @override
  Future<List<CourseEnrollment>> courseEnrollments(
    String token, {
    int? courseId,
    int? studentId,
    String? status,
  }) async => const [
    CourseEnrollment(
      id: 9,
      studentId: 12,
      courseId: 7,
      status: 'active',
      studentName: 'Nabiul Amin',
      registrationNo: 'ST-12',
      batchId: 3,
      batchName: 'Morning batch',
      enrolledOn: '2026-10-01',
      feePlan: CourseFeePlan(
        id: 5,
        courseId: 7,
        feeType: 'monthly',
        amount: 1000,
      ),
    ),
  ];

  @override
  Future<CourseReport> courseReport(
    String token, {
    int? courseId,
    int? year,
  }) async => const CourseReport(
    invoiceCount: 0,
    expected: 0,
    collected: 0,
    due: 0,
    paidCount: 0,
    partialCount: 0,
    unpaidCount: 0,
  );
}
