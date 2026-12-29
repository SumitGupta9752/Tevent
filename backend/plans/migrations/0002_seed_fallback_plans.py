from django.db import migrations


FALLBACK_PLANS = [
    {
        'id': 'vendor-5',
        'name': 'Starter',
        'price': '49.00',
        'leads': 5,
        'description': 'Perfect for getting started',
        'features': [
            '5 High-quality leads',
            'Direct chat with customers',
            '7-day lead validity',
            'Basic analytics',
            'Email support',
        ],
        'is_recommended': False,
        'user_type': 'vendor',
        'validity_days': 7,
    },
    {
        'id': 'vendor-12',
        'name': 'Professional',
        'price': '99.00',
        'leads': 12,
        'description': 'Most popular choice',
        'features': [
            '12 High-quality leads',
            'Direct chat with customers',
            '14-day lead validity',
            'Advanced analytics',
            'Priority chat support',
            'Lead insights',
        ],
        'is_recommended': True,
        'user_type': 'vendor',
        'validity_days': 14,
    },
    {
        'id': 'vendor-20',
        'name': 'Enterprise',
        'price': '149.00',
        'leads': 20,
        'description': 'For serious vendors',
        'features': [
            '20 High-quality leads',
            'Direct chat with customers',
            '30-day lead validity',
            'Advanced analytics',
            'Dedicated account manager',
            'Lead insights',
            'Custom filters',
        ],
        'is_recommended': False,
        'user_type': 'vendor',
        'validity_days': 30,
    },
    {
        'id': 'planner-5',
        'name': 'Starter',
        'price': '99.00',
        'leads': 5,
        'description': 'For small events',
        'features': [
            '5 Vendor responses',
            'Compare vendors',
            '7-day response window',
            'Basic support',
            'Event timeline template',
        ],
        'is_recommended': False,
        'user_type': 'planner',
        'validity_days': 7,
    },
    {
        'id': 'planner-12',
        'name': 'Professional',
        'price': '199.00',
        'leads': 12,
        'description': 'Popular for weddings',
        'features': [
            '12 Vendor responses',
            'Compare vendors',
            '14-day response window',
            'Priority support',
            'Event timeline template',
            'Guest list management',
        ],
        'is_recommended': True,
        'user_type': 'planner',
        'validity_days': 14,
    },
    {
        'id': 'planner-25',
        'name': 'Premium',
        'price': '299.00',
        'leads': 25,
        'description': 'For grand events',
        'features': [
            '25 Vendor responses',
            'Compare vendors',
            '30-day response window',
            'Dedicated support',
            'Full event management tools',
            'Guest list management',
            'Budget tracking',
        ],
        'is_recommended': False,
        'user_type': 'planner',
        'validity_days': 30,
    },
]


def seed_fallback_plans(apps, schema_editor):
    Plan = apps.get_model('plans', 'Plan')

    for plan_data in FALLBACK_PLANS:
        Plan.objects.update_or_create(
            id=plan_data['id'],
            defaults={
                'name': plan_data['name'],
                'description': plan_data['description'],
                'price': plan_data['price'],
                'currency': 'INR',
                'leads': plan_data['leads'],
                'validity_days': plan_data['validity_days'],
                'discount_percentage': 0,
                'is_recommended': plan_data['is_recommended'],
                'user_type': plan_data['user_type'],
                'features': plan_data['features'],
                'is_active': True,
            },
        )


def remove_fallback_plans(apps, schema_editor):
    Plan = apps.get_model('plans', 'Plan')
    plan_ids = [plan['id'] for plan in FALLBACK_PLANS]
    Plan.objects.filter(id__in=plan_ids).delete()


class Migration(migrations.Migration):

    dependencies = [
        ('plans', '0001_initial'),
    ]

    operations = [
        migrations.RunPython(seed_fallback_plans, remove_fallback_plans),
    ]
