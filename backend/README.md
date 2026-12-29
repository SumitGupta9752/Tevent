# Tevent Backend - Django REST API

A production-ready Django REST Framework backend for the Tevent event vendor marketplace platform.

## Features

- **User Authentication**: Firebase-based email authentication
- **User Profiles**: Vendor and event planner profiles with custom fields
- **Plans & Pricing**: Multiple subscription plans with discounts
- **Coupons System**: Apply discount codes to plans
- **Razorpay Integration**: Secure payment processing
- **Subscriptions**: Track user subscriptions and leads
- **Admin Panel**: Django admin with model management
- **API Documentation**: Interactive Swagger/OpenAPI documentation

## Project Structure

```
tevent_backend/
├── tevent/                      # Main Django project
│   ├── settings.py             # Django settings
│   ├── urls.py                 # URL routing
│   ├── wsgi.py                 # WSGI configuration
│   └── asgi.py                 # ASGI configuration
├── accounts/                    # User authentication & profiles
│   ├── models.py               # CustomUser, UserProfile, VerificationToken
│   ├── views.py                # Authentication views
│   ├── serializers.py          # Serializers
│   ├── authentication.py       # Firebase authentication
│   └── urls.py                 # Account URLs
├── plans/                       # Plans and pricing
│   ├── models.py               # Plan, Coupon
│   ├── views.py                # Plan views
│   ├── serializers.py          # Serializers
│   └── urls.py                 # Plan URLs
├── subscriptions/              # User subscriptions
│   ├── models.py               # Subscription
│   ├── views.py                # Subscription & payment views
│   ├── serializers.py          # Serializers
│   └── urls.py                 # Subscription URLs
├── payments/                    # Payment tracking
│   ├── models.py               # Payment
│   ├── admin.py                # Admin configuration
│   └── urls.py                 # Payment URLs
├── manage.py                   # Django management script
├── requirements.txt            # Project dependencies
├── .env.example                # Environment variables template
└── README.md                   # This file
```

## Installation

### Prerequisites
- Python 3.9+
- pip or conda

### Setup Steps

1. **Clone the repository**
   ```bash
   cd c:\Users\MS\tevent_backend
   ```

2. **Create and activate virtual environment**
   ```bash
   # Using venv
   python -m venv venv
   venv\Scripts\activate
   
   # Or using conda
   # conda create -n tevent python=3.9
   # conda activate tevent
   ```

3. **Install dependencies**
   ```bash
   pip install -r requirements.txt
   ```

4. **Create .env file**
   ```bash
   copy .env.example .env
   ```
   - Edit `.env` and fill in your configuration values
   - Add your Firebase credentials
   - Add your Razorpay keys

5. **Apply migrations**
   ```bash
   python manage.py migrate
   ```

6. **Create superuser**
   ```bash
   python manage.py createsuperuser
   ```

7. **Run development server**
   ```bash
   python manage.py runserver
   ```

Server will start at `http://localhost:8000`

## API Endpoints

### Authentication
- `POST /api/accounts/firebase-auth/` - Authenticate with Firebase token
- `POST /api/accounts/register/` - Register new user
- `GET /api/accounts/users/me/` - Get current user profile

### Plans
- `GET /api/plans/` - List all active plans
- `GET /api/plans/all_plans/` - Get plans grouped by user type
- `POST /api/plans/coupons/apply/` - Apply coupon to plan
- `GET /api/plans/coupons/validate/` - Validate coupon code

### Subscriptions
- `GET /api/subscriptions/` - List user's subscriptions
- `GET /api/subscriptions/active/` - Get active subscription
- `POST /api/subscriptions/create-order/` - Create Razorpay order
- `POST /api/subscriptions/verify-payment/` - Verify payment signature

### Payments
- `GET /api/subscriptions/history/` - Payment history

## Authentication Flow

### Firebase Authentication

1. **Frontend**: User logs in with Firebase
   - Firebase returns ID token
   - Send token to backend

2. **Backend**: Verify and create user
   ```
   POST /api/accounts/firebase-auth/
   {
     "id_token": "firebase_id_token",
     "user_type": "vendor"  # or "planner"
   }
   ```

3. **Response**: User object and token

### Using Authenticated Endpoints

Include Firebase token in Authorization header:
```
Authorization: Bearer {firebase_id_token}
```

## Payment Flow

### Order Creation

1. User selects plan and optionally applies coupon
   ```
   POST /api/subscriptions/create-order/
   {
     "plan_id": "vendor-12",
     "coupon_code": "SAVE10"
   }
   ```

2. Get Razorpay order details
   - `razorpay_order_id`
   - `amount`
   - `payment_gateway_key`

3. Frontend opens Razorpay checkout

### Payment Verification

After successful payment, verify signature:
```
POST /api/subscriptions/verify-payment/
{
  "razorpay_payment_id": "pay_...",
  "razorpay_order_id": "order_...",
  "razorpay_signature": "signature..."
}
```

Response creates subscription automatically.

## Database Models

### CustomUser
- Email-based authentication
- Firebase UID mapping
- User type (vendor/planner)
- Profile information

### UserProfile
- Extended user information
- Vendor-specific fields (category, experience, bank details)
- Performance metrics (leads, bookings, ratings)

### Plan
- Pricing tiers
- Leads included
- Features list
- Discounts

### Subscription
- User plan subscription
- Leads tracking
- Razorpay payment reference
- Validity period

### Payment
- Payment history
- Razorpay integration
- Status tracking
- Coupon tracking

### Coupon
- Discount codes
- Validity dates
- Usage limits
- Discount calculation

## Admin Panel

Access at `http://localhost:8000/admin`

Manage:
- Users and profiles
- Plans and coupons
- Subscriptions
- Payments
- Verification tokens

## Testing

### Create Sample Data

```bash
python manage.py shell
```

```python
from plans.models import Plan

# Create vendor plans
Plan.objects.create(
    id='vendor-5',
    name='Starter',
    price=49,
    leads=5,
    user_type='vendor',
    features=['5 High-quality leads', 'Direct chat', '7-day validity']
)

Plan.objects.create(
    id='vendor-12',
    name='Professional',
    price=99,
    leads=12,
    user_type='vendor',
    is_recommended=True,
    features=['12 High-quality leads', 'Direct chat', 'Advanced analytics']
)
```

## Environment Variables

| Variable | Description |
|----------|-------------|
| `DEBUG` | Debug mode (True/False) |
| `SECRET_KEY` | Django secret key |
| `ALLOWED_HOSTS` | Comma-separated allowed hosts |
| `RAZORPAY_KEY_ID` | Razorpay API key |
| `RAZORPAY_KEY_SECRET` | Razorpay secret key |
| `FIREBASE_PROJECT_ID` | Firebase project ID |
| `CORS_ALLOWED_ORIGINS` | CORS allowed origins |

## Deployment

### Production Settings

1. Set `DEBUG=False` in `.env`
2. Use strong `SECRET_KEY`
3. Configure `ALLOWED_HOSTS`
4. Use PostgreSQL database
5. Set up static files serving
6. Configure email backend
7. Use HTTPS only
8. Set secure cookies

### Database Migration
```bash
python manage.py migrate --no-input
```

### Collect Static Files
```bash
python manage.py collectstatic --no-input
```

## API Documentation

Swagger UI available at:
- `http://localhost:8000/api/docs/` - Interactive API docs
- `http://localhost:8000/api/schema/` - OpenAPI schema

## Troubleshooting

### Firebase Authentication Error
- Verify Firebase credentials in `.env`
- Check Firebase project is active
- Ensure Firebase Admin SDK is initialized

### Razorpay Payment Error
- Verify Razorpay keys are correct
- Test in sandbox mode first
- Check currency is INR

### CORS Issues
- Add frontend URL to `CORS_ALLOWED_ORIGINS`
- Restart Django server
- Clear browser cache

## License

This project is licensed under the MIT License.

## Support

For issues and questions:
- Email: support@tevent.com
- Documentation: See inline code comments
