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
from .models import Attendance, AttendanceSession, UserProfile
from .permissions import IsStudent, IsTeacher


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
    if (
        not session.qr_token
        or not session.beacon_code
        or session.credential_expires_at is None
        or session.credential_expires_at <= now
    ):
        session.qr_token = secrets.token_urlsafe(24)
        # 6 random bytes / 48 bits. Prototype BLE payload only; not a secret key.
        session.beacon_code = secrets.token_hex(6).upper()
        session.credential_expires_at = now + timedelta(
            seconds=settings.ATTENDANCE_CREDENTIAL_TTL_SECONDS
        )
        session.save(
            update_fields=["qr_token", "beacon_code", "credential_expires_at"]
        )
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

        token = signing.dumps(
            {"user_id": user.pk},
            salt=DemoBearerAuthentication.salt,
            compress=True,
        )
        return Response(
            {
                "token": token,
                "user": {
                    "id": str(user.pk),
                    "username": user.username,
                    "displayName": display_name(user),
                    "role": role,
                },
            }
        )


class StartSessionView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def post(self, request):
        session = AttendanceSession.objects.create(teacher=request.user)
        return Response(
            {"sessionId": str(session.id), "status": session.status},
            status=status.HTTP_201_CREATED,
        )


class SessionCredentialView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def get(self, request, session_id):
        with transaction.atomic():
            session = (
                AttendanceSession.objects.select_for_update()
                .filter(id=session_id, teacher=request.user)
                .first()
            )
            if session is None:
                return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)
            if session.status != AttendanceSession.Status.ACTIVE:
                return error("این جلسه فعال نیست.", status.HTTP_409_CONFLICT)
            refresh_credential_if_needed(session)
            return Response({"credential": credential_payload(session)})


class StopSessionView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def post(self, request, session_id):
        session = AttendanceSession.objects.filter(
            id=session_id, teacher=request.user
        ).first()
        if session is None:
            return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)
        if session.status == AttendanceSession.Status.ACTIVE:
            session.status = AttendanceSession.Status.STOPPED
            session.stopped_at = timezone.now()
            session.qr_token = ""
            session.beacon_code = ""
            session.credential_expires_at = None
            session.save(
                update_fields=[
                    "status",
                    "stopped_at",
                    "qr_token",
                    "beacon_code",
                    "credential_expires_at",
                ]
            )
        return Response({"ok": True, "status": session.status})


class SubmitAttendanceView(APIView):
    permission_classes = [IsAuthenticated, IsStudent]

    def post(self, request):
        session_id = str(request.data.get("sessionId", ""))
        qr_token = str(request.data.get("qrToken", ""))
        beacon_code = str(request.data.get("beaconCode", "")).upper()

        if not session_id or not qr_token or not beacon_code:
            return error("اطلاعات QR یا BLE ناقص است.", status.HTTP_400_BAD_REQUEST)
        try:
            session_id = uuid.UUID(session_id)
        except (ValueError, TypeError, AttributeError):
            return error("شناسه جلسه معتبر نیست.", status.HTTP_400_BAD_REQUEST)
        if len(qr_token) > 100 or len(beacon_code) != 12:
            return error("قالب کد حضور معتبر نیست.", status.HTTP_400_BAD_REQUEST)

        with transaction.atomic():
            session = (
                AttendanceSession.objects.select_for_update()
                .filter(id=session_id, status=AttendanceSession.Status.ACTIVE)
                .first()
            )
            if session is None:
                return error("جلسه فعال پیدا نشد.", status.HTTP_404_NOT_FOUND)

            refresh_credential_if_needed(session)
            valid = (
                session.credential_expires_at > timezone.now()
                and hmac.compare_digest(qr_token.encode("utf-8"), session.qr_token.encode("utf-8"))
                and hmac.compare_digest(beacon_code.encode("ascii"), session.beacon_code.encode("ascii"))
            )
            if not valid:
                return error(
                    "کد جلسه منقضی یا نامعتبر است؛ QR جدید را اسکن کن.",
                    status.HTTP_409_CONFLICT,
                )

            try:
                with transaction.atomic():
                    record = Attendance.objects.create(
                        session=session,
                        student=request.user,
                    )
            except IntegrityError:
                return error(
                    "حضور این دانشجو قبلاً در این جلسه ثبت شده است.",
                    status.HTTP_409_CONFLICT,
                )

        return Response(
            {
                "ok": True,
                "message": "حضور با موفقیت ثبت شد.",
                "attendance": {
                    "studentId": str(request.user.pk),
                    "studentName": display_name(request.user),
                    "registeredAt": record.registered_at.isoformat(),
                },
            },
            status=status.HTTP_201_CREATED,
        )


class SessionAttendanceView(APIView):
    permission_classes = [IsAuthenticated, IsTeacher]

    def get(self, request, session_id):
        session = AttendanceSession.objects.filter(
            id=session_id, teacher=request.user
        ).first()
        if session is None:
            return error("جلسه پیدا نشد.", status.HTTP_404_NOT_FOUND)

        records = [
            {
                "studentId": str(item.student_id),
                "studentName": display_name(item.student),
                "registeredAt": item.registered_at.isoformat(),
            }
            for item in session.records.select_related("student").all()
        ]
        return Response({"sessionId": str(session.id), "records": records})
