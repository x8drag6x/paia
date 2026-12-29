from django.urls import path

from .views import (
    LoginView,
    SessionAttendanceView,
    SessionCredentialView,
    StartSessionView,
    StopSessionView,
    SubmitAttendanceView,
)

urlpatterns = [
    path("auth/login", LoginView.as_view(), name="api-login"),
    path("teacher/sessions/start", StartSessionView.as_view(), name="session-start"),
    path(
        "teacher/sessions/<uuid:session_id>/credential",
        SessionCredentialView.as_view(),
        name="session-credential",
    ),
    path(
        "teacher/sessions/<uuid:session_id>/stop",
        StopSessionView.as_view(),
        name="session-stop",
    ),
    path("attendance", SubmitAttendanceView.as_view(), name="attendance-submit"),
    path(
        "teacher/sessions/<uuid:session_id>/attendance",
        SessionAttendanceView.as_view(),
        name="session-attendance",
    ),
]
