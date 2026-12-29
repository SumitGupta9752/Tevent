from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import FirebaseAuthView, EmailPasswordLoginView, UserRegistrationView, UserViewSet, PlannerPackageViewSet

router = DefaultRouter()
router.register(r'users', UserViewSet, basename='user')
router.register(r'planner-packages', PlannerPackageViewSet, basename='planner-package')

urlpatterns = [
    path('', include(router.urls)),
    path('login/', EmailPasswordLoginView.as_view(), name='login'),
    path('firebase-auth/', FirebaseAuthView.as_view(), name='firebase-auth'),
    path('register/', UserRegistrationView.as_view(), name='register'),
]
