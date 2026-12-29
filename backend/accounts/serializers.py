import re

from django.utils import timezone
from rest_framework import serializers


class FirebaseAuthSerializer(serializers.Serializer):
    """Serializer for Firebase token authentication."""
    id_token = serializers.CharField(required=True, help_text="Firebase ID token")
    email = serializers.EmailField(required=False, help_text="User email")
    name = serializers.CharField(required=False, max_length=255, help_text="User display name")
    role = serializers.ChoiceField(
        choices=['EventHoster', 'Vendor', 'EventPlanner'],
        default='EventHoster',
        help_text="User role",
    )
    mobile = serializers.CharField(required=False, max_length=20, allow_blank=True, help_text="User phone number")
    profilepic = serializers.URLField(required=False, allow_blank=True, help_text="User profile picture URL")

    def validate_id_token(self, value):
        if not value or len(value) < 100:
            raise serializers.ValidationError('Invalid token format')
        return value


class EmailPasswordLoginSerializer(serializers.Serializer):
    """Serializer for Firebase email/password login."""
    email = serializers.EmailField(required=True, help_text="User email")
    password = serializers.CharField(
        required=True,
        write_only=True,
        trim_whitespace=False,
        style={'input_type': 'password'},
        help_text="User password",
    )

    def validate_password(self, value):
        if not value:
            raise serializers.ValidationError('Password is required')
        return value


class RegisterSerializer(serializers.Serializer):
    """Serializer for user registration with email/password."""
    email = serializers.EmailField(required=True, help_text="Email address")
    password = serializers.CharField(
        required=True,
        write_only=True,
        min_length=6,
        trim_whitespace=False,
        style={'input_type': 'password'},
        help_text="Password (minimum 6 characters)",
    )
    name = serializers.CharField(max_length=255, required=True, help_text="User display name")
    mobile = serializers.CharField(max_length=20, required=False, allow_blank=True, help_text="Phone number")
    role = serializers.ChoiceField(
        choices=['EventHoster', 'Vendor', 'EventPlanner'],
        default='EventHoster',
        help_text="User role",
    )
    profilepic = serializers.URLField(required=False, allow_blank=True, help_text="Profile picture URL")

    def validate_email(self, value):
        email_pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
        if not re.match(email_pattern, value):
            raise serializers.ValidationError('Invalid email format')
        return value.lower()

    def validate_password(self, value):
        if len(value) < 6:
            raise serializers.ValidationError('Password must be at least 6 characters')
        if not value:
            raise serializers.ValidationError('Password is required')
        return value

    def validate_mobile(self, value):
        if value:
            phone_pattern = r'^[0-9\-\+\s()]+$'
            if not re.match(phone_pattern, value):
                raise serializers.ValidationError('Invalid phone number format')
        return value


class UserProfileSerializer(serializers.Serializer):
    """Serializer for Firestore-backed user profiles."""
    firebase_uid = serializers.CharField(read_only=True)
    email = serializers.EmailField(read_only=True)
    name = serializers.CharField(read_only=True)
    mobile = serializers.CharField(read_only=True)
    role = serializers.CharField(read_only=True)
    profilepic = serializers.CharField(read_only=True)
    is_verified = serializers.BooleanField(read_only=True)
    created_at = serializers.CharField(read_only=True)
    updated_at = serializers.CharField(read_only=True)


class VendorOnboardingSerializer(serializers.Serializer):
    """Serializer for vendor profile setup stored in Firestore.
    
    Accepts both camelCase and snake_case field names for backwards compatibility.
    Normalizes all input to camelCase for Firestore storage.
    """
    businessName = serializers.CharField(max_length=255, required=False, allow_blank=True)
    business_name = serializers.CharField(max_length=255, required=False, allow_blank=True, write_only=True)
    
    category = serializers.CharField(max_length=100, required=False, allow_blank=True)
    
    location = serializers.CharField(max_length=255, required=True)
    description = serializers.CharField(required=False, allow_blank=True)
    
    pricing = serializers.CharField(required=False, allow_blank=True, help_text="Pricing as string")
    
    images = serializers.ListField(
        child=serializers.CharField(),
        required=False,
        help_text="Array of image URLs",
    )
    rating = serializers.IntegerField(required=False, default=0)
    
    isActive = serializers.BooleanField(required=False, default=True)
    is_active = serializers.BooleanField(required=False, allow_null=True, write_only=True)
    
    createdAt = serializers.CharField(required=False, allow_blank=True)
    created_at = serializers.CharField(required=False, allow_blank=True, write_only=True)
    
    role = serializers.CharField(required=False, allow_blank=True)

    def validate(self, data):
        """Normalize snake_case to camelCase and validate required fields."""
        # If business_name is provided (snake_case), use it for businessName
        if data.get('business_name'):
            data['businessName'] = data['business_name']
        
        # If is_active is provided (snake_case), use it for isActive
        if data.get('is_active') is not None:
            data['isActive'] = data['is_active']
        
        # If created_at is provided (snake_case), use it for createdAt
        if data.get('created_at'):
            data['createdAt'] = data['created_at']
        
        # Validate businessName is present
        if not data.get('businessName'):
            raise serializers.ValidationError({
                'businessName': 'This field is required.'
            })
        
        return data

    def to_vendor_payload(self):
        validated_data = self.validated_data
        return {
            'businessName': validated_data.get('businessName', '').strip(),
            'category': validated_data.get('category', ''),
            'location': validated_data.get('location', ''),
            'description': validated_data.get('description', ''),
            'pricing': validated_data.get('pricing', ''),
            'images': validated_data.get('images', []),
            'rating': validated_data.get('rating', 0),
            'isActive': validated_data.get('isActive', True),
            'createdAt': validated_data.get('createdAt') or timezone.now().isoformat(),
            'role': validated_data.get('role', 'vendor'),
        }


class UserDetailUpdateSerializer(serializers.Serializer):
    """Serializer for updating Firestore-backed user details."""
    name = serializers.CharField(max_length=255, required=False)
    mobile = serializers.CharField(max_length=20, required=False, allow_blank=True)
    profilepic = serializers.URLField(required=False, allow_blank=True)


class PlannerOnboardingSerializer(serializers.Serializer):
    """Serializer for first-time planner base profile onboarding."""
    name = serializers.CharField(max_length=255, required=False, allow_blank=True)
    email = serializers.EmailField(required=False)
    mobile = serializers.CharField(max_length=20, required=False, allow_blank=True)
    businessName = serializers.CharField(max_length=255, required=True)
    location = serializers.CharField(max_length=255, required=True)
    description = serializers.CharField(required=True)

    def validate_businessName(self, value):
        value = value.strip()
        if not value:
            raise serializers.ValidationError('Business name is required')
        return value

    def validate_location(self, value):
        value = value.strip()
        if not value:
            raise serializers.ValidationError('Location is required')
        return value

    def validate_description(self, value):
        value = value.strip()
        if not value:
            raise serializers.ValidationError('Description is required')
        return value


class PlannerPackageSerializer(serializers.Serializer):
    """Serializer for planner package creation and management."""
    package_id = serializers.CharField(max_length=255, required=False, read_only=True)
    package_name = serializers.CharField(max_length=255, required=True, help_text="Name of the package")
    location = serializers.CharField(max_length=255, required=False, allow_blank=True, help_text="Service location")
    description = serializers.CharField(required=False, allow_blank=True, help_text="Package description")
    
    service_details = serializers.CharField(required=False, allow_blank=True, help_text="Detailed service information")
    services = serializers.ListField(
        child=serializers.CharField(),
        required=False,
        help_text="Array of services offered",
    )
    
    pricing = serializers.JSONField(required=True, allow_null=False, help_text="Pricing structure")
    images = serializers.ListField(
        child=serializers.CharField(),
        required=False,
        help_text="Array of image URLs",
    )

    created_at = serializers.DateTimeField(read_only=True)
    updated_at = serializers.DateTimeField(read_only=True)

    def validate_package_name(self, value):
        if not value or len(value.strip()) == 0:
            raise serializers.ValidationError('Package name is required')
        return value.strip()

    def validate_location(self, value):
        return value.strip()

    def to_package_data(self, include_defaults=True):
        """Convert validated data to package model fields."""
        validated_data = self.validated_data
        fields = [
            'package_name',
            'location',
            'description',
            'service_details',
            'services',
            'pricing',
            'images',
        ]

        if not include_defaults:
            return {field: validated_data[field] for field in fields if field in validated_data}

        return {
            'package_name': validated_data.get('package_name', ''),
            'location': validated_data.get('location', ''),
            'description': validated_data.get('description', ''),
            'service_details': validated_data.get('service_details', ''),
            'services': validated_data.get('services', []),
            'pricing': validated_data['pricing'],
            'images': validated_data.get('images', []),
        }
