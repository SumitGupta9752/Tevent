# DEPLOYMENT CHECKLIST & GUIDE

## Prerequisites
- Python 3.14+
- PostgreSQL 12+
- Redis (optional, for caching)
- Required for Pillow: build-essential, python3-dev (on Linux/Render)

## Pre-Deployment Setup

### 1. Environment Variables
Copy `.env.example` to `.env` and configure for production:
```bash
cp .env.example .env
```

Critical variables:
- `ENVIRONMENT=production`
- `DEBUG=False`
- `SECRET_KEY=your-production-secret-key` (generate with: python -c 'from django.core.management.utils import get_random_secret_key; print(get_random_secret_key())')
- `DB_*` - PostgreSQL credentials
- `FIREBASE_*` - Firebase service account credentials
- `RAZORPAY_*` - Razorpay credentials

### 2. Dependencies
```bash
pip install -r requirements.txt
```

### 3. Database Migration
```bash
python manage.py migrate
```

### 4. Static Files Collection
```bash
python manage.py collectstatic --noinput
```

### 5. Firebase Service Account
Ensure `google-services.json` is in the project root with proper credentials.

## Render.com Deployment

### 1. Create `build.sh`
```bash
#!/bin/bash
pip install -r requirements.txt
python manage.py migrate
python manage.py collectstatic --noinput
```

### 2. Create `gunicorn_config.py`
See gunicorn_config.py in root directory

### 3. Render Environment Variables
Set in Render dashboard:
- All variables from .env except FIREBASE_CREDENTIALS_PATH
- For FIREBASE_CREDENTIALS_PATH: use Render's Environment Groups or mount via Docker

### 4. Start Command
```
gunicorn tevent.wsgi:application
```

## Security Checklist
- [ ] DEBUG=False in production
- [ ] SECRET_KEY is long and random (not default)
- [ ] ALLOWED_HOSTS configured for your domain(s)
- [ ] CORS_ALLOWED_ORIGINS set to frontend URL(s) only
- [ ] Use HTTPS everywhere (Render provides free SSL)
- [ ] Firebase credentials stored securely (not in version control)
- [ ] Razorpay keys are test keys or production with restricted permissions
- [ ] Database password is strong and unique
- [ ] Logs are monitored

## Post-Deployment
- [ ] Test Firebase authentication
- [ ] Test payment flow with Razorpay
- [ ] Monitor logs for errors
- [ ] Set up health check endpoint monitoring
- [ ] Configure automated backups for PostgreSQL
- [ ] Monitor error rates and performance

## Common Issues

### Pillow Build Failures
- **Issue**: Pillow fails to build on Python 3.14
- **Solution**: Version 11.0.0+ is required. Already updated in requirements.txt

### Missing System Dependencies (Render)
If Pillow still fails, your Render build needs system packages:
```bash
# In Render build command before pip install:
apt-get update && apt-get install -y build-essential python3-dev libjpeg-dev zlib1g-dev
```

### Firebase Credentials Not Found
- Ensure google-services.json is in the root directory
- Check FIREBASE_CREDENTIALS_PATH environment variable

### CORS Errors
- Verify CORS_ALLOWED_ORIGINS includes your frontend URL without trailing slash
- Check browser console for exact origin causing the error

## Monitoring

### Health Check Endpoint
```
GET /api/subscriptions/payment-health/
```
Returns backend readiness status.

### Logs Location
- Render: View in Render dashboard
- Local: logs/debug.log (if LOG_FILE_ENABLED=True)

## Scaling Considerations
- Use PostgreSQL (not SQLite)
- Consider Redis for caching/sessions
- Use CDN for static files (Render supports this)
- Monitor Firestore reads/writes quota
- Monitor Razorpay API limits
