import hashlib
import hmac
import logging
import uuid

import razorpay
from django.conf import settings
from django.utils import timezone
from rest_framework import generics, status, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

from payments.serializers import PaymentSerializer
from plans.firestore_sync import get_plans_from_firestore
from .firestore_sync import (
    apply_coupon_discount,
    build_subscription_data,
    coupon_is_valid,
    get_active_subscription,
    get_coupon_by_code,
    get_payment_by_order,
    get_plan_by_id,
    list_payments,
    list_subscriptions,
    upsert_payment,
    upsert_subscription,
)
from .serializers import (
    CreateOrderSerializer,
    PaymentHealthSerializer,
    SubscriptionSerializer,
    VerifyPaymentSerializer,
)


logger = logging.getLogger('payments')

razorpay_client = razorpay.Client(
    auth=(settings.RAZORPAY_KEY_ID, settings.RAZORPAY_KEY_SECRET)
)
razorpay_client.session.trust_env = False


class SubscriptionViewSet(viewsets.GenericViewSet):
    """Firestore-backed user subscriptions."""

    serializer_class = SubscriptionSerializer
    permission_classes = [IsAuthenticated]

    def list(self, request, *args, **kwargs):
        subscriptions = list_subscriptions(request.user.firebase_uid)
        return Response(self.get_serializer(subscriptions, many=True).data)

    @action(detail=False, methods=['get'])
    def active(self, request):
        subscription = get_active_subscription(request.user.firebase_uid)
        if subscription:
            return Response(self.get_serializer(subscription).data)
        return Response({
            'message': 'No active subscription',
        }, status=status.HTTP_404_NOT_FOUND)


class OrderCreateView(generics.CreateAPIView):
    """Create Razorpay order for subscription payment using Firestore plan data."""

    permission_classes = [IsAuthenticated]
    serializer_class = CreateOrderSerializer

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        plan_id = serializer.validated_data['plan_id']
        coupon_code = serializer.validated_data.get('coupon_code', '')

        try:
            plan = get_plan_by_id(plan_id)
            if not plan:
                return Response({
                    'success': False,
                    'message': 'Plan not found',
                }, status=status.HTTP_404_NOT_FOUND)

            base_price = float(plan.get('price', 0))
            amount = base_price * 100
            discount_amount = 0

            if coupon_code:
                coupon = get_coupon_by_code(coupon_code)
                if not coupon:
                    return Response({
                        'success': False,
                        'message': 'Coupon not found',
                    }, status=status.HTTP_400_BAD_REQUEST)
                if not coupon_is_valid(coupon):
                    return Response({
                        'success': False,
                        'message': 'Coupon is invalid or expired',
                    }, status=status.HTTP_400_BAD_REQUEST)
                discount_amount = apply_coupon_discount(coupon, base_price)
                amount = (base_price - discount_amount) * 100

            order_data = {
                'amount': int(amount),
                'currency': plan.get('currency', 'INR'),
                'receipt': str(uuid.uuid4()),
                'payment_capture': 1,
                'notes': {
                    'plan_id': plan_id,
                    'firebase_uid': request.user.firebase_uid,
                    'user_email': request.user.email,
                },
            }

            razorpay_order = razorpay_client.order.create(data=order_data)

            payment_data = {
                'razorpay_order_id': razorpay_order['id'],
                'razorpay_payment_id': '',
                'razorpay_signature': '',
                'firebase_uid': request.user.firebase_uid,
                'user_email': request.user.email,
                'plan': plan,
                'amount': base_price,
                'currency': plan.get('currency', 'INR'),
                'discount_amount': float(discount_amount),
                'final_amount': float(base_price - discount_amount),
                'coupon_code': coupon_code,
                'status': 'pending',
                'ip_address': self.get_client_ip(),
                'user_agent': request.META.get('HTTP_USER_AGENT', ''),
                'created_at': timezone.now().isoformat(),
                'completed_at': '',
            }
            upsert_payment(payment_data)

            logger.info(f'Order created: {razorpay_order["id"]} for user {request.user.email}')

            return Response({
                'success': True,
                'order': {
                    'razorpay_order_id': razorpay_order['id'],
                    'amount': razorpay_order['amount'],
                    'currency': razorpay_order['currency'],
                },
                'payment_gateway_key': settings.RAZORPAY_KEY_ID,
                'message': 'Order created successfully',
            }, status=status.HTTP_201_CREATED)
        except Exception as exc:
            logger.error(f'Error creating order: {exc}')
            return Response({
                'success': False,
                'message': 'Unable to create Razorpay order. Please check network/connectivity and keys.',
            }, status=status.HTTP_400_BAD_REQUEST)

    def get_client_ip(self):
        x_forwarded_for = self.request.META.get('HTTP_X_FORWARDED_FOR')
        if x_forwarded_for:
            return x_forwarded_for.split(',')[0]
        return self.request.META.get('REMOTE_ADDR')


class PaymentVerifyView(generics.CreateAPIView):
    """Verify Razorpay payment signature and persist payment/subscription in Firestore."""

    permission_classes = [IsAuthenticated]
    serializer_class = VerifyPaymentSerializer

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        payment_id = serializer.validated_data['razorpay_payment_id']
        order_id = serializer.validated_data['razorpay_order_id']
        signature = serializer.validated_data['razorpay_signature']

        try:
            message = f'{order_id}|{payment_id}'
            generated_signature = hmac.new(
                settings.RAZORPAY_KEY_SECRET.encode(),
                message.encode(),
                hashlib.sha256,
            ).hexdigest()

            if generated_signature != signature:
                logger.warning(f'Invalid signature for order {order_id}')
                return Response({
                    'success': False,
                    'message': 'Invalid payment signature',
                }, status=status.HTTP_400_BAD_REQUEST)

            payment = get_payment_by_order(request.user.firebase_uid, order_id)
            if not payment:
                logger.error(f'Payment record not found for order {order_id}')
                return Response({
                    'success': False,
                    'message': 'Payment record not found',
                }, status=status.HTTP_404_NOT_FOUND)

            payment['razorpay_payment_id'] = payment_id
            payment['razorpay_signature'] = signature
            payment['status'] = 'completed'
            payment['completed_at'] = timezone.now().isoformat()
            upsert_payment(payment)

            subscription = build_subscription_data(
                request.user.firebase_uid,
                payment,
                payment_id,
            )
            upsert_subscription(order_id, subscription)

            logger.info(f'Payment verified and subscription created for user {request.user.email}')

            return Response({
                'success': True,
                'subscription': SubscriptionSerializer(subscription).data,
                'message': 'Payment verified successfully',
                'data': {
                    'subscription_id': subscription['id'],
                    'firebase_uid': request.user.firebase_uid,
                    'plan_id': payment['plan'].get('id'),
                    'amount': float(payment['final_amount']),
                    'leads': subscription['leads_remaining'],
                    'payment_id': payment_id,
                },
            }, status=status.HTTP_200_OK)
        except Exception as exc:
            logger.error(f'Error verifying payment: {exc}')
            return Response({
                'success': False,
                'message': 'Error verifying payment',
            }, status=status.HTTP_400_BAD_REQUEST)


class PaymentHistoryView(generics.GenericAPIView):
    """Get Firestore-backed payment history."""

    serializer_class = PaymentSerializer
    permission_classes = [IsAuthenticated]

    def get(self, request, *args, **kwargs):
        payments = list_payments(request.user.firebase_uid)
        return Response(self.get_serializer(payments, many=True).data)


class PaymentHealthView(generics.GenericAPIView):
    """Quick backend readiness check for Firestore-backed payment flow."""

    permission_classes = [AllowAny]
    serializer_class = PaymentHealthSerializer

    def get(self, request, *args, **kwargs):
        razorpay_configured = bool(settings.RAZORPAY_KEY_ID and settings.RAZORPAY_KEY_SECRET)
        plans = get_plans_from_firestore()
        active_plans_available = bool(plans.get('vendors') or plans.get('planners'))

        return Response({
            'success': True,
            'payment_backend_ready': razorpay_configured and active_plans_available,
            'razorpay_key': settings.RAZORPAY_KEY_ID,
            'key': settings.RAZORPAY_KEY_ID,
            'checks': {
                'razorpay_configured': razorpay_configured,
                'active_plans_available': active_plans_available,
            },
            'endpoints': {
                'create_order': '/api/subscriptions/create-order/',
                'verify_payment': '/api/subscriptions/verify-payment/',
                'payment_history': '/api/subscriptions/history/',
                'payment_detail': '/api/payments/<payment_id>/',
            },
        }, status=status.HTTP_200_OK)
