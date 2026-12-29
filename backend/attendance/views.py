import hmac
import secrets
import uuid
from datetime import timedelta

from django.conf import settings
from django.contrib.auth import authenticate
from django.db import IntegrityError, transaction
from django.utils import timezone
from django.core import signing
from rest_framework import status
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .authentication import DemoBearerAuthentication
from .models import Attendance, AttendanceDeviceLock, AttendanceSession, Course, UserProfile
from .permissions import IsTeacher


def error(message, code):
    return Response({"message": message}, status=code)


def display_name(user):
    return user.get_full_name().strip() or user.username


def credential_payload(session):
    return {
        "sessionId": str(session.id),
        "qrToken": session.qr_token,
        "beaconCode": session.beacon_code,
        "expiresAt": session.credential_expires_at.isoformat(),
    }


def refresh_credential_if_needed(session):
    now = timezone.now()
    if not session.qr_token or not session.beacon_code or session.credential_expires_at is None or session.credential_expires_at <= now:
        session.qr_token = secrets.token_urlsafe(24)
        session.beacon_code = secrets.token_hex(6).upper()
        session.credential_expires_at = now + timedelta(seconds=settings.ATTENDANCE_CREDENTIAL_TTL_SECONDS)
        session.save(update_fields=["qr_token", "beacon_code", "credential_expires_at"])
    return session


class LoginView(APIView):
    authentication_classes = []
    permission_classes = [AllowAny]

    def post(self, request):
        username = str(request.data.get("username", "")).strip()
        password = str(request.data.get("password", ""))
        user = authenticate(request, username=username, password=password)
        if user is None:
            return error("نام کاربری یا رمز عبور اشتباه است.", status.HTTP_401_UNAUTHORIZED)
        try:
            role = user.attendance_profile.role
        except UserProfile.DoesNotExist:
            return error("برای این حساب نقشی تعریف نشده است.", status.HTTP_403_FORBIDDEN)
        if role != UserProfile.Role.TEACHER:
            return error("ورود فقط برای استادها فعال است.", status.HTTP_403_FORBIDDEN)
        token = signing.dumps({"user_id": user.pk}, salt=DemoBearerAuthentication.salt, compress=True)
        return Response({"token": token, "user": {"id": str(user.pk), "username": user.username, "displayName": display_name(user), "role": role}})


class TeacherCoursesView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def get(self, request):
        courses = Course.objects.filter(teacher=request.user)
        return Response({"courses": [self.serialize(course) for course in courses]})

    def post(self, request):
        title = str(request.data.get("title", "")).strip()
        day = str(request.data.get("day", "")).strip()
        start_time = str(request.data.get("startTime", "")).strip()
        end_time = str(request.data.get("endTime", "")).strip()
        if not title or not day or not start_time or not end_time:
            return error("نام کلاس، روز و ساعت شروع و پایان الزامی است.", status.HTTP_400_BAD_REQUEST)
        try:
            from datetime import time
            start = time.fromisoformat(start_time)
            end = time.fromisoformat(end_time)
        except ValueError:
            return error("قالب ساعت معتبر نیست.", status.HTTP_400_BAD_REQUEST)
        if end <= start:
            return error("ساعت پایان باید بعد از ساعت شروع باشد.", status.HTTP_400_BAD_REQUEST)
        course = Course.objects.create(teacher=request.user, title=title[:120], day=day[:20], start_time=start, end_time=end)
        return Response(self.serialize(course), status=status.HTTP_201_CREATED)

    @staticmethod
    def serialize(course):
        return {"id": course.id, "title": course.title, "day": course.day, "startTime": course.start_time.strftime("%H:%M"), "endTime": course.end_time.strftime("%H:%M")}


class CourseDetailView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def delete(self, request, course_id):
        course = Course.objects.filter(id=course_id, teacher=request.user).first()
        if course is None:
            return error("کلاس پیدا نشد.", status.HTTP_404_NOT_FOUND)
        course.delete()
        return Response({"ok": True})


class StartSessionView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def post(self, request):
        course = Course.objects.filter(id=request.data.get("courseId"), teacher=request.user).first()
        if course is None:
            return error("کلاس انتخاب‌شده پیدا نشد.", status.HTTP_404_NOT_FOUND)
        title = str(request.data.get("title", "")).strip()[:120]
        session = AttendanceSession.objects.create(teacher=request.user, course=course, title=title)
        return Response({"sessionId": str(session.id), "status": session.status, "title": session.title, "startedAt": session.started_at.isoformat()}, status=status.HTTP_201_CREATED)


class TeacherSessionsView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def get(self, request, course_id):
        course = Course.objects.filter(id=course_id, teacher=request.user).first()
        if course is None:
            return error("کلاس پیدا نشد.", status.HTTP_404_NOT_FOUND)
        sessions = course.sessions.all()
        return Response({"sessions": [{
            "sessionId": str(item.id), "title": item.title or "جلسه حضور و غیاب",
            "status": item.status, "startedAt": item.started_at.isoformat(),
            "stoppedAt": item.stopped_at.isoformat() if item.stopped_at else None,
            "attendanceCount": item.records.count(),
        } for item in sessions]})


class SessionDetailView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def delete(self, request, session_id):
        session = AttendanceSession.objects.filter(id=session_id, teacher=request.user).first()
        if session is None:
            return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)
        session.delete()
        return Response({"ok": True})


class SessionCredentialView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def get(self, request, session_id):
        with transaction.atomic():
            session = AttendanceSession.objects.select_for_update().filter(id=session_id, teacher=request.user).first()
            if session is None:
                return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)
            if session.status != AttendanceSession.Status.ACTIVE:
                return error("این جلسه فعال نیست.", status.HTTP_409_CONFLICT)
            refresh_credential_if_needed(session)
            return Response({"credential": credential_payload(session)})


class StopSessionView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def post(self, request, session_id):
        session = AttendanceSession.objects.filter(id=session_id, teacher=request.user).first()
        if session is None:
            return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)
        if session.status == AttendanceSession.Status.ACTIVE:
            session.status = AttendanceSession.Status.STOPPED
            session.stopped_at = timezone.now()
            session.qr_token = ""
            session.beacon_code = ""
            session.credential_expires_at = None
            session.save(update_fields=["status", "stopped_at", "qr_token", "beacon_code", "credential_expires_at"])
        return Response({"ok": True, "status": session.status})


class SubmitAttendanceView(APIView):
    authentication_classes = []
    permission_classes = [AllowAny]

    def post(self, request):
        session_id = str(request.data.get("sessionId", ""))
        qr_token = str(request.data.get("qrToken", ""))
        beacon_code = str(request.data.get("beaconCode", "")).upper()
        student_name = str(request.data.get("studentName", "")).strip()
        student_number = str(request.data.get("studentNumber", "")).strip()
        device_id = str(request.data.get("deviceId", "")).strip()
        if not all([session_id, qr_token, beacon_code, student_name, student_number, device_id]):
            return error("اطلاعات دانشجو یا کد QR و BLE ناقص است.", status.HTTP_400_BAD_REQUEST)
        if len(student_name) > 120 or len(student_number) > 32 or len(device_id) > 128:
            return error("طول یکی از فیلدها بیش از حد مجاز است.", status.HTTP_400_BAD_REQUEST)
        if len(qr_token) > 100 or len(beacon_code) != 12:
            return error("قالب کد حضور معتبر نیست.", status.HTTP_400_BAD_REQUEST)
        try:
            session_id = uuid.UUID(session_id)
        except (ValueError, TypeError, AttributeError):
            return error("شناسه جلسه معتبر نیست.", status.HTTP_400_BAD_REQUEST)

        with transaction.atomic():
            session = AttendanceSession.objects.select_for_update().filter(id=session_id, status=AttendanceSession.Status.ACTIVE).first()
            if session is None:
                return error("جلسه فعال پیدا نشد.", status.HTTP_404_NOT_FOUND)
            refresh_credential_if_needed(session)
            valid = session.credential_expires_at > timezone.now() and hmac.compare_digest(qr_token.encode(), session.qr_token.encode()) and hmac.compare_digest(beacon_code.encode("ascii"), session.beacon_code.encode("ascii"))
            if not valid:
                return error("کد جلسه منقضی یا نامعتبر است؛ QR جدید را اسکن کن.", status.HTTP_409_CONFLICT)
            if AttendanceDeviceLock.objects.filter(session=session, device_id=device_id).exists():
                return error("این گوشی قبلاً در این جلسه حضور خود را ثبت کرده است.", status.HTTP_409_CONFLICT)
            if AttendanceDeviceLock.objects.filter(session=session, student_number=student_number).exists():
                return error("این شماره دانشجویی قبلاً در این جلسه ثبت شده است.", status.HTTP_409_CONFLICT)
            try:
                with transaction.atomic():
                    record = Attendance.objects.create(session=session, student_name=student_name, student_number=student_number, device_id=device_id)
                    AttendanceDeviceLock.objects.create(session=session, device_id=device_id, student_number=student_number)
            except IntegrityError:
                return error("ثبت حضور تکراری است.", status.HTTP_409_CONFLICT)

        return Response({"ok": True, "message": "حضور با موفقیت ثبت شد.", "attendance": {"studentName": record.student_name, "studentNumber": record.student_number, "registeredAt": record.registered_at.isoformat()}}, status=status.HTTP_201_CREATED)


class SessionAttendanceView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def get(self, request, session_id):
        session = AttendanceSession.objects.filter(id=session_id, teacher=request.user).first()
        if session is None:
            return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)
        records = [{"attendanceId": item.id, "studentName": item.student_name or display_name(item.student) if item.student_id else item.student_name, "studentNumber": item.student_number, "registeredAt": item.registered_at.isoformat()} for item in session.records.select_related("student").all()]
        return Response({"sessionId": str(session.id), "records": records})


class DeleteAttendanceView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def delete(self, request, session_id, attendance_id):
        record = Attendance.objects.filter(id=attendance_id, session_id=session_id, session__teacher=request.user).first()
        if record is None:
            return error("رکورد حضور پیدا نشد.", status.HTTP_404_NOT_FOUND)
        record.delete()
        return Response({"ok": True})
