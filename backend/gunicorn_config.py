"""
Gunicorn configuration for tevent backend production deployment.
"""

import multiprocessing
import os

# Server socket
bind = "0.0.0.0:8000"
backlog = 2000

# Worker processes
workers = multiprocessing.cpu_count() * 2 + 1
worker_class = "sync"
worker_connections = 1000
timeout = 120
keepalive = 5

# Logging
accesslog = "-"
errorlog = "-"
loglevel = "info"

# Process naming
proc_name = "tevent"

# Server mechanics
daemon = False
pidfile = None
umask = 0
user = None
group = None
tmp_upload_dir = None

# SSL
keyfile = None
certfile = None
ca_certs = None

# Application
raw_env = [
    "DJANGO_SETTINGS_MODULE=tevent.settings",
]

# Optimization
max_requests = 1000
max_requests_jitter = 50
preload_app = False
