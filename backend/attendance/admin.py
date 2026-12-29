from django.contrib import admin

from .models import Attendance, AttendanceSession, UserProfile


@admin.register(UserProfile)
class UserProfileAdmin(admin.ModelAdmin):
    list_display = ("user", "role")
    list_filter = ("role",)
    search_fields = ("user__username", "user__first_name", "user__last_name")


@admin.register(AttendanceSession)
class AttendanceSessionAdmin(admin.ModelAdmin):
    list_display = ("id", "teacher", "status", "started_at", "stopped_at")
    list_filter = ("status",)
    search_fields = ("teacher__username",)


@admin.register(Attendance)
class AttendanceAdmin(admin.ModelAdmin):
    list_display = ("student", "session", "registered_at")
    search_fields = ("student__username", "session__id")
