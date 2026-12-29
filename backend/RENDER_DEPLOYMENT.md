# RENDER.COM QUICK START DEPLOYMENT GUIDE

## Step 1: Prepare Your Repository

### 1.1 Push to GitHub
```bash
git add .
git commit -m "Production deployment configuration"
git push origin main
```

### 1.2 Verify files exist
- `requirements.txt` ✅
- `manage.py` ✅
- `build.sh` ✅
- `gunicorn_config.py` ✅
- `Dockerfile` ✅
- `Procfile` (optional, use build.sh instead)

## Step 2: Create Render Web Service

1. Go to https://dashboard.render.com
2. Click "New +" → "Web Service"
3. Connect your GitHub repository
4. Fill in settings:
   - **Name**: `tevent-backend`
   - **Environment**: `Python 3`
   - **Runtime**: `3.14.0`
   - **Build Command**: `bash build.sh`
   - **Start Command**: `gunicorn -c gunicorn_config.py tevent.wsgi:application`
   - **Instance Type**: `Standard` (recommended for testing)

## Step 3: Create PostgreSQL Database

1. In Render dashboard, click "New +" → "PostgreSQL"
2. Fill in settings:
   - **Name**: `tevent-postgres`
   - **Database**: `tevent_db`
   - **User**: `postgres` (or custom)
3. Click "Create Database"
4. Copy the connection string (you'll need this)

## Step 4: Configure Environment Variables

1. In Web Service settings, scroll to "Environment"
2. Add these variables:

```
ENVIRONMENT=production
DEBUG=False
SECRET_KEY=<generate-with: python -c 'from django.core.management.utils import get_random_secret_key; print(get_random_secret_key())'>
ALLOWED_HOSTS=<your-render-url>.onrender.com,your-custom-domain.com
USE_POSTGRES=True
DB_NAME=tevent_db
DB_USER=postgres
DB_PASSWORD=<from PostgreSQL dashboard>
DB_HOST=<internal-database-host-from-postgresql-connection>
DB_PORT=5432
CORS_ALLOWED_ORIGINS=https://your-vercel-frontend.vercel.app
FIREBASE_CREDENTIALS_PATH=google-services.json
FIREBASE_API_KEY=<from Firebase console>
FIREBASE_AUTH_DOMAIN=your-project.firebaseapp.com
FIREBASE_PROJECT_ID=your-project-id
FIREBASE_STORAGE_BUCKET=your-project.firebasestorage.app
FIREBASE_MESSAGING_SENDER_ID=<your-sender-id>
FIREBASE_APP_ID=<your-app-id>
RAZORPAY_KEY_ID=rzp_test_<your-key>
RAZORPAY_KEY_SECRET=<your-secret>
LOG_FILE_ENABLED=True
```

## Step 5: Add Firebase Credentials

### Option A: Upload google-services.json as File

1. In Web Service settings, scroll to "Files"
2. Click "Add File"
3. **Name**: `google-services.json`
4. **Contents**: Paste your Firebase JSON file content
5. Save

### Option B: Environment Variables Setup

If file upload fails, use environment variables:
```
GOOGLE_APPLICATION_CREDENTIALS=/tmp/firebase-credentials.json
```

## Step 6: Link PostgreSQL to Web Service

1. In Web Service settings, scroll to "Databases"
2. Click "Add Database"
3. Select the PostgreSQL instance you created
4. Render will automatically set database environment variables

## Step 7: Deploy

1. Click "Create Web Service"
2. Render will automatically:
   - Clone your repository
   - Install dependencies
   - Run migrations
   - Collect static files
   - Start the application

3. Monitor deployment in the Logs tab

## Step 8: Verify Deployment

Once deployed, test these endpoints:

### Health Check
```bash
curl https://<your-render-url>.onrender.com/
# Should return 200 OK
```

### API Health
```bash
curl https://<your-render-url>.onrender.com/api/subscriptions/payment-health/
# Should return {"success": true, "payment_backend_ready": true, ...}
```

### Swagger Docs
```
https://<your-render-url>.onrender.com/api/docs/
```

## Step 9: Connect Frontend to Backend

Update your Vercel frontend to use the new backend URL:

```javascript
// Old (local development)
const API_URL = 'http://localhost:8000';

// New (production)
const API_URL = 'https://<your-render-url>.onrender.com';
```

Deploy frontend changes.

## Step 10: Monitor & Maintain

### Check Logs
- In Render dashboard, click "Logs" tab
- Search for errors
- Monitor database queries

### Monitor Costs
- Render uses pay-as-you-go pricing
- Free tier available for testing (limited to 0.5 CPU, 512 MB RAM)
- Standard tier recommended for production

### Set Up Alerts
1. In Render dashboard, go to Notifications
2. Enable email alerts for:
   - Deploy failures
   - Service down
   - Memory/CPU threshold

## Common Issues & Fixes

### Build Fails: "Pillow build error"
**Solution**: Build dependencies installed in Dockerfile. If still failing:
- Increase build timeout in Render settings
- Check requirements.txt for Pillow>=11.0.0

### 502 Bad Gateway
**Causes**: 
- Application crashed (check logs)
- Database connection failed (verify DB credentials)
- Memory exceeded (upgrade instance type)

**Fix**: 
```bash
# SSH into Render service (if available)
# Or check logs and redeploy
```

### Database Not Found
**Solution**:
1. Verify PostgreSQL instance created
2. Check DB_HOST, DB_NAME, DB_USER, DB_PASSWORD in environment
3. Ensure Web Service and PostgreSQL are linked
4. Run migrations: "Services" → "Web Service" → "Web Shell" → `python manage.py migrate`

### CORS Errors from Frontend
**Solution**:
1. Check CORS_ALLOWED_ORIGINS includes your frontend URL
2. Include protocol: `https://your-frontend.vercel.app`
3. No trailing slashes
4. Restart service (Render → "Settings" → "Restart Service")

### Static Files Not Loading
**Solution**:
1. Render auto-serves from `staticfiles/` directory
2. Verify `collectstatic` runs in build.sh
3. Check logs for collectstatic errors

## Next Steps

### Scale to Production
1. Upgrade instance type if needed
2. Enable auto-scaling
3. Set up CDN for static files
4. Configure database backups

### Security Hardening
1. Set HTTPS-only (already done by Render)
2. Configure HSTS headers (already in settings.py)
3. Enable monitoring across all services
4. Regular security audits

### Performance Optimization
1. Add Redis caching layer
2. Optimize database queries
3. Use CDN for static/media files
4. Monitor response times

## Useful Links

- [Render Docs](https://render.com/docs)
- [Render Python Deployment](https://render.com/docs/deploy-python)
- [PostgreSQL Connection Strings](https://render.com/docs/databases)
- [Environment Variables](https://render.com/docs/environment-variables)
- [Django Deployment Checklist](https://docs.djangoproject.com/en/4.2/howto/deployment/checklist/)

## Support

- **Render Support**: https://render.com/support
- **Django Issues**: Check logs and Django documentation
- **Firebase Issues**: Firebase console → Logs
- **Razorpay Issues**: Razorpay dashboard → API Logs
