# PRODUCTION DEPLOYMENT CHECKLIST

## Pre-Deployment Security Verification

### Django Configuration
- [ ] `DEBUG = False` in production environment
- [ ] `SECRET_KEY` is set to a long, random string (min 50 characters)
- [ ] `ALLOWED_HOSTS` includes your actual backend domain
- [ ] `ALLOWED_HOSTS` does NOT include wildcard `*` (security risk)
- [ ] `USE_POSTGRES = True` (not SQLite)

### CORS & Frontend
- [ ] `CORS_ALLOWED_ORIGINS` includes ONLY your frontend domain(s)
- [ ] `CORS_ALLOWED_ORIGINS` uses HTTPS URLs (not HTTP)
- [ ] Test frontend can successfully make API calls

### Database
- [ ] PostgreSQL database created and accessible
- [ ] DB username and password are strong (min 16 characters)
- [ ] DB host is not exposed to public internet
- [ ] Automatic backups enabled
- [ ] `python manage.py migrate` executed successfully

### Firebase
- [ ] Firebase project created and active
- [ ] `google-services.json` downloaded from Firebase console
- [ ] Firebase credentials file NOT committed to git
- [ ] Firebase Web API credentials configured
- [ ] Firebase Authentication enabled for your app

### Razorpay
- [ ] Razorpay account created and verified
- [ ] Using test keys initially (rzp_test_*)
- [ ] Webhook signing keys configured
- [ ] Currency set to INR (or your currency)
- [ ] Payment gateway keys NOT exposed in client-side code

### SSL/HTTPS
- [ ] Backend served over HTTPS only
- [ ] SSL certificate valid and not self-signed
- [ ] HSTS headers enabled in production
- [ ] Redirect HTTP → HTTPS configured

### Static & Media Files
- [ ] `STATIC_URL` and `STATIC_ROOT` configured
- [ ] `MEDIA_URL` and `MEDIA_ROOT` configured
- [ ] `collectstatic` command executed
- [ ] Static files served by CDN or web server (not Django)
- [ ] Media files storage is persistent (not ephemeral)

### Logging
- [ ] Logging configured to output to stdout (for Render logs)
- [ ] Log level set appropriately (WARN in production)
- [ ] No sensitive data logged (passwords, tokens, etc.)
- [ ] Log rotation configured if using file logging
- [ ] Error alerts setup (monitoring tool connected)

### Performance & Security
- [ ] Rate limiting enabled (100/hour for anonymous, 1000/hour for users)
- [ ] Security headers enabled (HSTS, X-Frame-Options, etc.)
- [ ] CSRF protection enabled
- [ ] XSS protection enabled
- [ ] SQL injection protection enabled (Django ORM default)

### API Documentation
- [ ] Swagger UI accessible at `/api/docs/`
- [ ] API schema accessible at `/api/schema/`
- [ ] Documentation updated with latest endpoints
- [ ] Sensitive endpoints protected (`IsAuthenticated` permission)

### Health Check
- [ ] Health check endpoint working: `GET /` → 200 OK
- [ ] Payment health endpoint working: `GET /api/subscriptions/payment-health/`
- [ ] Can successfully authenticate with Firebase token
- [ ] Can successfully create payment orders

## Deployment Platforms

### Render.com Deployment
1. **Create Web Service**
   - Select "Python" runtime
   - Set Python version to 3.14
   - Build command: `bash build.sh`
   - Start command: `gunicorn -c gunicorn_config.py tevent.wsgi:application`

2. **Configure Environment**
   - Add all variables from `.env` to Render dashboard
   - Use Render "Environment Groups" for organized management
   - For Firebase credentials: 
     - Option A: Upload `google-services.json` via Render file storage
     - Option B: Set `FIREBASE_CREDENTIALS_PATH` to file location
     - Option C: Use Firebase environment variables directly

3. **Database**
   - Create PostgreSQL database in Render
   - Link to web service
   - Run migrations after first deploy

4. **Static Files**
   - Render auto-serves static files from `staticfiles/` directory
   - Or configure S3 bucket for static files

### Docker Deployment (Local testing)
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
```

## Post-Deployment Monitoring

### Critical Checks
- [ ] API responds within 500ms
- [ ] No 500 errors in logs
- [ ] Authentication flow works end-to-end
- [ ] Payment creation works
- [ ] Payment verification works
- [ ] Database connections stable
- [ ] Firebase connectivity stable

### Monitoring Tools Setup
- [ ] Uptime monitoring (UptimeRobot, Pingdom, etc.)
- [ ] Error tracking (Sentry, rollbar, etc.)
- [ ] Performance monitoring (New Relic, DataDog, etc.)
- [ ] Logs aggregation (LogRocket, Loggly, etc.)

### Automated Alerts
- [ ] Alert on 500 errors
- [ ] Alert on high latency (>1s)
- [ ] Alert on database connection failures
- [ ] Alert on Firebase auth failures
- [ ] Alert on Razorpay integration issues

## Ongoing Maintenance

### Weekly
- [ ] Review logs for errors or warnings
- [ ] Check database size and growth rate
- [ ] Monitor API response times
- [ ] Review failed payment attempts

### Monthly
- [ ] Security patches (Django, dependencies)
- [ ] Database optimization (indexes, VACUUM)
- [ ] Certificate renewal check (SSL)
- [ ] Backup verification

### Quarterly
- [ ] Load testing
- [ ] Security audit of code changes
- [ ] Firebase quota usage review
- [ ] Razorpay billing review

## Rollback Plan

If deployment has critical issues:

1. **Immediate Actions**
   - Rollback to previous version in Render
   - Revert database migration if schema changed
   - Clear cache if applicable

2. **Investigation**
   - Check recent code changes
   - Review logs for error patterns
   - Test locally with same environment variables

3. **Fix & Re-deploy**
   - Make code fixes
   - Test thoroughly before pushing
   - Deploy to staging first if possible

## Emergency Contacts

- Render Support: https://render.com/support
- Firebase Support: https://firebase.google.com/support
- Razorpay Support: https://razorpay.com/support/
- Django Documentation: https://docs.djangoproject.com
