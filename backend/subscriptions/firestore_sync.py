from datetime import timedelta

from django.utils import timezone
from firebase_admin import firestore

from accounts.authentication import initialize_firebase_admin
from plans.firestore_sync import get_plans_from_firestore


def _get_client():
    initialize_firebase_admin()
    return firestore.client()


def get_plan_by_id(plan_id):
    grouped = get_plans_from_firestore()
    for item in grouped.get('vendors', []) + grouped.get('planners', []):
        if item.get('id') == plan_id:
            return item
    return None


def get_coupon_by_code(code):
    if not code:
        return None
    doc = _get_client().collection('coupons').document(code.upper()).get()
    return doc.to_dict() if doc.exists else None


def coupon_is_valid(coupon):
    if not coupon:
        return False

    today = timezone.now().date().isoformat()
    return (
        coupon.get('is_active', True) and
        coupon.get('start_date', today) <= today <= coupon.get('expiry_date', today) and
        (
            coupon.get('usage_limit') is None or
            coupon.get('usage_count', 0) < coupon.get('usage_limit')
        )
    )


def apply_coupon_discount(coupon, amount):
    if not coupon_is_valid(coupon):
        return 0

    min_amount = coupon.get('min_amount')
    if min_amount is not None and amount < float(min_amount):
        return 0

    if coupon.get('discount_type') == 'percentage':
        discount = (amount * float(coupon.get('discount_value', 0))) / 100
        max_discount = coupon.get('max_discount')
        if max_discount is not None:
            discount = min(discount, float(max_discount))
        return discount

    return min(float(coupon.get('discount_value', 0)), amount)


def upsert_payment(payment_data):
    _get_client().collection('payments').document(payment_data['razorpay_order_id']).set(payment_data)


def get_payment_by_order(firebase_uid, order_id):
    doc = _get_client().collection('payments').document(order_id).get()
    if not doc.exists:
        return None

    payment = doc.to_dict()
    if payment.get('firebase_uid') != firebase_uid:
        return None
    return payment


def list_payments(firebase_uid):
    docs = (
        _get_client()
        .collection('payments')
        .where('firebase_uid', '==', firebase_uid)
        .stream()
    )
    payments = [doc.to_dict() for doc in docs]
    return sorted(payments, key=lambda item: item.get('created_at', ''), reverse=True)


def upsert_subscription(subscription_id, subscription_data):
    _get_client().collection('subscriptions').document(subscription_id).set(subscription_data)


def list_subscriptions(firebase_uid):
    docs = (
        _get_client()
        .collection('subscriptions')
        .where('firebase_uid', '==', firebase_uid)
        .stream()
    )
    subscriptions = [doc.to_dict() for doc in docs]
    return sorted(subscriptions, key=lambda item: item.get('created_at', ''), reverse=True)


def get_active_subscription(firebase_uid):
    for subscription in list_subscriptions(firebase_uid):
        if subscription.get('status') == 'active':
            return subscription
    return None


def build_subscription_data(firebase_uid, payment, payment_id):
    now = timezone.now()
    plan = payment['plan']
    validity_days = int(plan.get('validity_days', 30))
    end_date = now + timedelta(days=validity_days)

    return {
        'id': payment['razorpay_order_id'],
        'firebase_uid': firebase_uid,
        'plan': plan,
        'status': 'active',
        'leads_remaining': int(plan.get('leads', 0)),
        'leads_used': 0,
        'razorpay_payment_id': payment_id,
        'razorpay_order_id': payment['razorpay_order_id'],
        'amount_paid': payment['final_amount'],
        'coupon_code': payment.get('coupon_code', ''),
        'discount_amount': payment.get('discount_amount', 0),
        'start_date': now.isoformat(),
        'end_date': end_date.isoformat(),
        'created_at': now.isoformat(),
        'updated_at': now.isoformat(),
        'is_active': True,
        'days_remaining': validity_days,
    }
