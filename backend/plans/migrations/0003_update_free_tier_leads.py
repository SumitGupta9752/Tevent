from django.db import migrations
from django.db.models import Q


def update_free_tier_leads(apps, schema_editor):
    Plan = apps.get_model('plans', 'Plan')

    # Update any obvious free-tier plans and any plan currently set to 1 lead.
    for plan in Plan.objects.filter(Q(name__icontains='free') | Q(leads=1)):
        plan.leads = 3
        features = list(plan.features or [])
        updated_features = []
        for feature in features:
            if isinstance(feature, str):
                updated_features.append(feature.replace('1 lead', '3 leads').replace('1 Lead', '3 Leads'))
            else:
                updated_features.append(feature)
        if updated_features:
            plan.features = updated_features
        plan.save(update_fields=['leads', 'features'])


def reverse_update_free_tier_leads(apps, schema_editor):
    Plan = apps.get_model('plans', 'Plan')
    for plan in Plan.objects.filter(name__icontains='free', leads=3):
        plan.leads = 1
        features = list(plan.features or [])
        updated_features = []
        for feature in features:
            if isinstance(feature, str):
                updated_features.append(feature.replace('3 leads', '1 lead').replace('3 Leads', '1 Lead'))
            else:
                updated_features.append(feature)
        if updated_features:
            plan.features = updated_features
        plan.save(update_fields=['leads', 'features'])


class Migration(migrations.Migration):

    dependencies = [
        ('plans', '0002_seed_fallback_plans'),
    ]

    operations = [
        migrations.RunPython(update_free_tier_leads, reverse_update_free_tier_leads),
    ]
