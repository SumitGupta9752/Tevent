from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import (
    SubscriptionViewSet, OrderCreateView, PaymentVerifyView,
    PaymentHistoryView, PaymentHealthView
)

router = DefaultRouter()
router.register(r'', SubscriptionViewSet, basename='subscription')

urlpatterns = [
    path('payment-health/', PaymentHealthView.as_view(), name='payment-health'),
    path('create-order/', OrderCreateView.as_view(), name='create-order'),
    path('verify-payment/', PaymentVerifyView.as_view(), name='verify-payment'),
    path('history/', PaymentHistoryView.as_view(), name='payment-history'),
    path('', include(router.urls)),
]
