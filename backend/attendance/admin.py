from django.contrib import admin

from .models import Attendance, AttendanceSession, Course, UserProfile


@admin.register(UserProfile)
class UserProfileAdmin(admin.ModelAdmin):
    list_display = ("user", "role")
    list_filter = ("role",)
    search_fields = ("user__username", "user__first_name", "user__last_name")


@admin.register(Course)
class CourseAdmin(admin.ModelAdmin):
    list_display = ("title", "teacher", "day", "start_time", "end_time")
    search_fields = ("title", "teacher__username")
    list_filter = ("day",)


@admin.register(AttendanceSession)
class AttendanceSessionAdmin(admin.ModelAdmin):
    list_display = ("id", "course", "teacher", "status", "started_at", "stopped_at")
    list_filter = ("status", "course")
    search_fields = ("teacher__username", "course__title")


@admin.register(Attendance)
class AttendanceAdmin(admin.ModelAdmin):
    list_display = ("student_name", "student_number", "session", "registered_at")
    search_fields = ("student_name", "student_number", "session__id")
