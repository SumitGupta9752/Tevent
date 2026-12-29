from django.contrib import admin
from .models import Subscription


@admin.register(Subscription)
class SubscriptionAdmin(admin.ModelAdmin):
    list_display = ['user', 'plan', 'status', 'leads_remaining', 'start_date', 'end_date']
    list_filter = ['status', 'plan', 'created_at']
    search_fields = ['user__email']
    readonly_fields = ['start_date', 'end_date', 'created_at', 'updated_at']
