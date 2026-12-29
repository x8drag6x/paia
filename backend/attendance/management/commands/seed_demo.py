from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand

from attendance.models import UserProfile


class Command(BaseCommand):
    help = "Create or reset the demo teacher and student accounts."

    def handle(self, *args, **options):
        User = get_user_model()
        accounts = [
            {
                "username": "teacher",
                "password": "teacher123",
                "first_name": "استاد آزمایشی",
                "role": UserProfile.Role.TEACHER,
            },
            {
                "username": "student",
                "password": "student123",
                "first_name": "دانشجوی آزمایشی",
                "role": UserProfile.Role.STUDENT,
            },
        ]

        for item in accounts:
            user, _ = User.objects.get_or_create(
                username=item["username"],
                defaults={"first_name": item["first_name"]},
            )
            user.first_name = item["first_name"]
            user.is_active = True
            user.set_password(item["password"])
            user.save()
            UserProfile.objects.update_or_create(
                user=user,
                defaults={"role": item["role"]},
            )
            self.stdout.write(self.style.SUCCESS(f"Ready: {item['username']}"))

        self.stdout.write(
            self.style.WARNING(
                "Demo accounts: teacher/teacher123 and student/student123. "
                "Do not use these credentials outside local testing."
            )
        )
