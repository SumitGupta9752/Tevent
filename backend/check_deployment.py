#!/usr/bin/env python
"""
Deployment readiness verification script.
Checks all critical production settings before deployment.
"""
import os
import sys
import django
from pathlib import Path

# Setup Django
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'tevent.settings')
sys.path.insert(0, str(Path(__file__).resolve().parent))

try:
    django.setup()
except Exception as e:
    print(f"❌ Django setup failed: {e}")
    sys.exit(1)

from django.conf import settings


def check_debug_mode():
    """DEBUG must be False in production"""
    if settings.DEBUG:
        return False, "DEBUG is True (should be False in production)"
    return True, "DEBUG is False ✓"


def check_secret_key():
    """SECRET_KEY should be long and random"""
    key = settings.SECRET_KEY
    if len(key) < 50:
        return False, f"SECRET_KEY too short ({len(key)} chars, need ≥50)"
    if 'insecure' in key.lower():
        return False, "SECRET_KEY contains 'insecure' (development key)"
    return True, f"SECRET_KEY is secure ({len(key)} chars) ✓"


def check_allowed_hosts():
    """ALLOWED_HOSTS should not contain wildcard"""
    hosts = settings.ALLOWED_HOSTS
    if not hosts:
        return False, "ALLOWED_HOSTS is empty"
    if '*' in hosts:
        return False, "ALLOWED_HOSTS contains wildcard '*' (security risk)"
    return True, f"ALLOWED_HOSTS configured: {hosts} ✓"


def check_cors_origins():
    """CORS_ALLOWED_ORIGINS should be secure"""
    origins = settings.CORS_ALLOWED_ORIGINS
    if not origins:
        return False, "CORS_ALLOWED_ORIGINS is empty"
    
    issues = []
    for origin in origins:
        if origin == '*':
            issues.append("Contains wildcard '*' (security risk)")
        elif not origin.startswith(('http://', 'https://')):
            issues.append(f"Invalid origin format: {origin}")
        elif origin.startswith('http://') and 'localhost' not in origin and '127.0.0.1' not in origin:
            issues.append(f"Non-HTTPS origin in production: {origin}")
    
    if issues:
        return False, f"CORS issues: {'; '.join(issues)}"
    return True, f"CORS configured: {origins} ✓"


def check_database():
    """Database should be PostgreSQL in production"""
    db = settings.DATABASES['default']
    engine = db.get('ENGINE', '')
    
    if 'sqlite' in engine.lower():
        return False, "Using SQLite (should use PostgreSQL in production)"
    if 'postgresql' not in engine.lower():
        return False, f"Unknown database engine: {engine}"
    
    if not all([db.get('NAME'), db.get('USER'), db.get('HOST')]):
        return False, "Database credentials incomplete"
    
    return True, f"Database: PostgreSQL ({db.get('HOST')}) ✓"


def check_firebase():
    """Firebase should be configured"""
    config = settings.FIREBASE_CONFIG
    required_keys = ['apiKey', 'authDomain', 'projectId']
    
    missing = [key for key in required_keys if not config.get(key)]
    if missing:
        return False, f"Firebase config missing: {', '.join(missing)}"
    
    creds_path = settings.FIREBASE_CREDENTIALS_PATH
    if creds_path:
        creds_file = Path(settings.BASE_DIR) / creds_path
        if not creds_file.exists():
            return False, f"Firebase credentials file not found: {creds_path}"
    
    return True, f"Firebase configured: {config.get('projectId')} ✓"


def check_razorpay():
    """Razorpay should be configured"""
    key = settings.RAZORPAY_KEY_ID
    secret = settings.RAZORPAY_KEY_SECRET
    
    if not key:
        return False, "RAZORPAY_KEY_ID not set"
    if not secret:
        return False, "RAZORPAY_KEY_SECRET not set"
    
    # Check if using test keys (starts with rzp_test_) or production (rzp_live_)
    key_type = "test" if "test" in key else "live" if "live" in key else "unknown"
    
    return True, f"Razorpay configured ({key_type} mode) ✓"


def check_security_headers():
    """Security headers should be enabled in production"""
    if settings.DEBUG:
        return True, "Security headers disabled (DEBUG=True) - OK for dev"
    
    checks = [
        (hasattr(settings, 'SECURE_HSTS_SECONDS') and settings.SECURE_HSTS_SECONDS, "HSTS"),
        (hasattr(settings, 'SECURE_SSL_REDIRECT') and settings.SECURE_SSL_REDIRECT, "SSL Redirect"),
        (hasattr(settings, 'SESSION_COOKIE_SECURE') and settings.SESSION_COOKIE_SECURE, "Secure Cookies"),
        (hasattr(settings, 'CSRF_COOKIE_SECURE') and settings.CSRF_COOKIE_SECURE, "CSRF Secure"),
    ]
    
    enabled = [name for enabled, name in checks if enabled]
    disabled = [name for enabled, name in checks if not enabled]
    
    if disabled and not settings.DEBUG:
        return False, f"Security headers not fully configured: {', '.join(disabled)}"
    
    return True, f"Security headers enabled: {', '.join(enabled)} ✓"


def check_logging():
    """Logging should be configured"""
    if not settings.LOGGING:
        return False, "Logging not configured"
    
    handlers = settings.LOGGING.get('handlers', {})
    if not handlers:
        return False, "No logging handlers configured"
    
    return True, f"Logging configured with {len(handlers)} handler(s) ✓"


def check_staticfiles():
    """Static files should be configured"""
    if not settings.STATIC_URL:
        return False, "STATIC_URL not set"
    if not settings.STATIC_ROOT:
        return False, "STATIC_ROOT not set"
    
    return True, f"Static files: {settings.STATIC_URL} ✓"


CHECKS = [
    ("Debug Mode", check_debug_mode),
    ("Secret Key", check_secret_key),
    ("Allowed Hosts", check_allowed_hosts),
    ("CORS Origins", check_cors_origins),
    ("Database", check_database),
    ("Firebase", check_firebase),
    ("Razorpay", check_razorpay),
    ("Security Headers", check_security_headers),
    ("Logging", check_logging),
    ("Static Files", check_staticfiles),
]


def main():
    print("\n" + "=" * 60)
    print("DEPLOYMENT READINESS CHECK")
    print("=" * 60 + "\n")
    
    passed = 0
    failed = 0
    
    for name, check_func in CHECKS:
        try:
            status, message = check_func()
            symbol = "✓" if status else "✗"
            print(f"[{symbol}] {name}")
            print(f"    {message}\n")
            
            if status:
                passed += 1
            else:
                failed += 1
        except Exception as e:
            print(f"[✗] {name}")
            print(f"    Error: {e}\n")
            failed += 1
    
    print("=" * 60)
    print(f"Results: {passed} passed, {failed} failed")
    print("=" * 60 + "\n")
    
    if failed > 0:
        print("❌ Deployment not ready. Fix the issues above.")
        return 1
    
    print("✓ deployment is ready!")
    return 0


if __name__ == '__main__':
    sys.exit(main())
