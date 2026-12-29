from datetime import timedelta

from django.contrib.auth import get_user_model
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from .models import Attendance, AttendanceSession, UserProfile


class AttendanceApiTests(TestCase):
    def setUp(self):
        User = get_user_model()
        self.teacher = User.objects.create_user(
            username="teacher", password="teacher123", first_name="استاد آزمایشی"
        )
        self.student = User.objects.create_user(
            username="student", password="student123", first_name="دانشجوی آزمایشی"
        )
        UserProfile.objects.create(user=self.teacher, role=UserProfile.Role.TEACHER)
        UserProfile.objects.create(user=self.student, role=UserProfile.Role.STUDENT)
        self.teacher_client = APIClient()
        self.student_client = APIClient()
        self._login(self.teacher_client, "teacher", "teacher123")
        self._login(self.student_client, "student", "student123")

    def _login(self, client, username, password):
        response = client.post(
            "/api/auth/login",
            {"username": username, "password": password},
            format="json",
        )
        self.assertEqual(response.status_code, 200)
        client.credentials(HTTP_AUTHORIZATION=f"Bearer {response.data['token']}")

    def test_teacher_starts_session_and_student_attends_once(self):
        start = self.teacher_client.post("/api/teacher/sessions/start", {}, format="json")
        self.assertEqual(start.status_code, 201)
        session_id = start.data["sessionId"]

        credential_response = self.teacher_client.get(
            f"/api/teacher/sessions/{session_id}/credential"
        )
        self.assertEqual(credential_response.status_code, 200)
        credential = credential_response.data["credential"]

        payload = {
            "sessionId": session_id,
            "qrToken": credential["qrToken"],
            "beaconCode": credential["beaconCode"],
        }
        first = self.student_client.post("/api/attendance", payload, format="json")
        second = self.student_client.post("/api/attendance", payload, format="json")

        self.assertEqual(first.status_code, 201)
        self.assertEqual(second.status_code, 409)
        self.assertEqual(Attendance.objects.filter(session_id=session_id).count(), 1)

    def test_student_cannot_start_session(self):
        response = self.student_client.post(
            "/api/teacher/sessions/start", {}, format="json"
        )
        self.assertEqual(response.status_code, 403)

    def test_student_cannot_read_teacher_attendance_list(self):
        session = AttendanceSession.objects.create(teacher=self.teacher)
        response = self.student_client.get(
            f"/api/teacher/sessions/{session.id}/attendance"
        )
        self.assertEqual(response.status_code, 403)

    def test_old_credential_is_rejected_after_expiry(self):
        session = AttendanceSession.objects.create(teacher=self.teacher)
        session.qr_token = "old-token"
        session.beacon_code = "AABBCCDDEEFF"
        session.credential_expires_at = timezone.now() - timedelta(seconds=1)
        session.save()

        response = self.student_client.post(
            "/api/attendance",
            {
                "sessionId": str(session.id),
                "qrToken": "old-token",
                "beaconCode": "AABBCCDDEEFF",
            },
            format="json",
        )
        self.assertEqual(response.status_code, 409)
        self.assertEqual(Attendance.objects.filter(session=session).count(), 0)
