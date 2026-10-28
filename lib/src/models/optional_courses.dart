double _courseDouble(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;

class OptionalCourse {
  const OptionalCourse({
    required this.id,
    required this.name,
    this.description,
    this.durationMonths,
    this.status = 'active',
    this.batchCount = 0,
    this.enrollmentCount = 0,
    this.feePlans = const [],
  });

  final int id;
  final String name;
  final String? description;
  final int? durationMonths;
  final String status;
  final int batchCount;
  final int enrollmentCount;
  final List<CourseFeePlan> feePlans;

  factory OptionalCourse.fromJson(Map<String, dynamic> json) => OptionalCourse(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String? ?? '',
    description: json['description'] as String?,
    durationMonths: (json['duration_months'] as num?)?.toInt(),
    status: json['status'] as String? ?? 'active',
    batchCount: (json['batches_count'] as num?)?.toInt() ?? 0,
    enrollmentCount: (json['enrollments_count'] as num?)?.toInt() ?? 0,
    feePlans: (json['fee_plans'] as List<dynamic>? ?? const [])
        .map((item) => CourseFeePlan.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class CourseBatch {
  const CourseBatch({
    required this.id,
    required this.courseId,
    required this.name,
    this.schedule,
    this.room,
    this.status = 'active',
    this.enrollmentCount = 0,
    this.capacity,
  });

  final int id;
  final int courseId;
  final String name;
  final String? schedule;
  final String? room;
  final String status;
  final int enrollmentCount;
  final int? capacity;

  factory CourseBatch.fromJson(Map<String, dynamic> json) => CourseBatch(
    id: (json['id'] as num).toInt(),
    courseId: (json['course_id'] as num?)?.toInt() ?? 0,
    name: json['name'] as String? ?? '',
    schedule: json['schedule'] as String?,
    room: json['room'] as String?,
    status: json['status'] as String? ?? 'active',
    enrollmentCount: (json['enrollments_count'] as num?)?.toInt() ?? 0,
    capacity: (json['capacity'] as num?)?.toInt(),
  );
}

class CourseFeePlan {
  const CourseFeePlan({
    required this.id,
    required this.courseId,
    required this.feeType,
    required this.amount,
  });

  final int id;
  final int courseId;
  final String feeType;
  final double amount;

  factory CourseFeePlan.fromJson(Map<String, dynamic> json) => CourseFeePlan(
    id: (json['id'] as num).toInt(),
    courseId: (json['course_id'] as num?)?.toInt() ?? 0,
    feeType: json['fee_type'] as String? ?? 'monthly',
    amount: _courseDouble(json['amount']),
  );
}

class CourseEnrollment {
  const CourseEnrollment({
    required this.id,
    required this.studentId,
    required this.courseId,
    required this.status,
    this.courseName = '',
    this.studentName = '',
    this.registrationNo = '',
    this.batchId,
    this.batchName,
    this.feePlan,
    this.enrolledOn,
  });

  final int id;
  final int studentId;
  final int courseId;
  final String status;
  final String courseName;
  final String studentName;
  final String registrationNo;
  final int? batchId;
  final String? batchName;
  final CourseFeePlan? feePlan;
  final String? enrolledOn;

  factory CourseEnrollment.fromJson(Map<String, dynamic> json) {
    final student = json['student'] as Map<String, dynamic>? ?? const {};
    final course = json['course'] as Map<String, dynamic>? ?? const {};
    final batch = json['batch'] as Map<String, dynamic>?;
    final feePlan = json['fee_plan'] as Map<String, dynamic>?;
    return CourseEnrollment(
      id: (json['id'] as num).toInt(),
      studentId: (json['student_id'] as num?)?.toInt() ?? 0,
      courseId: (json['course_id'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'active',
      courseName: course['name'] as String? ?? '',
      studentName: student['name_english'] as String? ?? '',
      registrationNo: student['registration_no'] as String? ?? '',
      batchId: (json['batch_id'] as num?)?.toInt(),
      batchName: batch?['name'] as String?,
      feePlan: feePlan == null ? null : CourseFeePlan.fromJson(feePlan),
      enrolledOn: json['enrolled_on'] as String?,
    );
  }
}

class CourseStudentSearchResult {
  const CourseStudentSearchResult({
    required this.id,
    required this.name,
    required this.registrationNo,
    this.banglaName,
    this.phone,
    this.levelName,
    this.sectionName,
    this.rollNo,
  });

  final int id;
  final String name;
  final String registrationNo;
  final String? banglaName;
  final String? phone;
  final String? levelName;
  final String? sectionName;
  final int? rollNo;

  String get academic => [
    if (levelName?.isNotEmpty == true) levelName!,
    if (sectionName?.isNotEmpty == true) sectionName!,
    if (rollNo != null) 'Roll $rollNo',
  ].join(' • ');

  factory CourseStudentSearchResult.fromJson(Map<String, dynamic> json) =>
      CourseStudentSearchResult(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String? ?? '',
        registrationNo: json['registration_no'] as String? ?? '',
        banglaName: json['bangla_name'] as String?,
        phone: json['phone'] as String?,
        levelName: json['level_name'] as String?,
        sectionName: json['section_name'] as String?,
        rollNo: (json['roll_no'] as num?)?.toInt(),
      );
}

class CourseFeeStatus {
  const CourseFeeStatus({
    required this.period,
    required this.label,
    required this.amount,
    required this.paidAmount,
    required this.due,
    required this.status,
  });

  final String period;
  final String label;
  final double amount;
  final double paidAmount;
  final double due;
  final String status;

  bool get isDue => due > 0;

  factory CourseFeeStatus.fromJson(Map<String, dynamic> json) =>
      CourseFeeStatus(
        period: json['period'] as String? ?? '',
        label: json['label'] as String? ?? '',
        amount: _courseDouble(json['amount']),
        paidAmount: _courseDouble(json['paid_amount']),
        due: _courseDouble(json['due']),
        status: json['status'] as String? ?? 'unpaid',
      );
}

class CourseEnrollmentFees {
  const CourseEnrollmentFees({
    required this.year,
    required this.enrollment,
    required this.fees,
  });

  final int year;
  final CourseEnrollment enrollment;
  final List<CourseFeeStatus> fees;

  factory CourseEnrollmentFees.fromJson(Map<String, dynamic> json) =>
      CourseEnrollmentFees(
        year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
        enrollment: CourseEnrollment.fromJson(
          json['enrollment'] as Map<String, dynamic>,
        ),
        fees: (json['fees'] as List<dynamic>? ?? const [])
            .map(
              (item) => CourseFeeStatus.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
}

class CourseReceiptItem {
  const CourseReceiptItem({
    required this.period,
    required this.label,
    required this.amount,
    this.voucherNumber,
  });

  final String period;
  final String label;
  final double amount;
  final String? voucherNumber;

  factory CourseReceiptItem.fromJson(Map<String, dynamic> json) =>
      CourseReceiptItem(
        period: json['period'] as String? ?? '',
        label: json['label'] as String? ?? '',
        amount: _courseDouble(json['amount']),
        voucherNumber: json['voucher_number'] as String?,
      );
}

class CourseCollectionReceipt {
  const CourseCollectionReceipt({
    required this.reference,
    required this.studentName,
    required this.registrationNo,
    required this.courseName,
    required this.total,
    required this.items,
    this.account,
    this.paymentMethod,
    this.paidAt,
    this.receivedBy,
  });

  final String reference;
  final String studentName;
  final String registrationNo;
  final String courseName;
  final double total;
  final List<CourseReceiptItem> items;
  final String? account;
  final String? paymentMethod;
  final String? paidAt;
  final String? receivedBy;

  factory CourseCollectionReceipt.fromJson(Map<String, dynamic> json) =>
      CourseCollectionReceipt(
        reference: json['reference'] as String? ?? '',
        studentName: json['student_name'] as String? ?? '',
        registrationNo: json['registration_no'] as String? ?? '',
        courseName: json['course_name'] as String? ?? '',
        total: _courseDouble(json['total']),
        account: json['account'] as String?,
        paymentMethod: json['payment_method'] as String?,
        paidAt: json['paid_at'] as String?,
        receivedBy: json['received_by'] as String?,
        items: (json['items'] as List<dynamic>? ?? const [])
            .map(
              (item) =>
                  CourseReceiptItem.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
}

class CourseReport {
  const CourseReport({
    required this.invoiceCount,
    required this.expected,
    required this.collected,
    required this.due,
    required this.paidCount,
    required this.partialCount,
    required this.unpaidCount,
  });

  final int invoiceCount;
  final double expected;
  final double collected;
  final double due;
  final int paidCount;
  final int partialCount;
  final int unpaidCount;

  factory CourseReport.fromJson(Map<String, dynamic> json) => CourseReport(
    invoiceCount: (json['invoice_count'] as num?)?.toInt() ?? 0,
    expected: _courseDouble(json['expected']),
    collected: _courseDouble(json['collected']),
    due: _courseDouble(json['due']),
    paidCount: (json['paid_count'] as num?)?.toInt() ?? 0,
    partialCount: (json['partial_count'] as num?)?.toInt() ?? 0,
    unpaidCount: (json['unpaid_count'] as num?)?.toInt() ?? 0,
  );
}
