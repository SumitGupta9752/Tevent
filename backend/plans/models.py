from django.db import models


class Plan(models.Model):
    """Pricing plans for vendors and planners."""

    USER_TYPE_CHOICES = (
        ('vendor', 'Vendor/Partner'),
        ('planner', 'Event Planner'),
    )

    id = models.CharField(max_length=50, primary_key=True, unique=True)
    name = models.CharField(max_length=100)
    description = models.TextField()
    price = models.DecimalField(max_digits=10, decimal_places=2)
    currency = models.CharField(max_length=3, default='INR')
    leads = models.IntegerField()
    validity_days = models.IntegerField(default=30, help_text='Lead validity in days')
    discount_percentage = models.FloatField(default=0, help_text='Discount percentage')
    is_recommended = models.BooleanField(default=False)
    user_type = models.CharField(max_length=10, choices=USER_TYPE_CHOICES)
    features = models.JSONField(default=list, help_text='List of features included in plan')
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['user_type', 'price']
        verbose_name = 'Plan'
        verbose_name_plural = 'Plans'
        indexes = [
            models.Index(fields=['user_type']),
            models.Index(fields=['is_active']),
        ]

    def __str__(self):
        return f'{self.name} - {self.user_type}'

    @property
    def final_price(self):
        """Calculate final price after discount."""
        discount_amount = (self.price * self.discount_percentage) / 100
        return self.price - discount_amount


class Coupon(models.Model):
    """Discount coupons."""

    DISCOUNT_TYPE_CHOICES = (
        ('percentage', 'Percentage'),
        ('fixed', 'Fixed Amount'),
    )

    code = models.CharField(max_length=50, unique=True, db_index=True)
    description = models.CharField(max_length=255, blank=True)
    discount_type = models.CharField(max_length=20, choices=DISCOUNT_TYPE_CHOICES)
    discount_value = models.DecimalField(max_digits=10, decimal_places=2)
    min_amount = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    max_discount = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    usage_limit = models.IntegerField(null=True, blank=True)
    usage_count = models.IntegerField(default=0)
    start_date = models.DateField()
    expiry_date = models.DateField()
    is_active = models.BooleanField(default=True)
    applicable_plans = models.JSONField(default=list, help_text='List of plan IDs this coupon applies to. Empty = all plans')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Coupon'
        verbose_name_plural = 'Coupons'
        indexes = [
            models.Index(fields=['code']),
            models.Index(fields=['is_active']),
        ]

    def __str__(self):
        return f'{self.code} - {self.discount_value} {self.discount_type}'

    def is_valid(self):
        """Check if coupon is still valid."""
        from django.utils import timezone
        today = timezone.now().date()
        return (
            self.is_active and
            self.start_date <= today <= self.expiry_date and
            (self.usage_limit is None or self.usage_count < self.usage_limit)
        )

    def apply_discount(self, amount):
        """Calculate discount amount."""
        if not self.is_valid():
            return 0

        if self.min_amount and amount < self.min_amount:
            return 0

        if self.discount_type == 'percentage':
            discount = (amount * self.discount_value) / 100
            if self.max_discount:
                discount = min(discount, self.max_discount)
            return discount
        else:  # fixed
            return min(self.discount_value, amount)
