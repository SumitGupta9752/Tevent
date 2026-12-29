from django.db import models
from django.utils import timezone
from datetime import timedelta
from accounts.models import CustomUser
from plans.models import Plan


class Subscription(models.Model):
    """User subscriptions to plans."""

    STATUS_CHOICES = (
        ('active', 'Active'),
        ('inactive', 'Inactive'),
        ('expired', 'Expired'),
        ('cancelled', 'Cancelled'),
        ('pending', 'Pending'),
    )

    user = models.ForeignKey(CustomUser, on_delete=models.CASCADE, related_name='subscriptions')
    plan = models.ForeignKey(Plan, on_delete=models.PROTECT, related_name='subscriptions')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='pending')
    leads_remaining = models.IntegerField()
    leads_used = models.IntegerField(default=0)
    razorpay_payment_id = models.CharField(max_length=255, blank=True, unique=True, null=True)
    razorpay_order_id = models.CharField(max_length=255, blank=True)
    amount_paid = models.DecimalField(max_digits=10, decimal_places=2)
    coupon_code = models.CharField(max_length=50, blank=True)
    discount_amount = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    start_date = models.DateTimeField(auto_now_add=True)
    end_date = models.DateTimeField()
    cancelled_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Subscription'
        verbose_name_plural = 'Subscriptions'
        indexes = [
            models.Index(fields=['user', 'status']),
            models.Index(fields=['status']),
        ]

    def __str__(self):
        return f'{self.user.email} - {self.plan.name} ({self.status})'

    def save(self, *args, **kwargs):
        """Set end date if not already set."""
        if not self.end_date:
            self.end_date = timezone.now() + timedelta(days=self.plan.validity_days)
        super().save(*args, **kwargs)

    @property
    def is_active(self) -> bool:
        """Check if subscription is active."""
        return self.status == 'active' and self.end_date > timezone.now()

    @property
    def days_remaining(self) -> int:
        """Days remaining until subscription expires."""
        if self.is_active:
            return (self.end_date - timezone.now()).days
        return 0

    def use_lead(self):
        """Use one lead from the subscription."""
        if self.leads_remaining > 0:
            self.leads_remaining -= 1
            self.leads_used += 1
            self.save()
            return True
        return False

    def activate(self):
        """Mark subscription as active."""
        self.status = 'active'
        self.save()

    def expire(self):
        """Mark subscription as expired."""
        self.status = 'expired'
        self.save()

    def cancel(self):
        """Cancel subscription."""
        self.status = 'cancelled'
        self.cancelled_at = timezone.now()
        self.save()
