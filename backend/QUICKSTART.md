# Quick Start Guide - Tevent Backend

## 1. Initial Setup (First Time)

```bash
# Navigate to backend directory
cd c:\Users\MS\tevent_backend

# Create virtual environment
python -m venv venv

# Activate virtual environment
venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Copy .env.example to .env
copy .env.example .env

# Edit .env with your credentials
# - Firebase keys
# - Razorpay keys
```

## 2. Database Setup

```bash
# Run migrations
python manage.py migrate

# Create admin user
python manage.py createsuperuser

# Create sample plans (optional)
python manage.py loaddata initial_plans.json  # if available
```

## 3. Run Development Server

```bash
python manage.py runserver
```

The API will be available at: `http://localhost:8000`

## 4. Setup URLs

### Frontend API Base URL
Update `src/lib/api.ts`:
```typescript
const API_BASE_URL = 'http://localhost:8000/api'
```

### Available URLs
- API Documentation: `http://localhost:8000/api/docs/`
- Admin Panel: `http://localhost:8000/admin/`
- API Schema: `http://localhost:8000/api/schema/`

## 5. Testing API

### Get All Plans
```bash
curl http://localhost:8000/api/plans/all_plans/
```

### Firebase Authentication
```bash
curl -X POST http://localhost:8000/api/accounts/firebase-auth/ \
  -H "Content-Type: application/json" \
  -d '{
    "id_token": "your_firebase_token",
    "user_type": "vendor"
  }'
```

### Create Order
```bash
curl -X POST http://localhost:8000/api/subscriptions/create-order/ \
  -H "Authorization: Bearer your_firebase_token" \
  -H "Content-Type: application/json" \
  -d '{
    "plan_id": "vendor-12",
    "coupon_code": ""
  }'
```

## 6. Firebase Setup

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Create a new project or select existing
3. Get your credentials:
   - Go to Project Settings
   - Copy credentials to `.env`:
     - FIREBASE_API_KEY
     - FIREBASE_AUTH_DOMAIN
     - FIREBASE_PROJECT_ID
     - etc.

## 7. Razorpay Setup

1. Go to [Razorpay Dashboard](https://dashboard.razorpay.com/)
2. Get API Keys from Settings > API Keys
3. Copy to `.env`:
   - RAZORPAY_KEY_ID
   - RAZORPAY_KEY_SECRET

## 8. Create Sample Plans

```bash
python manage.py shell
```

```python
from plans.models import Plan

# Vendor plans
Plan.objects.create(
    id='vendor-5',
    name='Starter',
    description='Perfect for getting started',
    price=49,
    leads=5,
    user_type='vendor',
    features=['5 High-quality leads', 'Direct chat', '7-day validity'],
    is_active=True
)

Plan.objects.create(
    id='vendor-12',
    name='Professional',
    description='Most popular choice',
    price=99,
    leads=12,
    user_type='vendor',
    is_recommended=True,
    features=['12 High-quality leads', 'Advanced analytics', 'Priority support'],
    is_active=True
)

Plan.objects.create(
    id='vendor-20',
    name='Enterprise',
    description='For serious vendors',
    price=149,
    leads=20,
    user_type='vendor',
    features=['20 leads', 'Dedicated manager', 'Custom filters'],
    is_active=True
)
```

## 9. Troubleshooting

### CORS Error
- Add frontend URL to `CORS_ALLOWED_ORIGINS` in `.env`
- Restart Django server

### Firebase Error
- Check `.env` for correct Firebase credentials
- Verify Firebase project is active

### Razorpay Error
- Verify API keys in `.env`
- Check if using test/sandbox keys

### Database Error
```bash
# Reset database
rm db.sqlite3
python manage.py migrate
```

## 10. Project Structure

```
tevent_backend/
├── accounts/        # User auth & profiles
├── plans/          # Pricing & coupons
├── subscriptions/  # Subscriptions & payments
├── payments/       # Payment tracking
├── tevent/         # Main project settings
├── manage.py
└── README.md
```

## 11. Common Commands

```bash
# Create migrations
python manage.py makemigrations

# Apply migrations
python manage.py migrate

# Create superuser
python manage.py createsuperuser

# Django shell
python manage.py shell

# Collect static files
python manage.py collectstatic

# Run tests
python manage.py test
```

## 12. Admin Panel

1. Go to `http://localhost:8000/admin/`
2. Login with superuser credentials
3. Manage:
   - Users and profiles
   - Plans and coupons
   - Subscriptions
   - Payments
