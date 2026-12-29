from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import PlanViewSet, CouponViewSet

router = DefaultRouter()
router.register(r'', PlanViewSet, basename='plan')
router.register(r'coupons', CouponViewSet, basename='coupon')

urlpatterns = [
    path('', include(router.urls)),
]
