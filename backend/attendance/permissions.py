from rest_framework.permissions import BasePermission

from .models import UserProfile


class HasRole(BasePermission):
    required_role = None

    def has_permission(self, request, view):
        if not request.user or not request.user.is_authenticated:
            return False
        try:
            return request.user.attendance_profile.role == self.required_role
        except UserProfile.DoesNotExist:
            return False


class IsTeacher(HasRole):
    required_role = UserProfile.Role.TEACHER


class IsStudent(HasRole):
    required_role = UserProfile.Role.STUDENT
