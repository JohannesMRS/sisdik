import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../features/profile/user_profile_screen.dart';
import '../features/profile/activity_screen.dart';
import '../features/admin/security_alerts_screen.dart';
import '../providers/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/change_password_screen.dart';
import '../features/auth/session_expired_screen.dart';
import '../features/main_shell_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/student/course_detail_screen.dart';
import '../features/student/assignment_detail_screen.dart';
import '../features/student/transcript_screen.dart';
import '../features/admin/grade_import_screen.dart';
import '../features/lecturer/lecturer_course_detail_screen.dart';
import '../features/lecturer/assignment_form_screen.dart';
import '../features/lecturer/advisee_screen.dart';
import '../features/lecturer/grading_screen.dart';
import '../features/lecturer/attendance_session_screen.dart';
import '../features/calendar/calendar_manage_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/announcements/announcement_detail_screen.dart';
import '../features/announcements/announcement_form_screen.dart';
import '../features/announcements/announcement_list_screen.dart';
import '../features/lecturer/weekly_schedule_screen.dart';
import '../features/lecturer/final_grades_screen.dart';
import '../features/lecturer/grade_approvals_screen.dart';
import '../features/lecturer/grade_batch_review_screen.dart';
import '../features/lecturer/attendance_recap_screen.dart';
import '../features/lecturer/submission_list_screen.dart';
import '../features/auth/face_camera_screen.dart';
import '../features/admin/user_list_screen.dart';
import '../features/admin/student_form_screen.dart';
import '../features/admin/lecturer_form_screen.dart';
import '../features/admin/student_detail_screen.dart';
import '../features/admin/lecturer_detail_screen.dart';
import '../features/admin/reset_requests_screen.dart';
import '../features/admin/study_program_list_screen.dart';
import '../features/admin/study_program_form_screen.dart';
import '../features/admin/course_list_screen.dart';
import '../features/admin/course_form_screen.dart';
import '../features/admin/course_detail_screen.dart';
import '../features/admin/period_list_screen.dart';
import '../features/admin/class_group_list_screen.dart';
import '../features/admin/class_group_form_screen.dart';
import '../features/admin/class_group_detail_screen.dart';
import '../features/admin/class_group_classes_screen.dart';
import '../features/admin/class_detail_screen.dart';
import '../features/admin/admin_account_list_screen.dart';
import '../features/admin/position_list_screen.dart';
import '../features/admin/student_import_screen.dart';

String? authenticatedRedirect(String location, String? faceMode) {
  // `/change-password` sengaja tidak dialihkan: pengguna login boleh ganti password dari Profil.
  if (location == '/' || location == '/login' || location == '/forgot-password') {
    return '/home';
  }
  if (location == '/face' && faceMode != 'enroll' && faceMode != 'capture') return '/home';
  return null;
}

/// Rute admin hanya untuk admin; admin tidak membuka rute mahasiswa/dosen.
String? roleRedirect(String location, String? role) {
  final isAdminRoute = location.startsWith('/admin/');
  if (role == 'admin') {
    const otherRoles = ['/classes/', '/courses/', '/assignments/', '/lecturer/'];
    return otherRoles.any(location.startsWith) ? '/home' : null;
  }
  return isAdminRoute ? '/home' : null;
}

/// Transisi halus antarhalaman: fade + geser kecil ke atas, ±200 ms (design.md §7).
Page<void> fadeSlidePage(GoRouterState state, Widget child) => CustomTransitionPage<void>(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 200),
  reverseTransitionDuration: const Duration(milliseconds: 160),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  },
);

GoRouter createAppRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) {
      final status = auth.status;
      final location = state.matchedLocation;
      if (status == AuthStatus.unknown) {
        return location == '/' ? null : '/';
      }
      if (status == AuthStatus.unauthenticated) {
        return location == '/login' || location == '/forgot-password' || location == '/session-expired' || location == '/face' ? null : '/login';
      }
      if (status == AuthStatus.mustChangePassword) {
        return location == '/change-password' ? null : '/change-password';
      }
      if (status == AuthStatus.authenticated) {
        return authenticatedRedirect(location, state.uri.queryParameters['mode'])
            ?? roleRedirect(location, auth.user?['role']?.toString());
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', pageBuilder: (context, state) => fadeSlidePage(state, const SplashScreen())),
      GoRoute(path: '/login', pageBuilder: (context, state) => fadeSlidePage(state, const LoginScreen())),
      GoRoute(path: '/forgot-password', pageBuilder: (context, state) => fadeSlidePage(state, const ForgotPasswordScreen())),
      GoRoute(path: '/change-password', pageBuilder: (context, state) => fadeSlidePage(state, const ChangePasswordScreen())),
      GoRoute(path: '/home', pageBuilder: (context, state) => fadeSlidePage(state, const MainShellScreen())),
      GoRoute(path: '/session-expired', pageBuilder: (context, state) => fadeSlidePage(state, const SessionExpiredScreen())),
      GoRoute(path: '/classes/:classId', pageBuilder: (context, state) => fadeSlidePage(state, StudentClassDetailScreen(classId: state.pathParameters['classId']!))),
      GoRoute(path: '/assignments/:assignmentId', pageBuilder: (context, state) => fadeSlidePage(state, AssignmentDetailScreen(assignmentId: state.pathParameters['assignmentId']!))),
      GoRoute(path: '/lecturer/classes/:classId', pageBuilder: (context, state) => fadeSlidePage(state, LecturerClassDetailScreen(classId: state.pathParameters['classId']!))),
      GoRoute(path: '/lecturer/classes/:classId/final-grades', pageBuilder: (context, state) => fadeSlidePage(state, FinalGradesScreen(classId: state.pathParameters['classId']!))),
      GoRoute(path: '/activity', pageBuilder: (context, state) => fadeSlidePage(state, const ActivityScreen())),
      GoRoute(path: '/admin/security-alerts', pageBuilder: (context, state) => fadeSlidePage(state, const SecurityAlertsScreen())),
      GoRoute(path: '/users/:id', pageBuilder: (context, state) => fadeSlidePage(state, UserProfileScreen(userId: state.pathParameters['id']!))),
      GoRoute(path: '/calendar', pageBuilder: (context, state) => fadeSlidePage(state, const CalendarScreen())),
      GoRoute(path: '/admin/calendar', pageBuilder: (context, state) => fadeSlidePage(state, const CalendarManageScreen())),
      GoRoute(path: '/announcements', pageBuilder: (context, state) => fadeSlidePage(state, const AnnouncementListScreen())),
      GoRoute(path: '/announcements/detail', pageBuilder: (context, state) => fadeSlidePage(state, AnnouncementDetailScreen(announcement: Map<String, dynamic>.from(state.extra as Map? ?? {})))),
      GoRoute(path: '/announcements/new', pageBuilder: (context, state) {
        final extra = Map<String, dynamic>.from(state.extra as Map? ?? {});
        return fadeSlidePage(state, AnnouncementFormScreen(
          presetClassId: extra['classId']?.toString(),
          presetClassLabel: extra['classLabel']?.toString(),
          initial: extra['initial'] is Map ? Map<String, dynamic>.from(extra['initial'] as Map) : null,
        ));
      }),
      GoRoute(path: '/lecturer/schedule', pageBuilder: (context, state) => fadeSlidePage(state, const WeeklyScheduleScreen())),
      GoRoute(path: '/lecturer/grade-approvals', pageBuilder: (context, state) => fadeSlidePage(state, const GradeApprovalsScreen())),
      GoRoute(path: '/lecturer/grade-approvals/batches/:batchId', pageBuilder: (context, state) => fadeSlidePage(state, GradeBatchReviewScreen(batchId: state.pathParameters['batchId']!))),
      GoRoute(path: '/lecturer/classes/:classId/attendance-recap', pageBuilder: (context, state) => fadeSlidePage(state, AttendanceRecapScreen(classId: state.pathParameters['classId']!))),
      GoRoute(path: '/lecturer/attendance-sessions/:sessionId', pageBuilder: (context, state) => fadeSlidePage(state, AttendanceSessionScreen(sessionId: state.pathParameters['sessionId']!))),
      GoRoute(path: '/lecturer/classes/:classId/assignments/create', pageBuilder: (context, state) => fadeSlidePage(state, LecturerAssignmentFormScreen(classId: state.pathParameters['classId']!))),
      GoRoute(path: '/lecturer/assignments/:assignmentId/edit', pageBuilder: (context, state) => fadeSlidePage(state, LecturerAssignmentFormScreen(assignmentId: state.pathParameters['assignmentId']))),
      GoRoute(path: '/lecturer/advisees', pageBuilder: (context, state) => fadeSlidePage(state, AdviseeScreen(advisee: Map<String, dynamic>.from(state.extra as Map? ?? {})))),
      GoRoute(path: '/lecturer/assignments/:assignmentId/students/:studentId', pageBuilder: (context, state) => fadeSlidePage(state, GradingScreen(assignmentId: state.pathParameters['assignmentId']!, studentId: state.pathParameters['studentId']!))),
      GoRoute(path: '/lecturer/submissions/:assignmentId', pageBuilder: (context, state) => fadeSlidePage(state, LecturerSubmissionListScreen(assignmentId: state.pathParameters['assignmentId']!))),
      // Rute admin (dijaga roleRedirect). `/new` didaftarkan sebelum `/:id`.
      GoRoute(path: '/admin/students', pageBuilder: (context, state) => fadeSlidePage(state, const UserListScreen(role: 'student'))),
      GoRoute(path: '/admin/grade-imports', pageBuilder: (context, state) => fadeSlidePage(state, const GradeImportScreen())),
      GoRoute(path: '/transcript', pageBuilder: (context, state) => fadeSlidePage(state, const TranscriptScreen())),
      GoRoute(path: '/admin/students/import', pageBuilder: (context, state) => fadeSlidePage(state, const StudentImportScreen())),
      GoRoute(path: '/admin/periods', pageBuilder: (context, state) => fadeSlidePage(state, const PeriodListScreen())),
      GoRoute(path: '/admin/class-groups', pageBuilder: (context, state) => fadeSlidePage(state, const ClassGroupListScreen())),
      GoRoute(path: '/admin/class-groups/new', pageBuilder: (context, state) => fadeSlidePage(state, const ClassGroupFormScreen())),
      GoRoute(path: '/admin/class-groups/:id', pageBuilder: (context, state) => fadeSlidePage(state, ClassGroupDetailScreen(groupId: state.pathParameters['id']!))),
      GoRoute(path: '/admin/class-groups/:id/classes', pageBuilder: (context, state) => fadeSlidePage(state, ClassGroupClassesScreen(
        groupId: state.pathParameters['id']!, groupName: state.extra as String?,
      ))),
      GoRoute(path: '/admin/classes/:id', pageBuilder: (context, state) => fadeSlidePage(state, ClassDetailScreen(classId: state.pathParameters['id']!))),
      GoRoute(path: '/admin/class-groups/:id/edit', pageBuilder: (context, state) => fadeSlidePage(state, ClassGroupFormScreen(groupId: state.pathParameters['id']))),
      GoRoute(path: '/admin/admins', pageBuilder: (context, state) => fadeSlidePage(state, const AdminAccountListScreen())),
      GoRoute(path: '/admin/positions', pageBuilder: (context, state) => fadeSlidePage(state, const PositionListScreen())),
      GoRoute(path: '/admin/students/new', pageBuilder: (context, state) => fadeSlidePage(state, const StudentFormScreen())),
      GoRoute(path: '/admin/students/:id', pageBuilder: (context, state) => fadeSlidePage(state, StudentDetailScreen(studentId: state.pathParameters['id']!))),
      GoRoute(path: '/admin/students/:id/edit', pageBuilder: (context, state) => fadeSlidePage(state, StudentFormScreen(studentId: state.pathParameters['id']))),
      GoRoute(path: '/admin/lecturers', pageBuilder: (context, state) => fadeSlidePage(state, const UserListScreen(role: 'lecturer'))),
      GoRoute(path: '/admin/lecturers/new', pageBuilder: (context, state) => fadeSlidePage(state, const LecturerFormScreen())),
      GoRoute(path: '/admin/lecturers/:id', pageBuilder: (context, state) => fadeSlidePage(state, LecturerDetailScreen(lecturerId: state.pathParameters['id']!))),
      GoRoute(path: '/admin/lecturers/:id/edit', pageBuilder: (context, state) => fadeSlidePage(state, LecturerFormScreen(lecturerId: state.pathParameters['id']))),
      GoRoute(path: '/admin/study-programs', pageBuilder: (context, state) => fadeSlidePage(state, const StudyProgramListScreen())),
      GoRoute(path: '/admin/study-programs/new', pageBuilder: (context, state) => fadeSlidePage(state, const StudyProgramFormScreen())),
      GoRoute(path: '/admin/study-programs/:id/edit', pageBuilder: (context, state) => fadeSlidePage(state, StudyProgramFormScreen(programId: state.pathParameters['id']))),
      GoRoute(path: '/admin/courses', pageBuilder: (context, state) => fadeSlidePage(state, const CourseListScreen())),
      GoRoute(path: '/admin/courses/new', pageBuilder: (context, state) => fadeSlidePage(state, const CourseFormScreen())),
      GoRoute(path: '/admin/courses/:id', pageBuilder: (context, state) => fadeSlidePage(state, AdminCourseDetailScreen(courseId: state.pathParameters['id']!))),
      GoRoute(path: '/admin/courses/:id/edit', pageBuilder: (context, state) => fadeSlidePage(state, CourseFormScreen(courseId: state.pathParameters['id']))),
      GoRoute(path: '/admin/reset-requests', pageBuilder: (context, state) => fadeSlidePage(state, const ResetRequestsScreen())),
      GoRoute(path: '/face', pageBuilder: (context, state) {
        final mode = state.uri.queryParameters['mode'] ?? 'login';
        final identifier = state.uri.queryParameters['identifier'];
        return fadeSlidePage(state, FaceCameraScreen(mode: mode, identifier: identifier));
      }),
    ],
  );
}
