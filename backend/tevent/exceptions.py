"""
Custom exception handlers for Django REST Framework.
"""
import logging
from rest_framework.views import exception_handler
from rest_framework.response import Response
from rest_framework import status

logger = logging.getLogger(__name__)


def custom_exception_handler(exc, context):
    """
    Custom exception handler that returns consistent error responses.
    """
    # Call REST framework's default exception handler first
    response = exception_handler(exc, context)

    # If response was built by DRF, use it as-is but ensure consistent format
    if response is not None:
        # Add error code and ensure detail is string
        if 'detail' in response.data:
            response.data = {
                'success': False,
                'error': str(response.data['detail']),
                'status_code': response.status_code,
            }
        return response

    # Handle exceptions not caught by DRF
    logger.error(f'Unhandled exception: {exc}', exc_info=True)

    return Response(
        {
            'success': False,
            'error': 'An unexpected error occurred. Please try again later.',
            'status_code': status.HTTP_500_INTERNAL_SERVER_ERROR,
        },
        status=status.HTTP_500_INTERNAL_SERVER_ERROR,
    )
