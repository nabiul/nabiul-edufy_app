import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nabiul_edufy_app/src/config/api_config.dart';
import 'package:nabiul_edufy_app/src/services/api_client.dart';

void main() {
  setUp(() => ApiConfig.setBaseUrl('https://school.test/api/v1'));
  tearDown(() => ApiConfig.setBaseUrl(null));

  test('optional course student search parses academic information', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/course-enrollments/students/search');
      expect(request.url.queryParameters['q'], 'Nabiul');
      expect(request.headers['authorization'], 'Bearer token');
      return http.Response(
        jsonEncode({
          'data': [
            {
              'id': 12,
              'name': 'Nabiul Amin',
              'registration_no': 'ST-12',
              'phone': '01700000000',
              'level_name': 'Class 8',
              'section_name': 'A',
              'roll_no': 4,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final students = await ApiClient(
      client: client,
    ).searchOptionalCourseStudents('token', 'Nabiul');

    expect(students, hasLength(1));
    expect(students.first.registrationNo, 'ST-12');
    expect(students.first.academic, 'Class 8 • A • Roll 4');
  });

  test('batch create sends the Laravel API fields correctly', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/courses/7/batches');
      expect(request.headers['authorization'], 'Bearer token');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body, {
        'name': 'Morning batch',
        'schedule': 'Saturday 10:00 AM',
        'room': '201',
        'status': 'active',
        'capacity': 25,
      });
      return http.Response(
        jsonEncode({
          'message': 'Course batch created successfully.',
          'data': {'id': 3, 'course_id': 7, ...body},
        }),
        201,
        headers: {'content-type': 'application/json'},
      );
    });

    await ApiClient(client: client).saveOptionalCourseBatch(
      'token',
      courseId: 7,
      name: 'Morning batch',
      schedule: 'Saturday 10:00 AM',
      room: '201',
      capacity: 25,
    );
  });

  test(
    'student profile requests only that student course enrollments',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/course-enrollments');
        expect(request.url.queryParameters['student_id'], '12');
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 9,
                'student_id': 12,
                'course_id': 7,
                'status': 'active',
                'course': {'id': 7, 'name': 'Spoken English'},
                'batch': {'id': 3, 'name': 'Morning batch'},
                'fee_plan': {
                  'id': 5,
                  'course_id': 7,
                  'fee_type': 'monthly',
                  'amount': 1000,
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final enrollments = await ApiClient(
        client: client,
      ).courseEnrollments('token', studentId: 12);

      expect(enrollments, hasLength(1));
      expect(enrollments.single.courseName, 'Spoken English');
      expect(enrollments.single.feePlan?.amount, 1000);
    },
  );

  test('multi-month collection sends periods and parses receipt', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/course-enrollments/9/payments');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['periods'], ['2026-09', '2026-10']);
      expect(body['account_id'], 3);
      expect(body['payment_method'], 'cash');
      return http.Response(
        jsonEncode({
          'data': {
            'reference': 'OC-123',
            'student_name': 'Nabiul Amin',
            'registration_no': 'ST-12',
            'course_name': 'Spoken English',
            'account': 'Cash',
            'payment_method': 'cash',
            'paid_at': '2026-10-17T10:00:00+06:00',
            'total': 2000,
            'items': [
              {'period': '2026-09', 'label': 'September 2026', 'amount': 1000},
              {'period': '2026-10', 'label': 'October 2026', 'amount': 1000},
            ],
          },
        }),
        201,
        headers: {'content-type': 'application/json'},
      );
    });

    final receipt = await ApiClient(client: client).collectOptionalCourseFees(
      'token',
      enrollmentId: 9,
      periods: ['2026-09', '2026-10'],
      accountId: 3,
      paymentMethod: 'cash',
    );

    expect(receipt.reference, 'OC-123');
    expect(receipt.total, 2000);
    expect(receipt.items, hasLength(2));
  });

  test('enrollment fee status parses due and paid months', () async {
    final client = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'data': {
            'year': 2026,
            'enrollment': {
              'id': 9,
              'student_id': 12,
              'course_id': 2,
              'status': 'active',
              'student': {
                'name_english': 'Nabiul Amin',
                'registration_no': 'ST-12',
              },
              'course': {'name': 'Spoken English'},
            },
            'fees': [
              {
                'period': '2026-09',
                'label': 'September 2026',
                'amount': 1000,
                'paid_amount': 1000,
                'due': 0,
                'status': 'paid',
              },
              {
                'period': '2026-10',
                'label': 'October 2026',
                'amount': 1000,
                'paid_amount': 0,
                'due': 1000,
                'status': 'unpaid',
              },
            ],
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );

    final status = await ApiClient(
      client: client,
    ).optionalCourseEnrollmentFees('token', 9, year: 2026);

    expect(status.year, 2026);
    expect(status.enrollment.registrationNo, 'ST-12');
    expect(status.fees.first.isDue, isFalse);
    expect(status.fees.last.due, 1000);
  });
}
