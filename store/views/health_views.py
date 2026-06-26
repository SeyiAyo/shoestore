from django.db import connection
from django.http import JsonResponse


def health_check(_request):
    db_ok = False
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            db_ok = cursor.fetchone()[0] == 1
    except Exception:
        db_ok = False

    status = "ok" if db_ok else "degraded"
    code = 200 if db_ok else 503
    return JsonResponse({"status": status, "db": "connected" if db_ok else "disconnected"}, status=code)
