"""
ASGI config for tevent project.
"""

import os

from django.core.asgi import get_asgi_application

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'tevent.settings')

application = get_asgi_application()
