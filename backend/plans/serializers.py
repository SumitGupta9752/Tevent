from rest_framework import serializers

from subscriptions.firestore_sync import get_coupon_by_code, get_plan_by_id, coupon_is_valid


class PlanSerializer(serializers.Serializer):
    id = serializers.CharField(read_only=True)
    name = serializers.CharField(read_only=True)
    description = serializers.CharField(read_only=True)
    price = serializers.FloatField(read_only=True)
    currency = serializers.CharField(read_only=True)
    leads = serializers.IntegerField(read_only=True)
    validity_days = serializers.IntegerField(read_only=True)
    discount_percentage = serializers.FloatField(read_only=True, default=0)
    is_recommended = serializers.BooleanField(read_only=True)
    features = serializers.ListField(child=serializers.CharField(), read_only=True)
    user_type = serializers.CharField(read_only=True)


class CouponSerializer(serializers.Serializer):
    code = serializers.CharField(read_only=True)
    description = serializers.CharField(read_only=True)
    discount_type = serializers.CharField(read_only=True)
    discount_value = serializers.FloatField(read_only=True)
    min_amount = serializers.FloatField(read_only=True)
    max_discount = serializers.FloatField(read_only=True)
    expiry_date = serializers.CharField(read_only=True)
    is_valid = serializers.BooleanField(read_only=True)


class ApplyCouponSerializer(serializers.Serializer):
    """Serializer for applying coupon to a Firestore plan."""
    coupon_code = serializers.CharField(required=True)
    plan_id = serializers.CharField(required=True)
    plan_type = serializers.ChoiceField(choices=['vendor', 'planner'], required=True)

    def validate_coupon_code(self, value):
        coupon = get_coupon_by_code(value.upper())
        if not coupon or not coupon_is_valid(coupon):
            raise serializers.ValidationError('Invalid or expired coupon code')
        return value.upper()

    def validate_plan_id(self, value):
        if not get_plan_by_id(value):
            raise serializers.ValidationError('Invalid plan ID')
        return value
