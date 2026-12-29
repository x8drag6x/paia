import uuid

from django.conf import settings
from django.db import models


class UserProfile(models.Model):
    class Role(models.TextChoices):
        TEACHER = "teacher", "استاد"
        STUDENT = "student", "دانشجو"

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="attendance_profile",
    )
    role = models.CharField(max_length=20, choices=Role.choices)

    def __str__(self):
        return f"{self.user.username} ({self.role})"


class AttendanceSession(models.Model):
    class Status(models.TextChoices):
        ACTIVE = "active", "فعال"
        STOPPED = "stopped", "پایان‌یافته"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    teacher = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="attendance_sessions",
    )
    status = models.CharField(
        max_length=12, choices=Status.choices, default=Status.ACTIVE
    )
    started_at = models.DateTimeField(auto_now_add=True)
    stopped_at = models.DateTimeField(null=True, blank=True)
    qr_token = models.CharField(max_length=100, blank=True)
    beacon_code = models.CharField(max_length=12, blank=True)
    credential_expires_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-started_at"]
        indexes = [models.Index(fields=["teacher", "status"], name="attendance_teacher_8c1f4d_idx")]

    def __str__(self):
        return f"Session {self.id} - {self.status}"


class Attendance(models.Model):
    session = models.ForeignKey(
        AttendanceSession,
        on_delete=models.CASCADE,
        related_name="records",
    )
    student = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="attendance_records",
    )
    registered_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["registered_at"]
        constraints = [
            models.UniqueConstraint(
                fields=["session", "student"],
                name="unique_attendance_per_student_session",
            )
        ]
        indexes = [models.Index(fields=["session", "registered_at"], name="attendance_session_1a34b6_idx")]

    def __str__(self):
        return f"{self.student.username} - {self.session_id}"
