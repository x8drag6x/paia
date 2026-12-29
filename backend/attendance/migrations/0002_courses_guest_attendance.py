from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [
        ("attendance", "0001_initial"),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.CreateModel(
            name="Course",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("title", models.CharField(max_length=120)),
                ("day", models.CharField(max_length=20)),
                ("start_time", models.TimeField()),
                ("end_time", models.TimeField()),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("teacher", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="attendance_courses", to=settings.AUTH_USER_MODEL)),
            ],
            options={"ordering": ["day", "start_time", "title"]},
        ),
        migrations.AddField(model_name="attendancesession", name="course", field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.CASCADE, related_name="sessions", to="attendance.course")),
        migrations.AddField(model_name="attendancesession", name="title", field=models.CharField(blank=True, max_length=120)),
        migrations.AlterField(model_name="attendance", name="student", field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="attendance_records", to=settings.AUTH_USER_MODEL)),
        migrations.AddField(model_name="attendance", name="student_name", field=models.CharField(blank=True, max_length=120)),
        migrations.AddField(model_name="attendance", name="student_number", field=models.CharField(blank=True, max_length=32)),
        migrations.AddField(model_name="attendance", name="device_id", field=models.CharField(blank=True, max_length=128)),
        migrations.CreateModel(
            name="AttendanceDeviceLock",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("device_id", models.CharField(max_length=128)),
                ("student_number", models.CharField(max_length=32)),
                ("session", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="device_locks", to="attendance.attendancesession")),
            ],
        ),
        migrations.AddConstraint(
            model_name="attendancedevicelock",
            constraint=models.UniqueConstraint(fields=("session", "device_id"), name="unique_device_lock_per_session"),
        ),
        migrations.AddConstraint(
            model_name="attendancedevicelock",
            constraint=models.UniqueConstraint(fields=("session", "student_number"), name="unique_student_number_lock_per_session"),
        ),
        migrations.AddConstraint(
            model_name="attendance",
            constraint=models.UniqueConstraint(condition=~models.Q(device_id=""), fields=("session", "device_id"), name="unique_device_per_attendance_session"),
        ),
    ]
