from django.urls import path
from rest_framework import generics
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from .serializers import PaymentSerializer
from subscriptions.firestore_sync import get_payment_by_order


class PaymentDetailView(generics.GenericAPIView):
    """Get Firestore-backed payment details."""

    permission_classes = [IsAuthenticated]
    serializer_class = PaymentSerializer
    lookup_url_kwarg = 'payment_id'

    def get(self, request, *args, **kwargs):
        payment_id = kwargs.get(self.lookup_url_kwarg)
        payment = get_payment_by_order(request.user.firebase_uid, payment_id)
        if not payment:
            return Response({'detail': 'Not found.'}, status=404)
        return Response(self.get_serializer(payment).data)


urlpatterns = [
    path('<str:payment_id>/', PaymentDetailView.as_view(), name='payment-detail'),
]
