import 'notice.dart';

class DashboardData {
  const DashboardData({
    required this.greeting,
    required this.siteName,
    required this.noticeCount,
    required this.latestNotices,
    this.logoData,
    this.studentCount = 0,
    this.accountCount = 0,
    this.feesCollectedThisMonth = 0,
    this.studentsByClass = const [],
    this.teacherClasses = const [],
    this.teacherSubjects = const [],
  });

  final String greeting;
  final String siteName;
  final int noticeCount;
  final List<NoticeItem> latestNotices;
  final String? logoData;
  final int studentCount;
  final int accountCount;
  final double feesCollectedThisMonth;
  final List<ClassStudentCount> studentsByClass;
  final List<TeacherClassInfo> teacherClasses;
  final List<TeacherSubjectInfo> teacherSubjects;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final site = json['site'] as Map<String, dynamic>? ?? const {};
    return DashboardData(
      greeting: json['greeting'] as String? ?? 'Welcome back',
      siteName: site['site_name'] as String? ?? 'EDUSOL',
      logoData: site['logo'] as String?,
      noticeCount: json['notice_count'] as int? ?? 0,
      latestNotices: (json['latest_notices'] as List<dynamic>? ?? const [])
          .map((item) => NoticeItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      studentCount: (json['student_count'] as num?)?.toInt() ?? 0,
      accountCount: (json['account_count'] as num?)?.toInt() ?? 0,
      feesCollectedThisMonth:
          (json['fees_collected_this_month'] as num?)?.toDouble() ?? 0,
      studentsByClass: (json['students_by_class'] as List<dynamic>? ?? const [])
          .map(
            (item) => ClassStudentCount.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      teacherClasses: (json['teacher_classes'] as List<dynamic>? ?? const [])
          .map(
            (item) => TeacherClassInfo.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      teacherSubjects: (json['teacher_subjects'] as List<dynamic>? ?? const [])
          .map(
            (item) => TeacherSubjectInfo.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class TeacherClassInfo {
  const TeacherClassInfo({
    required this.yearName,
    required this.className,
    required this.sectionName,
    required this.studentCount,
  });

  final String yearName;
  final String className;
  final String sectionName;
  final int studentCount;

  factory TeacherClassInfo.fromJson(Map<String, dynamic> json) =>
      TeacherClassInfo(
        yearName: json['year_name'] as String? ?? '',
        className: json['class_name'] as String? ?? '',
        sectionName: json['section_name'] as String? ?? '',
        studentCount: (json['student_count'] as num?)?.toInt() ?? 0,
      );
}

class TeacherSubjectInfo {
  const TeacherSubjectInfo({
    required this.yearName,
    required this.className,
    required this.sectionName,
    required this.subjectName,
    this.ctCount = 0,
    this.stCount = 0,
    this.examCount = 0,
    this.examCompletedCount = 0,
    this.examStatus = 'No Exam',
  });

  final String yearName;
  final String className;
  final String sectionName;
  final String subjectName;
  final int ctCount;
  final int stCount;
  final int examCount;
  final int examCompletedCount;
  final String examStatus;

  factory TeacherSubjectInfo.fromJson(Map<String, dynamic> json) =>
      TeacherSubjectInfo(
        yearName: json['year_name'] as String? ?? '',
        className: json['class_name'] as String? ?? '',
        sectionName: json['section_name'] as String? ?? '',
        subjectName: json['subject_name'] as String? ?? '',
        ctCount: (json['ct_count'] as num?)?.toInt() ?? 0,
        stCount: (json['st_count'] as num?)?.toInt() ?? 0,
        examCount: (json['exam_count'] as num?)?.toInt() ?? 0,
        examCompletedCount:
            (json['exam_completed_count'] as num?)?.toInt() ?? 0,
        examStatus: json['exam_status'] as String? ?? 'No Exam',
      );
}

class ClassStudentCount {
  const ClassStudentCount({
    required this.className,
    required this.studentCount,
  });

  final String className;
  final int studentCount;

  factory ClassStudentCount.fromJson(Map<String, dynamic> json) =>
      ClassStudentCount(
        className: json['class_name'] as String? ?? 'Unknown',
        studentCount: (json['student_count'] as num?)?.toInt() ?? 0,
      );
}
