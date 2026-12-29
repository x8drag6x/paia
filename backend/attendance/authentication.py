from django.conf import settings
from django.contrib.auth import get_user_model
from django.core import signing
from rest_framework.authentication import BaseAuthentication, get_authorization_header
from rest_framework.exceptions import AuthenticationFailed


class DemoBearerAuthentication(BaseAuthentication):
    """Short-lived, timestamp-signed Bearer tokens for this local prototype."""

    salt = "attendance-demo-api-auth"

    def authenticate(self, request):
        parts = get_authorization_header(request).split()
        if not parts:
            return None

        if len(parts) != 2 or parts[0].lower() != b"bearer":
            raise AuthenticationFailed("فرمت توکن ورود معتبر نیست.")

        try:
            raw_token = parts[1].decode("utf-8")
            payload = signing.loads(
                raw_token,
                salt=self.salt,
                max_age=settings.ATTENDANCE_TOKEN_TTL_SECONDS,
            )
            user_id = payload.get("user_id")
        except (UnicodeDecodeError, signing.BadSignature, AttributeError):
            raise AuthenticationFailed("توکن ورود نامعتبر یا منقضی شده است.")

        User = get_user_model()
        user = User.objects.filter(pk=user_id, is_active=True).first()
        if user is None:
            raise AuthenticationFailed("حساب کاربری فعال نیست.")

        return user, raw_token

    def authenticate_header(self, request):
        return "Bearer"
