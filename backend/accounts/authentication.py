"""
Firebase authentication for Django REST Framework.
"""
import os
import logging

import firebase_admin
import requests
from django.conf import settings
from firebase_admin import auth, credentials
from rest_framework import authentication, exceptions


logger = logging.getLogger('accounts')


class FirebaseUser:
    """Lightweight authenticated user backed by Firebase token claims."""

    def __init__(self, decoded_token, profile=None):
        profile = profile or {}
        self.decoded_token = decoded_token
        self.firebase_uid = decoded_token['uid']
        self.email = profile.get('email') or decoded_token.get('email', '')
        self.name = profile.get('name') or decoded_token.get('name', '')
        self.mobile = profile.get('mobile', '')
        self.role = profile.get('role', 'EventHoster')
        self.profilepic = profile.get('profilepic') or decoded_token.get('picture', '')
        self.is_verified = bool(profile.get('is_verified') or decoded_token.get('email_verified', False))
        self.is_staff = False
        self.is_superuser = False
        self.is_active = True

    @property
    def pk(self):
        """Return Firebase UID as the primary key for throttling and caching."""
        return self.firebase_uid

    @property
    def is_authenticated(self):
        return True


def initialize_firebase_admin():
    """
    Initialize the default Firebase Admin app once.
    """
    try:
        return firebase_admin.get_app()
    except ValueError:
        pass

    options = {}
    project_id = settings.FIREBASE_CONFIG.get('projectId')
    storage_bucket = settings.FIREBASE_CONFIG.get('storageBucket')
    if project_id:
        options['projectId'] = project_id
    if storage_bucket:
        options['storageBucket'] = storage_bucket

    credentials_path = (
        getattr(settings, 'FIREBASE_CREDENTIALS_PATH', '') or
        os.getenv('FIREBASE_CREDENTIALS_PATH') or
        os.getenv('GOOGLE_APPLICATION_CREDENTIALS')
    )
    if credentials_path and not os.path.isabs(credentials_path):
        credentials_path = os.path.join(settings.BASE_DIR, credentials_path)

    try:
        if credentials_path:
            cred = credentials.Certificate(credentials_path)
            return firebase_admin.initialize_app(cred, options=options or None)
        return firebase_admin.initialize_app(options=options or None)
    except Exception as exc:
        logger.error(f'Failed to initialize Firebase Admin SDK: {exc}')
        raise exceptions.AuthenticationFailed('Firebase Admin SDK is not configured correctly')


def firebase_email_password_login(email, password):
    """
    Sign in to Firebase using email/password and return the auth payload.
    """
    api_key = settings.FIREBASE_CONFIG.get('apiKey')
    if not api_key:
        raise exceptions.AuthenticationFailed('Firebase API key is not configured')

    endpoint = (
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword'
        f'?key={api_key}'
    )
    payload = {
        'email': email,
        'password': password,
        'returnSecureToken': True,
    }

    try:
        response = requests.post(endpoint, json=payload, timeout=15)
        data = response.json()
    except requests.RequestException as exc:
        logger.error(f'Firebase email/password login request failed: {exc}')
        raise exceptions.AuthenticationFailed('Unable to reach Firebase authentication service')
    except ValueError:
        logger.error('Firebase email/password login returned a non-JSON response')
        raise exceptions.AuthenticationFailed('Invalid response from Firebase authentication service')

    if response.status_code != 200:
        error_message = data.get('error', {}).get('message', 'Authentication failed')
        error_map = {
            'EMAIL_NOT_FOUND': 'Invalid email or password',
            'INVALID_PASSWORD': 'Invalid email or password',
            'INVALID_LOGIN_CREDENTIALS': 'Invalid email or password',
            'USER_DISABLED': 'This account has been disabled',
        }
        raise exceptions.AuthenticationFailed(error_map.get(error_message, 'Firebase login failed'))

    return data


def firebase_create_user(email, password, display_name=''):
    """
    Create a new Firebase user account using the Admin SDK.
    Returns the Firebase UID.
    """
    try:
        initialize_firebase_admin()
        user_record = auth.create_user(
            email=email,
            password=password,
            display_name=display_name,
            email_verified=False,
        )
        logger.info(f'Firebase user created: {user_record.uid}')
        return user_record.uid
    except auth.EmailAlreadyExistsError:
        raise exceptions.ValidationError('This email is already registered')
    except auth.InvalidPasswordError:
        raise exceptions.ValidationError('Password must be at least 6 characters')
    except Exception as exc:
        logger.error(f'Firebase user creation error: {exc}')
        raise exceptions.ValidationError(f'Failed to create user: {str(exc)}')


class FirebaseAuthentication(authentication.TokenAuthentication):
    """Custom authentication class using Firebase ID tokens."""

    keyword = 'Bearer'

    def __init__(self):
        super().__init__()
        initialize_firebase_admin()

    def authenticate(self, request):
        auth_header = authentication.get_authorization_header(request).split()

        if not auth_header:
            return None

        if len(auth_header) == 1:
            raise exceptions.AuthenticationFailed('Invalid token header. No credentials provided.')
        if len(auth_header) > 2:
            raise exceptions.AuthenticationFailed('Invalid token header. Token string should not contain spaces.')

        try:
            token = auth_header[1].decode('utf-8')
        except UnicodeDecodeError:
            raise exceptions.AuthenticationFailed(
                'Invalid token header. Token string should not contain invalid characters.'
            )

        return self.authenticate_credentials(token)

    def verify_token(self, id_token):
        try:
            initialize_firebase_admin()
            return auth.verify_id_token(id_token)
        except auth.ExpiredIdTokenError:
            raise exceptions.AuthenticationFailed('Expired token')
        except auth.InvalidIdTokenError:
            raise exceptions.AuthenticationFailed('Invalid token')
        except auth.RevokedIdTokenError:
            raise exceptions.AuthenticationFailed('Token revoked')
        except Exception as exc:
            logger.error(f'Firebase token verification error: {exc}')
            raise exceptions.AuthenticationFailed('Unable to verify token')

    def authenticate_credentials(self, id_token):
        try:
            decoded_token = self.verify_token(id_token)
            from .firestore_sync import get_user_from_firestore

            profile = get_user_from_firestore(decoded_token['uid'])
            user = FirebaseUser(decoded_token, profile=profile)
            return (user, id_token)
        except exceptions.AuthenticationFailed:
            raise
        except Exception as exc:
            logger.error(f'Firebase authentication error: {exc}')
            raise exceptions.AuthenticationFailed('Unable to authenticate')

    def authenticate_header(self, request):
        return self.keyword
