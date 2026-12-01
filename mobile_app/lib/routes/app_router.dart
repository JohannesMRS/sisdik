import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/change_password_screen.dart';
import '../features/auth/session_expired_screen.dart';
import '../features/main_shell_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/student/course_detail_screen.dart';
import '../features/student/assignment_detail_screen.dart';
import '../features/lecturer/lecturer_course_detail_screen.dart';
import '../features/lecturer/assignment_form_screen.dart';
import '../features/lecturer/submission_list_screen.dart';
import '../features/auth/face_camera_screen.dart';

String? authenticatedRedirect(String location, String? faceMode) {
  // `/change-password` sengaja tidak dialihkan: pengguna login boleh ganti password dari Profil.
  if (location == '/' || location == '/login' || location == '/forgot-password') {
    return '/home';
  }
  if (location == '/face' && faceMode != 'enroll') return '/home';
  return null;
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
        return authenticatedRedirect(location, state.uri.queryParameters['mode']);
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
      GoRoute(path: '/courses/:courseId', pageBuilder: (context, state) => fadeSlidePage(state, CourseDetailScreen(courseId: state.pathParameters['courseId']!))),
      GoRoute(path: '/assignments/:assignmentId', pageBuilder: (context, state) => fadeSlidePage(state, AssignmentDetailScreen(assignmentId: state.pathParameters['assignmentId']!))),
      GoRoute(path: '/lecturer/courses/:courseId', pageBuilder: (context, state) => fadeSlidePage(state, LecturerCourseDetailScreen(courseId: state.pathParameters['courseId']!))),
      GoRoute(path: '/lecturer/courses/:courseId/assignments/create', pageBuilder: (context, state) => fadeSlidePage(state, LecturerAssignmentFormScreen(courseId: state.pathParameters['courseId']!))),
      GoRoute(path: '/lecturer/courses/:courseId/assignments/:assignmentId/edit', pageBuilder: (context, state) => fadeSlidePage(state, LecturerAssignmentFormScreen(courseId: state.pathParameters['courseId']!, assignmentId: state.pathParameters['assignmentId']))),
      GoRoute(path: '/lecturer/submissions/:assignmentId', pageBuilder: (context, state) => fadeSlidePage(state, LecturerSubmissionListScreen(assignmentId: state.pathParameters['assignmentId']!))),
      GoRoute(path: '/face', pageBuilder: (context, state) {
        final mode = state.uri.queryParameters['mode'] ?? 'login';
        final identifier = state.uri.queryParameters['identifier'];
        return fadeSlidePage(state, FaceCameraScreen(mode: mode, identifier: identifier));
      }),
    ],
  );
}
