from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand

from attendance.models import UserProfile


class Command(BaseCommand):
    help = "Create or reset the local demo teacher account."

    def handle(self, *args, **options):
        User = get_user_model()
        user, _ = User.objects.get_or_create(
            username="teacher",
            defaults={"first_name": "استاد آزمایشی"},
        )
        user.first_name = "استاد آزمایشی"
        user.is_active = True
        user.set_password("teacher123")
        user.save()
        UserProfile.objects.update_or_create(
            user=user,
            defaults={"role": UserProfile.Role.TEACHER},
        )
        self.stdout.write(self.style.SUCCESS("Ready: teacher"))
        self.stdout.write(self.style.WARNING(
            "Demo account: teacher/teacher123. Change this password outside local testing."
        ))
