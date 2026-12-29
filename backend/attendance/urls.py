from django.urls import path

from .views import (
    CourseDetailView, DeleteAttendanceView, LoginView, SessionAttendanceView,
    SessionCredentialView, SessionDetailView, StartSessionView, StopSessionView,
    SubmitAttendanceView, TeacherCoursesView, TeacherSessionsView,
)

urlpatterns = [
    path("auth/login", LoginView.as_view(), name="api-login"),
    path("teacher/courses", TeacherCoursesView.as_view(), name="teacher-courses"),
    path("teacher/courses/<int:course_id>", CourseDetailView.as_view(), name="teacher-course-detail"),
    path("teacher/courses/<int:course_id>/sessions", TeacherSessionsView.as_view(), name="teacher-course-sessions"),
    path("teacher/sessions/start", StartSessionView.as_view(), name="session-start"),
    path("teacher/sessions/<uuid:session_id>", SessionDetailView.as_view(), name="session-detail"),
    path("teacher/sessions/<uuid:session_id>/credential", SessionCredentialView.as_view(), name="session-credential"),
    path("teacher/sessions/<uuid:session_id>/stop", StopSessionView.as_view(), name="session-stop"),
    path("teacher/sessions/<uuid:session_id>/attendance", SessionAttendanceView.as_view(), name="session-attendance"),
    path("teacher/sessions/<uuid:session_id>/attendance/<int:attendance_id>", DeleteAttendanceView.as_view(), name="attendance-delete"),
    path("attendance", SubmitAttendanceView.as_view(), name="attendance-submit"),
]
