from django.contrib import admin
from .models import Plan, Coupon


@admin.register(Plan)
class PlanAdmin(admin.ModelAdmin):
    list_display = ['id', 'name', 'user_type', 'price', 'leads', 'is_recommended', 'is_active']
    list_filter = ['user_type', 'is_recommended', 'is_active']
    search_fields = ['name', 'id']


@admin.register(Coupon)
class CouponAdmin(admin.ModelAdmin):
    list_display = ['code', 'discount_type', 'discount_value', 'usage_count', 'is_active', 'expiry_date']
    list_filter = ['is_active', 'discount_type', 'expiry_date']
    search_fields = ['code']
