# QUICK REFERENCE - DEPLOYMENT COMMANDS

## Local Testing Before Deployment

```bash
# Generate production secret key
python generate_secret_key.py

# Verify all deployment settings
python check_deployment.py

# Test locally with .env settings
python manage.py runserver

# Create migrations (if needed)
python manage.py makemigrations

# Apply migrations
python manage.py migrate

# Create superuser (optional)
python manage.py createsuperuser

# Collect static files
python manage.py collectstatic --noinput

# Test Gunicorn locally
gunicorn -c gunicorn_config.py tevent.wsgi:application
```

## Docker Local Testing

```bash
# Build image
docker build -t tevent-backend .

# Run container
docker run -p 8000:8000 \
  -e ENVIRONMENT=development \
  -e DEBUG=False \
  -e SECRET_KEY=your-secret-key \
  -e ALLOWED_HOSTS=localhost,127.0.0.1 \
  tevent-backend

# Test endpoint
curl http://localhost:8000/
```

## Environment Variable Setup

```bash
# Copy template
cp env.example .env

# Edit .env with your values
# Use generate_secret_key.py for SECRET_KEY
# Get Firebase keys from Firebase console
# Get Razorpay keys from Razorpay dashboard
```

## Render.com Deployment

```bash
# 1. Push to GitHub
git add .
git commit -m "Production deployment"
git push origin main

# 2. Connect repository to Render
# - Dashboard → New → Web Service
# - Select GitHub repo
# - Build: bash build.sh
# - Start: gunicorn -c gunicorn_config.py tevent.wsgi:application

# 3. Add environment variables in Render dashboard
# - ENVIRONMENT=production
# - DEBUG=False
# - ... (see env.example for all variables)

# 4. Link PostgreSQL database
# - Dashboard → New → PostgreSQL
# - Link to Web Service

# 5. Deploy
# - Render automatically builds and deploys
# - Watch Logs tab for build status

# 6. Test deployment
curl https://your-backend.onrender.com/
curl https://your-backend.onrender.com/api/subscriptions/payment-health/
```

## Post-Deployment Verification

```bash
# Health check
curl -i https://your-backend.onrender.com/
# Expected: 200 OK

# Payment health
curl -i https://your-backend.onrender.com/api/subscriptions/payment-health/
# Expected: 200 OK, {"success": true, ...}

# API docs
# Visit: https://your-backend.onrender.com/api/docs/

# Check logs
# Render Dashboard → Logs tab → Search for errors
```

## Troubleshooting Commands

```bash
# View recent logs
# Render: Dashboard → Services → Web Service → Logs

# Check application status
# Frontend test: fetch('https://your-backend.onrender.com/'); → should return content

# Database connection test
# In Render Web Shell:
python manage.py dbshell

# Firebase connectivity test
# In Render Web Shell:
python manage.py shell
>>> from accounts.authentication import initialize_firebase_admin
>>> initialize_firebase_admin()
>>> print("Firebase initialized successfully")

# Migrate database
# In Render Web Shell:
python manage.py migrate

# Collect static files
# In Render Web Shell:
python manage.py collectstatic --noinput
```

## Key Files Reference

| File | Purpose |
|------|---------|
| `requirements.txt` | Python dependencies (Pillow 11.0.0) |
| `Dockerfile` | Docker image (Python 3.14) |
| `build.sh` | Render build script |
| `gunicorn_config.py` | Production WSGI server |
| `tevent/settings.py` | Django settings (production-ready) |
| `tevent/exceptions.py` | Custom error handling |
| `check_deployment.py` | Verify production readiness |
| `generate_secret_key.py` | Generate Django SECRET_KEY |
| `env.example` | Environment variables template |

## Environment Variables Checklist

- [ ] `ENVIRONMENT=production`
- [ ] `DEBUG=False`
- [ ] `SECRET_KEY=` (long random string)
- [ ] `ALLOWED_HOSTS=` (your backend domain)
- [ ] `USE_POSTGRES=True`
- [ ] `DB_NAME=tevent_db`
- [ ] `DB_USER=postgres`
- [ ] `DB_PASSWORD=` (strong password)
- [ ] `DB_HOST=` (Render PostgreSQL internal host)
- [ ] `DB_PORT=5432`
- [ ] `CORS_ALLOWED_ORIGINS=https://your-frontend.com`
- [ ] `FIREBASE_CREDENTIALS_PATH=google-services.json`
- [ ] `FIREBASE_PROJECT_ID=your-project-id`
- [ ] `RAZORPAY_KEY_ID=rzp_test_...` or `rzp_live_...`
- [ ] `RAZORPAY_KEY_SECRET=` (your secret)

## Rollback Procedure

If deployment fails:

```bash
# 1. In Render dashboard, click "Previous Deploys"
# 2. Select last working version
# 3. Click "Rollback"
# 4. Service will revert to previous version

# OR manually:
# - Fix issue in code locally
# - Commit and push to GitHub
# - Render will auto-deploy (if auto-deploy enabled)
```

## Performance Monitoring

```bash
# Monitor by visiting:
https://your-backend.onrender.com/api/subscriptions/payment-health/

# Should show:
{
  "success": true,
  "payment_backend_ready": true,
  "razorpay_key": "rzp_...",
  "checks": {
    "razorpay_configured": true,
    "active_plans_available": true
  }
}
```

## Support Contacts

- **Render**: https://render.com/support (dashboard → help)
- **Django**: https://docs.djangoproject.com/
- **Firebase**: https://firebase.google.com/support/
- **Razorpay**: https://razorpay.com/support/

## After Successful Deployment

1. Update frontend API URL to production backend
2. Deploy frontend to Vercel
3. Test login flow end-to-end
4. Test payment flow
5. Monitor backend logs for errors
6. Set up alerts in Render dashboard
7. Schedule regular backups
8. Monitor costs

---

**Everything is ready! Start with `python check_deployment.py` to verify settings, then follow RENDER_DEPLOYMENT.md for step-by-step instructions.**
