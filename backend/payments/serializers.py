from rest_framework import serializers


class PaymentSerializer(serializers.Serializer):
    razorpay_order_id = serializers.CharField(read_only=True)
    razorpay_payment_id = serializers.CharField(read_only=True, allow_blank=True)
    plan = serializers.DictField(read_only=True)
    amount = serializers.FloatField(read_only=True)
    final_amount = serializers.FloatField(read_only=True)
    discount_amount = serializers.FloatField(read_only=True)
    currency = serializers.CharField(read_only=True)
    status = serializers.CharField(read_only=True)
    coupon_code = serializers.CharField(read_only=True, allow_blank=True)
    created_at = serializers.CharField(read_only=True)
    completed_at = serializers.CharField(read_only=True, allow_blank=True)
