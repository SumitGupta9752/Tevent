from django.contrib import admin
from .models import CustomUser, VendorProfile, PlannerPackage, VerificationToken


@admin.register(CustomUser)
class CustomUserAdmin(admin.ModelAdmin):
    list_display = ['email', 'name', 'role', 'is_verified', 'is_active', 'created_at']
    list_filter = ['role', 'is_verified', 'is_active', 'created_at']
    search_fields = ['email', 'name', 'mobile']
    readonly_fields = ['created_at', 'updated_at', 'firebase_uid', 'user_id']
    fieldsets = (
        ('Authentication', {
            'fields': ('email', 'firebase_uid', 'user_id', 'password')
        }),
        ('Profile', {
            'fields': ('name', 'mobile', 'role', 'profilepic')
        }),
        ('Status', {
            'fields': ('is_verified', 'is_active', 'is_staff', 'is_superuser')
        }),
        ('Timestamps', {
            'fields': ('created_at', 'updated_at', 'last_login'),
            'classes': ('collapse',)
        }),
    )


@admin.register(VendorProfile)
class VendorProfileAdmin(admin.ModelAdmin):
    list_display = ['business_name', 'user', 'category', 'rating', 'is_active', 'created_at']
    list_filter = ['category', 'is_active', 'rating', 'created_at']
    search_fields = ['business_name', 'user__email', 'location']
    readonly_fields = ['created_at', 'updated_at', 'user_id']
    fieldsets = (
        ('Business Info', {
            'fields': ('user', 'user_id', 'business_name', 'category', 'location')
        }),
        ('Details', {
            'fields': ('description', 'services', 'service_details', 'pricing')
        }),
        ('Media', {
            'fields': ('images', 'image')
        }),
        ('Ratings', {
            'fields': ('rating', 'rating_count', 'rating_total')
        }),
        ('Status', {
            'fields': ('is_active',)
        }),
        ('Timestamps', {
            'fields': ('created_at', 'updated_at'),
            'classes': ('collapse',)
        }),
    )


@admin.register(PlannerPackage)
class PlannerPackageAdmin(admin.ModelAdmin):
    list_display = ['package_name', 'business_name', 'user', 'is_active', 'created_at']
    list_filter = ['is_active', 'created_at']
    search_fields = ['package_name', 'business_name', 'location', 'user__email']
    readonly_fields = ['created_at', 'updated_at', 'package_id', 'user_id']
    fieldsets = (
        ('Package Info', {
            'fields': ('user', 'user_id', 'package_id', 'package_name', 'business_name', 'location')
        }),
        ('Details', {
            'fields': ('description', 'service_details', 'services', 'pricing')
        }),
        ('Media', {
            'fields': ('images',)
        }),
        ('Status', {
            'fields': ('is_active',)
        }),
        ('Timestamps', {
            'fields': ('created_at', 'updated_at'),
            'classes': ('collapse',)
        }),
    )


@admin.register(VerificationToken)
class VerificationTokenAdmin(admin.ModelAdmin):
    list_display = ['user', 'token_type', 'is_used', 'created_at', 'expires_at']
    list_filter = ['token_type', 'is_used', 'created_at']
    search_fields = ['user__email']
    readonly_fields = ['created_at', 'token']
