from rest_framework import serializers

from .firestore_sync import get_plan_by_id


class SubscriptionSerializer(serializers.Serializer):
    id = serializers.CharField(read_only=True)
    firebase_uid = serializers.CharField(read_only=True)
    plan = serializers.DictField(read_only=True)
    status = serializers.CharField(read_only=True)
    leads_remaining = serializers.IntegerField(read_only=True)
    leads_used = serializers.IntegerField(read_only=True)
    amount_paid = serializers.FloatField(read_only=True)
    start_date = serializers.CharField(read_only=True)
    end_date = serializers.CharField(read_only=True)
    days_remaining = serializers.IntegerField(read_only=True)
    is_active = serializers.BooleanField(read_only=True)
    razorpay_payment_id = serializers.CharField(read_only=True)
    razorpay_order_id = serializers.CharField(read_only=True)
    coupon_code = serializers.CharField(read_only=True)
    discount_amount = serializers.FloatField(read_only=True)


class CreateOrderSerializer(serializers.Serializer):
    """Serializer for creating Razorpay order."""
    plan_id = serializers.CharField(required=True)
    coupon_code = serializers.CharField(required=False, allow_blank=True)

    def validate_plan_id(self, value):
        if not get_plan_by_id(value):
            raise serializers.ValidationError('Invalid plan ID')
        return value


class VerifyPaymentSerializer(serializers.Serializer):
    """Serializer for verifying Razorpay payment."""
    razorpay_payment_id = serializers.CharField(required=True)
    razorpay_order_id = serializers.CharField(required=True)
    razorpay_signature = serializers.CharField(required=True)


class PaymentHealthSerializer(serializers.Serializer):
    """Serializer for payment health endpoint response."""
    success = serializers.BooleanField()
    payment_backend_ready = serializers.BooleanField()
    checks = serializers.DictField(child=serializers.BooleanField())
    endpoints = serializers.DictField(child=serializers.CharField())
