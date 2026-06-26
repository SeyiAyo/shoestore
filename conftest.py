import os

import django
from django.conf import settings


def pytest_configure():
    os.environ.setdefault("DJANGO_SETTINGS_MODULE", "shoestore.settings")
    os.environ.setdefault("DJANGO_TEST", "true")
    django.setup()

    if os.environ.get("DJANGO_TEST") == "true":
        settings.PASSWORD_HASHERS = [
            "django.contrib.auth.hashers.MD5PasswordHasher",
        ]
