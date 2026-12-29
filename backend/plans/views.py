import logging

from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from subscriptions.firestore_sync import apply_coupon_discount, coupon_is_valid, get_coupon_by_code, get_plan_by_id
from .firestore_sync import get_plans_from_firestore
from .serializers import ApplyCouponSerializer, CouponSerializer, PlanSerializer


logger = logging.getLogger('plans')


class PlanViewSet(viewsets.ViewSet):
    """Firestore-backed plan listing viewset."""

    permission_classes = [AllowAny]

    @action(detail=False, methods=['get'])
    def all_plans(self, request):
        data = get_plans_from_firestore()
        return Response({
            'vendors': data.get('vendors', []),
            'planners': data.get('planners', []),
        })

    @action(detail=False, methods=['get'])
    def firestore_plans(self, request):
        data = get_plans_from_firestore()
        return Response({
            'source': 'firestore',
            'vendors': data.get('vendors', []),
            'planners': data.get('planners', []),
        }, status=status.HTTP_200_OK)

    @action(detail=True, methods=['get'])
    def details(self, request, pk=None):
        plan = get_plan_by_id(pk)
        if not plan:
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        return Response(PlanSerializer(plan).data)

    def list(self, request):
        plan_type = request.query_params.get('user_type')
        data = get_plans_from_firestore()
        if plan_type == 'vendor':
            return Response(data.get('vendors', []))
        if plan_type == 'planner':
            return Response(data.get('planners', []))
        return Response(data.get('vendors', []) + data.get('planners', []))

    def retrieve(self, request, pk=None):
        plan = get_plan_by_id(pk)
        if not plan:
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        return Response(PlanSerializer(plan).data)


class CouponViewSet(viewsets.ViewSet):
    """Firestore-backed coupon operations."""

    permission_classes = [AllowAny]

    def get_serializer_class(self):
        if self.action == 'apply':
            return ApplyCouponSerializer
        return CouponSerializer

    @action(detail=False, methods=['post'])
    def apply(self, request):
        serializer = ApplyCouponSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        coupon_code = serializer.validated_data['coupon_code']
        plan_id = serializer.validated_data['plan_id']

        coupon = get_coupon_by_code(coupon_code)
        plan = get_plan_by_id(plan_id)

        if not coupon or not plan:
            return Response({
                'success': False,
                'message': 'Invalid coupon or plan',
            }, status=status.HTTP_400_BAD_REQUEST)

        applicable_plans = coupon.get('applicable_plans', [])
        if applicable_plans and plan_id not in applicable_plans:
            return Response({
                'success': False,
                'message': 'Coupon is not applicable to this plan',
            }, status=status.HTTP_400_BAD_REQUEST)

        discount_amount = apply_coupon_discount(coupon, float(plan.get('price', 0)))
        final_price = float(plan.get('price', 0)) - discount_amount

        coupon_payload = {
            **coupon,
            'is_valid': coupon_is_valid(coupon),
        }

        return Response({
            'success': True,
            'coupon': CouponSerializer(coupon_payload).data,
            'original_price': float(plan.get('price', 0)),
            'discount_amount': round(discount_amount, 2),
            'final_price': round(final_price, 2),
            'message': 'Coupon applied successfully',
        }, status=status.HTTP_200_OK)

    @action(detail=False, methods=['get'])
    def validate(self, request):
        code = request.query_params.get('code')
        if not code:
            return Response({
                'valid': False,
                'message': 'Coupon code is required',
            }, status=status.HTTP_400_BAD_REQUEST)

        coupon = get_coupon_by_code(code.upper())
        if coupon and coupon_is_valid(coupon):
            return Response({
                'valid': True,
                'coupon': CouponSerializer({**coupon, 'is_valid': True}).data,
            })

        return Response({
            'valid': False,
            'message': 'Invalid coupon code',
        })
