import uuid

from django.conf import settings
from django.db import models


class UserProfile(models.Model):
    class Role(models.TextChoices):
        TEACHER = "teacher", "استاد"
        STUDENT = "student", "دانشجو"

    user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="attendance_profile")
    role = models.CharField(max_length=20, choices=Role.choices)

    def __str__(self):
        return f"{self.user.username} ({self.role})"


class Course(models.Model):
    teacher = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="attendance_courses")
    title = models.CharField(max_length=120)
    day = models.CharField(max_length=20)
    start_time = models.TimeField()
    end_time = models.TimeField()
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["day", "start_time", "title"]

    def __str__(self):
        return self.title


class AttendanceSession(models.Model):
    class Status(models.TextChoices):
        ACTIVE = "active", "فعال"
        STOPPED = "stopped", "پایان‌یافته"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    teacher = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="attendance_sessions")
    course = models.ForeignKey(Course, on_delete=models.CASCADE, related_name="sessions", null=True, blank=True)
    title = models.CharField(max_length=120, blank=True)
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.ACTIVE)
    started_at = models.DateTimeField(auto_now_add=True)
    stopped_at = models.DateTimeField(null=True, blank=True)
    qr_token = models.CharField(max_length=100, blank=True)
    beacon_code = models.CharField(max_length=12, blank=True)
    credential_expires_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-started_at"]
        indexes = [models.Index(fields=["teacher", "status"], name="attendance_teacher_8c1f4d_idx")]

    def __str__(self):
        return f"{self.title or self.course or 'Session'} - {self.status}"


class Attendance(models.Model):
    session = models.ForeignKey(AttendanceSession, on_delete=models.CASCADE, related_name="records")
    student = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, related_name="attendance_records", null=True, blank=True)
    student_name = models.CharField(max_length=120, blank=True)
    student_number = models.CharField(max_length=32, blank=True)
    device_id = models.CharField(max_length=128, blank=True)
    registered_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["registered_at"]
        constraints = [
            models.UniqueConstraint(fields=["session", "student"], name="unique_attendance_per_student_session"),
            models.UniqueConstraint(fields=["session", "device_id"], condition=~models.Q(device_id=""), name="unique_device_per_attendance_session"),
        ]
        indexes = [models.Index(fields=["session", "registered_at"], name="attendance_session_1a34b6_idx")]

    def __str__(self):
        return f"{self.student_name or self.student or 'Student'} - {self.session_id}"


class AttendanceDeviceLock(models.Model):
    session = models.ForeignKey(AttendanceSession, on_delete=models.CASCADE, related_name="device_locks")
    device_id = models.CharField(max_length=128)
    student_number = models.CharField(max_length=32)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=["session", "device_id"], name="unique_device_lock_per_session"),
            models.UniqueConstraint(fields=["session", "student_number"], name="unique_student_number_lock_per_session"),
        ]
