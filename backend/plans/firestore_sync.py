from firebase_admin import firestore

from accounts.authentication import initialize_firebase_admin
from .models import Plan


def sync_plans_to_firestore():
    """
    Sync active Django plans into the root Firestore `plans` collection.

    Collection layout:
    - plans/vendors
    - plans/planners
    """
    initialize_firebase_admin()
    db = firestore.client()
    plans_collection = db.collection('plans')

    grouped = {
        'vendors': [],
        'planners': [],
    }

    for plan in Plan.objects.filter(is_active=True).order_by('user_type', 'price'):
        item = {
            'id': plan.id,
            'name': plan.name,
            'price': float(plan.price),
            'leads': plan.leads,
            'description': plan.description,
            'features': plan.features,
            'is_recommended': plan.is_recommended,
            'user_type': plan.user_type,
            'currency': plan.currency,
            'validity_days': plan.validity_days,
        }

        if plan.user_type == 'vendor':
            grouped['vendors'].append(item)
        elif plan.user_type == 'planner':
            grouped['planners'].append(item)

    plans_collection.document('vendors').set({
        'items': grouped['vendors'],
        'count': len(grouped['vendors']),
    })
    plans_collection.document('planners').set({
        'items': grouped['planners'],
        'count': len(grouped['planners']),
    })

    return grouped


def get_plans_from_db():
    """Return active plans grouped by user type from Django DB."""
    grouped = {
        'vendors': [],
        'planners': [],
    }

    for plan in Plan.objects.filter(is_active=True).order_by('user_type', 'price'):
        item = {
            'id': plan.id,
            'name': plan.name,
            'price': float(plan.price),
            'leads': plan.leads,
            'description': plan.description,
            'features': plan.features,
            'is_recommended': plan.is_recommended,
            'user_type': plan.user_type,
            'currency': plan.currency,
            'validity_days': plan.validity_days,
        }

        if plan.user_type == 'vendor':
            grouped['vendors'].append(item)
        elif plan.user_type == 'planner':
            grouped['planners'].append(item)

    return grouped


def get_plans_from_firestore():
    """
    Return grouped plans from Firestore root collection `plans`.
    Expected documents:
    - plans/vendors { items: [...] }
    - plans/planners { items: [...] }
    """
    initialize_firebase_admin()
    db = firestore.client()
    plans_collection = db.collection('plans')

    vendors_doc = plans_collection.document('vendors').get()
    planners_doc = plans_collection.document('planners').get()

    vendors_data = vendors_doc.to_dict() if vendors_doc.exists else {}
    planners_data = planners_doc.to_dict() if planners_doc.exists else {}

    return {
        'vendors': vendors_data.get('items', []),
        'planners': planners_data.get('items', []),
    }
