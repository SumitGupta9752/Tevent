import logging
import uuid

from django.utils import timezone
from rest_framework import exceptions, generics, status, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

from .authentication import FirebaseAuthentication, firebase_email_password_login, firebase_create_user
from .firestore_sync import (
    get_user_from_firestore,
    get_vendor_from_firestore,
    upsert_user_to_firestore,
    upsert_vendor_to_firestore,
    get_planner_from_firestore,
    upsert_planner_to_firestore,
    upsert_planner_package_to_firestore,
    get_planner_packages_from_firestore,
    get_planner_package_from_firestore,
    delete_planner_package_from_firestore,
)
from .serializers import (
    EmailPasswordLoginSerializer,
    FirebaseAuthSerializer,
    PlannerOnboardingSerializer,
    RegisterSerializer,
    UserDetailUpdateSerializer,
    UserProfileSerializer,
    VendorOnboardingSerializer,
    PlannerPackageSerializer,
)


logger = logging.getLogger('accounts')


def build_user_payload(decoded_token, overrides=None):
    overrides = overrides or {}
    return {
        'firebase_uid': decoded_token['uid'],
        'email': overrides.get('email') or decoded_token.get('email', ''),
        'name': overrides.get('name') or decoded_token.get('name', ''),
        'mobile': overrides.get('mobile', ''),
        'role': overrides.get('role', 'EventHoster'),
        'profilepic': overrides.get('profilepic') or decoded_token.get('picture', ''),
        'is_verified': bool(overrides.get('is_verified', decoded_token.get('email_verified', False))),
        'created_at': overrides.get('created_at') or decoded_token.get('auth_time'),
        'updated_at': overrides.get('updated_at') or decoded_token.get('iat'),
    }


def generate_package_id(firebase_uid):
    date_part = timezone.now().strftime('%Y%m%d')
    uid_part = (firebase_uid or 'user')[:6]
    random_part = uuid.uuid4().hex[:8].upper()
    return f'PKG-{date_part}-{uid_part}-{random_part}'


def resolve_planner_base_fields(firebase_uid, request, package_data=None):
    planner_profile = get_planner_from_firestore(firebase_uid) or {}
    package_data = package_data or {}

    planner_business_name = (
        planner_profile.get('businessName')
        or (package_data.get('business_name') or '').strip()
        or getattr(request.user, 'name', '')
        or ''
    )
    planner_location = (
        planner_profile.get('location')
        or (package_data.get('location') or '').strip()
        or ''
    )
    planner_description = (
        planner_profile.get('description')
        or (package_data.get('description') or '').strip()
        or ''
    )

    return planner_profile, planner_business_name, planner_location, planner_description


def build_planner_package_firestore_payload(package_id, package_data, created_at=None):
    now_iso = timezone.now().isoformat()
    return {
        'packageId': package_id,
        'packageName': package_data.get('package_name', ''),
        'businessName': package_data.get('business_name', ''),
        'location': package_data.get('location', ''),
        'description': package_data.get('description', ''),
        'serviceDetails': package_data.get('service_details', ''),
        'services': package_data.get('services', []),
        'pricing': package_data.get('pricing'),
        'images': package_data.get('images', []),
        'createdAt': created_at or now_iso,
        'updatedAt': now_iso,
        'isActive': True,
    }


def normalize_planner_package_response(package):
    return {
        'package_id': package.get('packageId', ''),
        'package_name': package.get('packageName', ''),
        'business_name': package.get('businessName', ''),
        'location': package.get('location', ''),
        'description': package.get('description', ''),
        'service_details': package.get('serviceDetails', ''),
        'services': package.get('services', []),
        'pricing': package.get('pricing'),
        'images': package.get('images', []),
        'created_at': package.get('createdAt'),
        'updated_at': package.get('updatedAt'),
        'is_active': package.get('isActive', True),
    }


class FirebaseAuthView(generics.CreateAPIView):
    """Authenticate a user with Firebase ID token and sync user profile to Firestore."""

    permission_classes = [AllowAny]
    serializer_class = FirebaseAuthSerializer

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        id_token = serializer.validated_data['id_token']

        try:
            auth_backend = FirebaseAuthentication()
            decoded_token = auth_backend.verify_token(id_token)
            existing_profile = get_user_from_firestore(decoded_token['uid'])
            user_payload = build_user_payload(decoded_token, {
                **existing_profile,
                **serializer.validated_data,
            })
            upsert_user_to_firestore(decoded_token['uid'], user_payload)

            return Response({
                'success': True,
                'message': 'Authentication successful',
                'user': UserProfileSerializer(user_payload).data,
                'token': id_token,
                'created': not bool(existing_profile),
            }, status=status.HTTP_200_OK)
        except Exception as exc:
            logger.error(f'Firebase auth error: {exc}')
            return Response({
                'success': False,
                'message': str(exc),
            }, status=status.HTTP_401_UNAUTHORIZED)


class EmailPasswordLoginView(generics.GenericAPIView):
    """Log in a Firebase user with email/password and return Firestore-backed profile details."""

    permission_classes = [AllowAny]
    serializer_class = EmailPasswordLoginSerializer

    def post(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        email = serializer.validated_data['email']
        password = serializer.validated_data['password']

        try:
            firebase_data = firebase_email_password_login(email, password)
            id_token = firebase_data['idToken']
            firebase_uid = firebase_data['localId']
            auth_backend = FirebaseAuthentication()
            decoded_token = auth_backend.verify_token(id_token)

            existing_profile = get_user_from_firestore(firebase_uid)
            user_payload = build_user_payload(decoded_token, {
                **existing_profile,
                'email': firebase_data.get('email', email).lower(),
                'name': firebase_data.get('displayName') or existing_profile.get('name') or 'User',
                'profilepic': firebase_data.get('photoUrl') or existing_profile.get('profilepic', ''),
                'is_verified': bool(decoded_token.get('email_verified', False)),
            })
            upsert_user_to_firestore(firebase_uid, user_payload)

            return Response({
                'success': True,
                'message': 'Login successful',
                'firebase_uid': firebase_uid,
                'token': id_token,
                'created': not bool(existing_profile),
                'user': UserProfileSerializer(user_payload).data,
            }, status=status.HTTP_200_OK)
        except exceptions.AuthenticationFailed as exc:
            return Response({
                'success': False,
                'message': str(exc),
            }, status=status.HTTP_401_UNAUTHORIZED)
        except Exception as exc:
            logger.error(f'Email/password login error: {exc}')
            return Response({
                'success': False,
                'message': 'Unable to log in',
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class UserRegistrationView(generics.CreateAPIView):
    """Register a new user: create Firebase account and store profile in Firestore."""

    permission_classes = [AllowAny]
    serializer_class = RegisterSerializer

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        email = serializer.validated_data['email']
        password = serializer.validated_data['password']
        name = serializer.validated_data['name']
        mobile = serializer.validated_data.get('mobile', '')
        role = serializer.validated_data.get('role', 'EventHoster')
        profilepic = serializer.validated_data.get('profilepic', '')

        try:
            # Create Firebase user account
            firebase_uid = firebase_create_user(email, password, display_name=name)

            # Build and store user profile in Firestore
            user_payload = {
                'firebase_uid': firebase_uid,
                'email': email,
                'name': name,
                'mobile': mobile,
                'role': role,
                'profilepic': profilepic,
                'is_verified': False,
            }
            upsert_user_to_firestore(firebase_uid, user_payload)

            return Response({
                'success': True,
                'message': 'Registration successful',
                'firebase_uid': firebase_uid,
                'user': UserProfileSerializer(user_payload).data,
            }, status=status.HTTP_201_CREATED)
        except exceptions.ValidationError as exc:
            return Response({
                'success': False,
                'message': str(exc.detail[0]) if exc.detail else 'Registration failed',
            }, status=status.HTTP_400_BAD_REQUEST)
        except Exception as exc:
            logger.error(f'User registration error: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to complete registration',
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class UserViewSet(viewsets.GenericViewSet):
    """Firestore-backed user management viewset."""

    permission_classes = [IsAuthenticated]
    http_method_names = ['get', 'patch', 'post']

    def get_serializer_class(self):
        if self.action in ['create_vendor', 'update_vendor']:
            return VendorOnboardingSerializer
        if self.action in ['create_planner', 'update_planner']:
            return PlannerOnboardingSerializer
        if self.action in ['create_planner_package', 'update_planner_package']:
            return PlannerPackageSerializer
        if self.action in ['update', 'partial_update', 'update_details']:
            return UserDetailUpdateSerializer
        return UserProfileSerializer

    @action(detail=False, methods=['get'])
    def me(self, request):
        firebase_uid = request.user.firebase_uid
        user_profile = get_user_from_firestore(firebase_uid)
        vendor_profile = get_vendor_from_firestore(firebase_uid)
        planner_profile = get_planner_from_firestore(firebase_uid)

        has_vendor_profile = bool(vendor_profile)
        has_planner_profile = bool(planner_profile)
        is_first_login = not has_vendor_profile and not has_planner_profile

        payload = {
            'firebase_uid': firebase_uid,
            'email': user_profile.get('email', request.user.email),
            'name': user_profile.get('name', request.user.name),
            'mobile': user_profile.get('mobile', request.user.mobile),
            'role': user_profile.get('role', request.user.role),
            'profilepic': user_profile.get('profilepic', request.user.profilepic),
            'is_verified': user_profile.get('is_verified', request.user.is_verified),
            'created_at': user_profile.get('created_at'),
            'updated_at': user_profile.get('updated_at'),
            'has_vendor_profile': has_vendor_profile,
            'has_planner_profile': has_planner_profile,
            'is_first_login': is_first_login,
            'vendor_profile': vendor_profile if has_vendor_profile else None,
            'planner_profile': planner_profile if has_planner_profile else None,
        }

        if has_vendor_profile:
            payload.update({
                'businessName': vendor_profile.get('businessName', ''),
                'category': vendor_profile.get('category', ''),
                'location': vendor_profile.get('location', ''),
                'description': vendor_profile.get('description', ''),
                'pricing': vendor_profile.get('pricing', ''),
                'images': vendor_profile.get('images', []),
                'rating': vendor_profile.get('rating', 0),
                'isActive': vendor_profile.get('isActive', True),
                'createdAt': vendor_profile.get('createdAt'),
                'role': vendor_profile.get('role', 'Vendor'),
            })

        if has_planner_profile:
            payload.update({
                'businessName': planner_profile.get('businessName', ''),
                'location': planner_profile.get('location', ''),
                'description': planner_profile.get('description', ''),
                'ownerName': planner_profile.get('ownerName', planner_profile.get('name', '')),
                'plannerCreatedAt': planner_profile.get('createdAt'),
                'plannerUpdatedAt': planner_profile.get('updatedAt'),
                'role': planner_profile.get('role', 'EventPlanner'),
            })
            if payload.get('role') == 'EventPlanner':
                payload['role'] = planner_profile.get('role', 'EventPlanner')

        if has_vendor_profile and has_planner_profile:
            payload['message'] = 'Both vendor and planner profiles exist for this user.'

        return Response(payload)

    @action(detail=False, methods=['patch'], serializer_class=UserDetailUpdateSerializer)
    def update_details(self, request):
        serializer = self.get_serializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)

        current_profile = get_user_from_firestore(request.user.firebase_uid)
        current_profile.update(serializer.validated_data)
        current_profile.setdefault('firebase_uid', request.user.firebase_uid)
        current_profile.setdefault('email', request.user.email)
        current_profile.setdefault('role', request.user.role)
        current_profile.setdefault('is_verified', request.user.is_verified)
        upsert_user_to_firestore(request.user.firebase_uid, current_profile)

        return Response({
            'success': True,
            'message': 'Profile updated successfully',
            'data': UserProfileSerializer(current_profile).data,
        }, status=status.HTTP_200_OK)

    @action(detail=False, methods=['post'], serializer_class=VendorOnboardingSerializer)
    def create_vendor(self, request):
        serializer = self.get_serializer(data=request.data)
        if not serializer.is_valid():
            logger.error(f'Vendor validation errors - Received data: {request.data}')
            logger.error(f'Validation errors: {serializer.errors}')
            return Response({
                'success': False,
                'message': 'Invalid vendor data',
                'errors': serializer.errors,
                'received_data': request.data,
            }, status=status.HTTP_400_BAD_REQUEST)

        firebase_uid = request.user.firebase_uid
        vendor_payload = serializer.to_vendor_payload()
        logger.info(f'Creating vendor payload: {vendor_payload}')
        upsert_vendor_to_firestore(firebase_uid, vendor_payload)

        current_profile = get_user_from_firestore(firebase_uid)
        current_profile.update({
            'firebase_uid': firebase_uid,
            'email': current_profile.get('email', request.user.email),
            'name': current_profile.get('name', request.user.name),
            'mobile': current_profile.get('mobile', request.user.mobile),
            'role': current_profile.get('role', request.user.role),
            'profilepic': current_profile.get('profilepic', request.user.profilepic),
            'is_verified': True,
        })
        upsert_user_to_firestore(firebase_uid, current_profile)

        return Response({
            'success': True,
            'message': 'Vendor profile saved successfully',
            'data': {
                firebase_uid: vendor_payload,
            },
        }, status=status.HTTP_201_CREATED)

    @action(detail=False, methods=['patch'], serializer_class=VendorOnboardingSerializer)
    def update_vendor(self, request):
        firebase_uid = request.user.firebase_uid
        current_vendor = get_vendor_from_firestore(firebase_uid)
        if not current_vendor:
            return Response({
                'success': False,
                'message': 'Vendor profile not found',
            }, status=status.HTTP_404_NOT_FOUND)

        updated_vendor = {**current_vendor, **request.data}
        serializer = self.get_serializer(data=updated_vendor, partial=True)
        serializer.is_valid(raise_exception=True)
        updated_vendor = serializer.to_vendor_payload()
        upsert_vendor_to_firestore(firebase_uid, updated_vendor)

        return Response({
            'success': True,
            'message': 'Vendor profile updated successfully',
            'data': {
                firebase_uid: updated_vendor,
            },
        }, status=status.HTTP_200_OK)

    @action(detail=False, methods=['get'])
    def vendor_profile(self, request):
        firebase_uid = request.user.firebase_uid
        vendor_profile = get_vendor_from_firestore(firebase_uid)
        if not vendor_profile:
            return Response({
                'success': False,
                'message': 'Vendor profile not found',
            }, status=status.HTTP_404_NOT_FOUND)

        return Response({
            'success': True,
            'data': {
                firebase_uid: vendor_profile,
            },
        }, status=status.HTTP_200_OK)

    @action(detail=False, methods=['post'])
    def verify_email(self, request):
        return Response({
            'success': False,
            'message': 'Use Firebase email verification instead of Django verification tokens.',
        }, status=status.HTTP_400_BAD_REQUEST)

    @action(detail=False, methods=['post'])
    def send_verification_email(self, request):
        return Response({
            'success': False,
            'message': 'Send verification emails from Firebase Auth on the client or a Firebase function.',
        }, status=status.HTTP_400_BAD_REQUEST)

    @action(detail=False, methods=['post'], serializer_class=PlannerOnboardingSerializer)
    def create_planner(self, request):
        """Create or update planner base profile from first-login onboarding."""
        serializer = self.get_serializer(data=request.data)
        if not serializer.is_valid():
            logger.error(f'Planner validation errors - Received data: {request.data}')
            logger.error(f'Validation errors: {serializer.errors}')
            return Response({
                'success': False,
                'message': 'Invalid planner data',
                'errors': serializer.errors,
                'received_data': request.data,
            }, status=status.HTTP_400_BAD_REQUEST)

        firebase_uid = request.user.firebase_uid
        onboarding = serializer.validated_data
        existing_planner_profile = get_planner_from_firestore(firebase_uid) or {}
        
        try:
            # Update user role to EventPlanner
            current_profile = get_user_from_firestore(firebase_uid)
            current_profile.update({
                'firebase_uid': firebase_uid,
                'email': onboarding.get('email') or current_profile.get('email', request.user.email),
                'name': onboarding.get('name') or current_profile.get('name', request.user.name),
                'mobile': onboarding.get('mobile') if onboarding.get('mobile') is not None else current_profile.get('mobile', request.user.mobile),
                'role': 'EventPlanner',
                'profilepic': current_profile.get('profilepic', request.user.profilepic),
                'is_verified': True,
            })
            upsert_user_to_firestore(firebase_uid, current_profile)
            
            # Create planner profile in Firestore
            planner_profile = {
                'firebaseUid': firebase_uid,
                'email': current_profile.get('email', request.user.email),
                'name': current_profile.get('name', request.user.name),
                'mobile': current_profile.get('mobile', request.user.mobile),
                'businessName': onboarding['businessName'],
                'location': onboarding['location'],
                'description': onboarding['description'],
                'role': 'EventPlanner',
                'profilepic': current_profile.get('profilepic', request.user.profilepic),
                'isVerified': True,
                'ownerName': current_profile.get('name', request.user.name),
                'createdAt': timezone.now().isoformat(),
                'updatedAt': timezone.now().isoformat(),
            }
            if existing_planner_profile.get('createdAt'):
                planner_profile['createdAt'] = existing_planner_profile['createdAt']
            upsert_planner_to_firestore(firebase_uid, planner_profile)
            
            logger.info(f'Created planner profile for user: {firebase_uid}')
            
            return Response({
                'success': True,
                'message': 'Planner profile saved successfully',
                'data': {
                    'businessName': planner_profile['businessName'],
                    'location': planner_profile['location'],
                    'description': planner_profile['description'],
                    'role': planner_profile['role'],
                    'createdAt': planner_profile['createdAt'],
                    'updatedAt': planner_profile['updatedAt'],
                },
            }, status=status.HTTP_201_CREATED)
        except Exception as exc:
            logger.error(f'Error creating planner profile: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to create planner profile',
                'error': str(exc),
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

    @action(detail=False, methods=['get'])
    def planner_packages(self, request):
        """Get all packages for the authenticated planner."""
        firebase_uid = request.user.firebase_uid
        packages = get_planner_packages_from_firestore(firebase_uid)
        if not packages:
            return Response({
                'success': False,
                'message': 'No packages found',
            }, status=status.HTTP_404_NOT_FOUND)

        packages.sort(key=lambda x: (x.get('createdAt') or ''), reverse=True)
        data = [normalize_planner_package_response(pkg) for pkg in packages]

        return Response({
            'success': True,
            'data': data,
        }, status=status.HTTP_200_OK)

    @action(detail=False, methods=['post'], serializer_class=PlannerPackageSerializer)
    def create_planner_package(self, request):
        """Create a new package for an existing planner."""
        serializer = self.get_serializer(data=request.data)
        if not serializer.is_valid():
            return Response({
                'success': False,
                'message': 'Invalid package data',
                'errors': serializer.errors,
            }, status=status.HTTP_400_BAD_REQUEST)

        firebase_uid = request.user.firebase_uid
        package_data = serializer.to_package_data()
        _, resolved_business_name, resolved_location, resolved_description = resolve_planner_base_fields(
            firebase_uid,
            request,
            package_data,
        )

        if not resolved_location:
            return Response({
                'success': False,
                'message': 'Planner location is missing. Complete planner profile first.',
            }, status=status.HTTP_400_BAD_REQUEST)

        package_data['business_name'] = resolved_business_name
        package_data['location'] = resolved_location
        package_data['description'] = resolved_description
        
        try:
            package_id = generate_package_id(firebase_uid)
            firestore_package_data = build_planner_package_firestore_payload(package_id, package_data)
            upsert_planner_package_to_firestore(firebase_uid, package_id, firestore_package_data)

            logger.info(f'Created package {package_id} for planner: {firebase_uid}')
            
            return Response({
                'success': True,
                'message': 'Package created successfully',
                'data': {
                    'package_id': package_id,
                    'package_name': firestore_package_data.get('packageName', ''),
                    'created_at': firestore_package_data.get('createdAt'),
                },
            }, status=status.HTTP_201_CREATED)
        except Exception as exc:
            logger.error(f'Error creating package: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to create package',
                'error': str(exc),
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class PlannerPackageViewSet(viewsets.GenericViewSet):
    """ViewSet for managing planner packages."""
    
    serializer_class = PlannerPackageSerializer
    permission_classes = [IsAuthenticated]
    http_method_names = ['get', 'post', 'patch', 'delete']
    
    def create(self, request, *args, **kwargs):
        """Create a new package for the planner."""
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        
        firebase_uid = request.user.firebase_uid
        package_data = serializer.to_package_data()
        _, resolved_business_name, resolved_location, resolved_description = resolve_planner_base_fields(
            firebase_uid,
            request,
            package_data,
        )

        if not resolved_location:
            return Response({
                'success': False,
                'message': 'Planner location is missing. Complete planner profile first.',
            }, status=status.HTTP_400_BAD_REQUEST)

        package_data['business_name'] = resolved_business_name
        package_data['location'] = resolved_location
        package_data['description'] = resolved_description
        
        try:
            package_id = generate_package_id(firebase_uid)
            firestore_package_data = build_planner_package_firestore_payload(package_id, package_data)
            upsert_planner_package_to_firestore(firebase_uid, package_id, firestore_package_data)
            
            return Response({
                'success': True,
                'message': 'Package created successfully',
                'data': {
                    'package_id': package_id,
                    'package_name': firestore_package_data.get('packageName', ''),
                    'created_at': firestore_package_data.get('createdAt'),
                },
            }, status=status.HTTP_201_CREATED)
        except Exception as exc:
            logger.error(f'Error creating package: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to create package',
                'error': str(exc),
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
    
    def retrieve(self, request, *args, **kwargs):
        """Get a specific package by ID."""
        try:
            package_id = kwargs.get('pk')
            package = get_planner_package_from_firestore(request.user.firebase_uid, package_id)
            if not package:
                return Response({
                    'success': False,
                    'message': 'Package not found',
                }, status=status.HTTP_404_NOT_FOUND)

            return Response({
                'success': True,
                'data': normalize_planner_package_response(package),
            }, status=status.HTTP_200_OK)
        except Exception as exc:
            logger.error(f'Error fetching package: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to fetch package',
                'error': str(exc),
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
    
    def list(self, request, *args, **kwargs):
        """Get all packages for the authenticated planner."""
        packages = get_planner_packages_from_firestore(request.user.firebase_uid)
        packages.sort(key=lambda x: (x.get('createdAt') or ''), reverse=True)
        data = [normalize_planner_package_response(pkg) for pkg in packages]
        
        return Response({
            'success': True,
            'data': data,
        }, status=status.HTTP_200_OK)
    
    def partial_update(self, request, *args, **kwargs):
        """Update a specific package (partial)."""
        try:
            serializer = self.get_serializer(data=request.data, partial=True)
            serializer.is_valid(raise_exception=True)

            package_id = kwargs.get('pk')
            existing = get_planner_package_from_firestore(request.user.firebase_uid, package_id)
            if not existing:
                return Response({
                    'success': False,
                    'message': 'Package not found',
                }, status=status.HTTP_404_NOT_FOUND)

            updates = serializer.to_package_data(include_defaults=False)
            firestore_updates = {}
            field_map = {
                'package_name': 'packageName',
                'service_details': 'serviceDetails',
                'services': 'services',
                'pricing': 'pricing',
                'images': 'images',
            }
            for field, firestore_key in field_map.items():
                if field in updates:
                    firestore_updates[firestore_key] = updates[field]

            firestore_updates['updatedAt'] = timezone.now().isoformat()
            upsert_planner_package_to_firestore(request.user.firebase_uid, package_id, firestore_updates)

            merged = {**existing, **firestore_updates}
            
            return Response({
                'success': True,
                'message': 'Package updated successfully',
                'data': normalize_planner_package_response(merged),
            }, status=status.HTTP_200_OK)
        except Exception as exc:
            logger.error(f'Error updating package: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to update package',
                'error': str(exc),
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
    
    def destroy(self, request, *args, **kwargs):
        """Delete a specific package."""
        try:
            package_id = kwargs.get('pk')
            existing = get_planner_package_from_firestore(request.user.firebase_uid, package_id)
            if not existing:
                return Response({
                    'success': False,
                    'message': 'Package not found',
                }, status=status.HTTP_404_NOT_FOUND)

            delete_planner_package_from_firestore(request.user.firebase_uid, package_id)
            return Response({
                'success': True,
                'message': 'Package deleted successfully',
                'data': {
                    'package_id': package_id,
                },
            }, status=status.HTTP_200_OK)
        except Exception as exc:
            logger.error(f'Error deleting package: {exc}')
            return Response({
                'success': False,
                'message': 'Failed to delete package',
                'error': str(exc),
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
