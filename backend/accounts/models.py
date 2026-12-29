from django.db import models
from django.contrib.auth.models import AbstractBaseUser, PermissionsMixin, BaseUserManager
from django.utils import timezone


class CustomUserManager(BaseUserManager):
    """Custom user manager for email-based authentication."""

    def create_user(self, email, password=None, **extra_fields):
        if not email:
            raise ValueError('Email is required')
        email = self.normalize_email(email)
        user = self.model(email=email, **extra_fields)
        user.set_password(password)
        user.save(using=self._db)
        return user

    def create_superuser(self, email, password=None, **extra_fields):
        extra_fields.setdefault('is_staff', True)
        extra_fields.setdefault('is_superuser', True)
        return self.create_user(email, password, **extra_fields)


class CustomUser(AbstractBaseUser, PermissionsMixin):
    """
    Custom user model matching Firestore users/{userId} schema.
    
    Firestore fields:
    - email
    - name
    - mobile
    - role (always EventHoster for mobile users)
    - profilepic (optional)
    - createdAt
    """

    ROLE_CHOICES = (
        ('EventHoster', 'Event Hoster'),
        ('Vendor', 'Vendor'),
        ('EventPlanner', 'Event Planner'),
    )

    # Firebase/Firestore ID
    firebase_uid = models.CharField(max_length=255, unique=True, db_index=True)
    user_id = models.CharField(max_length=255, unique=True, db_index=True)  # Same as Firestore userId

    # Core fields matching Firestore schema
    email = models.EmailField(unique=True, db_index=True)
    name = models.CharField(max_length=255, default='')
    mobile = models.CharField(max_length=20, blank=True)
    role = models.CharField(max_length=50, choices=ROLE_CHOICES)
    profilepic = models.URLField(blank=True, null=True)  # Firestore stores URL

    # Account status
    is_active = models.BooleanField(default=True)
    is_staff = models.BooleanField(default=False)
    is_verified = models.BooleanField(default=False)

    # Timestamps matching Firestore
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    last_login = models.DateTimeField(null=True, blank=True)

    objects = CustomUserManager()

    USERNAME_FIELD = 'email'
    REQUIRED_FIELDS = []

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'User'
        verbose_name_plural = 'Users'
        indexes = [
            models.Index(fields=['email']),
            models.Index(fields=['firebase_uid']),
            models.Index(fields=['user_id']),
        ]
        swappable = 'AUTH_USER_MODEL'

    def __str__(self):
        return f"{self.name} ({self.email})"


class VendorProfile(models.Model):
    """
    Vendor profile matching Firestore vendor/{userId} schema.
    
    Firestore fields:
    - role (Vendor or EventPlanner)
    - userId
    - businessName
    - category
    - services (array, optional)
    - location
    - description
    - serviceDetails (optional)
    - pricing
    - rating
    - ratingCount
    - ratingTotal (optional)
    - images (array)
    - image (legacy single image, optional)
    - isActive
    - createdAt
    - Legacy: name, serviceType, priceRange, experience
    """

    CATEGORY_CHOICES = (
        ('photographer', 'Photographer'),
        ('videographer', 'Videographer'),
        ('dj', 'DJ/Music'),
        ('catering', 'Catering'),
        ('decorator', 'Decorator'),
        ('florist', 'Florist'),
        ('makeup', 'Makeup Artist'),
        ('invitation', 'Invitation Designer'),
        ('transportation', 'Transportation'),
        ('venue', 'Venue'),
        ('other', 'Other'),
    )

    # Link to user
    user = models.OneToOneField(CustomUser, on_delete=models.CASCADE, related_name='vendor_profile')
    firestore_user_id = models.CharField(max_length=255, unique=True, db_index=True)  # Firestore userId
    vendor_data = models.JSONField(default=dict, blank=True, help_text="Raw vendor document keyed by user_id")

    # Core vendor fields
    business_name = models.CharField(max_length=255)
    category = models.CharField(max_length=100, choices=CATEGORY_CHOICES)
    location = models.CharField(max_length=255)
    description = models.TextField(blank=True)
    
    # Services and details
    services = models.JSONField(default=list, blank=True, help_text="Array of services offered")
    service_details = models.TextField(blank=True, help_text="Detailed service description")
    
    # Pricing and ratings
    pricing = models.CharField(max_length=255, blank=True, default='', help_text="Pricing as string (e.g., '12000')")
    rating = models.IntegerField(default=0)
    rating_count = models.IntegerField(default=0)
    rating_total = models.FloatField(default=0.0, blank=True, null=True)
    
    # Images
    images = models.JSONField(default=list, blank=True, help_text="Array of image URLs")
    image = models.URLField(blank=True, null=True, help_text="Legacy single image URL")
    
    # Status
    is_active = models.BooleanField(default=True)
    
    # Legacy fields (optional)
    name = models.CharField(max_length=255, blank=True)  # Legacy
    service_type = models.CharField(max_length=100, blank=True)  # Legacy
    price_range = models.CharField(max_length=50, blank=True)  # Legacy
    experience = models.IntegerField(default=0, blank=True)  # Legacy years of experience
    
    # Timestamps
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Vendor Profile'
        verbose_name_plural = 'Vendor Profiles'
        
    def __str__(self):
        return f"{self.business_name} ({self.user.email})"


class PlannerPackage(models.Model):
    """
    Planner/Package model matching Firestore planner/{userId}/packages schema.
    
    Firestore fields:
    - packageId
    - packageName
    - businessName
    - location
    - description
    - serviceDetails
    - services
    - pricing
    - images
    - createdAt
    - isActive
    """

    # Link to user (for admin/planner)
    user = models.ForeignKey(CustomUser, on_delete=models.CASCADE, related_name='planner_packages')
    firestore_user_id = models.CharField(max_length=255, db_index=True)  # Firestore userId
    
    # Package ID from Firestore
    package_id = models.CharField(max_length=255, unique=True, db_index=True)
    
    # Core package fields
    package_name = models.CharField(max_length=255)
    business_name = models.CharField(max_length=255)
    location = models.CharField(max_length=255)
    description = models.TextField(blank=True)
    
    # Service details
    service_details = models.TextField(blank=True)
    services = models.JSONField(default=list, blank=True, help_text="Array of services")
    
    # Pricing and images
    pricing = models.JSONField(blank=True, null=True, help_text="Pricing structure")
    images = models.JSONField(default=list, blank=True, help_text="Array of image URLs")
    
    # Status
    is_active = models.BooleanField(default=True)
    
    # Timestamps
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Planner Package'
        verbose_name_plural = 'Planner Packages'
        
    def __str__(self):
        return f"{self.package_name} - {self.business_name}"


class VerificationToken(models.Model):
    """Email verification tokens."""

    TOKEN_TYPE_CHOICES = (
        ('email_verification', 'Email Verification'),
        ('password_reset', 'Password Reset'),
    )

    user = models.ForeignKey(CustomUser, on_delete=models.CASCADE, related_name='verification_tokens')
    token = models.CharField(max_length=255, unique=True)
    token_type = models.CharField(max_length=20, choices=TOKEN_TYPE_CHOICES)
    created_at = models.DateTimeField(auto_now_add=True)
    expires_at = models.DateTimeField()
    is_used = models.BooleanField(default=False)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.token_type} token for {self.user.email}'

    def is_valid(self):
        """Check if token is still valid."""
        return not self.is_used and timezone.now() < self.expires_at

