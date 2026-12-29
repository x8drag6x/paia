from datetime import timedelta

from django.contrib.auth import get_user_model
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from .models import Attendance, AttendanceDeviceLock, AttendanceSession, Course, UserProfile


class AttendanceApiTests(TestCase):
    def setUp(self):
        User = get_user_model()
        self.teacher = User.objects.create_user(username="teacher", password="teacher123", first_name="استاد آزمایشی")
        UserProfile.objects.create(user=self.teacher, role=UserProfile.Role.TEACHER)
        self.client = APIClient()
        response = self.client.post("/api/auth/login", {"username": "teacher", "password": "teacher123"}, format="json")
        self.assertEqual(response.status_code, 200)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {response.data['token']}")
        self.course = Course.objects.create(teacher=self.teacher, title="ریاضی", day="شنبه", start_time="08:00", end_time="10:00")

    def start_session(self):
        response = self.client.post("/api/teacher/sessions/start", {"courseId": self.course.id, "title": "جلسه اول"}, format="json")
        self.assertEqual(response.status_code, 201)
        return response.data["sessionId"]

    def credential(self, session_id):
        response = self.client.get(f"/api/teacher/sessions/{session_id}/credential")
        self.assertEqual(response.status_code, 200)
        return response.data["credential"]

    def guest_payload(self, session_id, credential, device="device-001", student_number="401123"):
        return {
            "sessionId": session_id,
            "qrToken": credential["qrToken"],
            "beaconCode": credential["beaconCode"],
            "studentName": "دانشجوی آزمایشی",
            "studentNumber": student_number,
            "deviceId": device,
        }

    def test_teacher_creates_course_and_keeps_stopped_session(self):
        session_id = self.start_session()
        stop = self.client.post(f"/api/teacher/sessions/{session_id}/stop", {}, format="json")
        self.assertEqual(stop.status_code, 200)
        sessions = self.client.get(f"/api/teacher/courses/{self.course.id}/sessions")
        self.assertEqual(sessions.status_code, 200)
        self.assertEqual(len(sessions.data["sessions"]), 1)
        self.assertEqual(sessions.data["sessions"][0]["status"], "stopped")

    def test_guest_student_attends_without_account_and_cannot_repeat(self):
        session_id = self.start_session()
        credential = self.credential(session_id)
        first = self.client.post("/api/attendance", self.guest_payload(session_id, credential), format="json")
        second = self.client.post("/api/attendance", self.guest_payload(session_id, credential), format="json")
        self.assertEqual(first.status_code, 201)
        self.assertEqual(second.status_code, 409)
        self.assertEqual(Attendance.objects.filter(session_id=session_id).count(), 1)
        self.assertEqual(AttendanceDeviceLock.objects.filter(session_id=session_id).count(), 1)

    def test_device_lock_remains_after_attendance_record_is_deleted(self):
        session_id = self.start_session()
        credential = self.credential(session_id)
        first = self.client.post("/api/attendance", self.guest_payload(session_id, credential), format="json")
        self.assertEqual(first.status_code, 201)
        record = Attendance.objects.get(session_id=session_id)
        self.client.delete(f"/api/teacher/sessions/{session_id}/attendance/{record.id}")
        retry = self.client.post("/api/attendance", self.guest_payload(session_id, credential), format="json")
        self.assertEqual(retry.status_code, 409)

    def test_same_student_number_cannot_register_from_second_device(self):
        session_id = self.start_session()
        credential = self.credential(session_id)
        first = self.client.post("/api/attendance", self.guest_payload(session_id, credential, "phone-a"), format="json")
        second = self.client.post("/api/attendance", self.guest_payload(session_id, credential, "phone-b"), format="json")
        self.assertEqual(first.status_code, 201)
        self.assertEqual(second.status_code, 409)

    def test_expired_credential_is_rejected(self):
        session_id = self.start_session()
        session = AttendanceSession.objects.get(pk=session_id)
        session.qr_token = "old-token"
        session.beacon_code = "AABBCCDDEEFF"
        session.credential_expires_at = timezone.now() - timedelta(seconds=1)
        session.save()
        response = self.client.post("/api/attendance", {
            "sessionId": session_id, "qrToken": "old-token", "beaconCode": "AABBCCDDEEFF",
            "studentName": "Test", "studentNumber": "123", "deviceId": "phone-x",
        }, format="json")
        self.assertEqual(response.status_code, 409)

    def test_student_role_cannot_log_in(self):
        User = get_user_model()
        student = User.objects.create_user(username="student", password="student123")
        UserProfile.objects.create(user=student, role=UserProfile.Role.STUDENT)
        response = APIClient().post("/api/auth/login", {"username": "student", "password": "student123"}, format="json")
        self.assertEqual(response.status_code, 403)
