from django.db import migrations, models


def backfill_vendor_data(apps, schema_editor):
    VendorProfile = apps.get_model('accounts', 'VendorProfile')

    for vendor in VendorProfile.objects.all():
        vendor.vendor_data = {
            'business_name': vendor.business_name,
            'category': vendor.category,
            'location': vendor.location,
            'description': vendor.description,
            'services': vendor.services or [],
            'service_details': vendor.service_details,
            'pricing': vendor.pricing,
            'images': vendor.images or [],
            'rating': vendor.rating,
            'is_active': vendor.is_active,
            'created_at': vendor.created_at.isoformat() if vendor.created_at else None,
        }
        vendor.save(update_fields=['vendor_data'])


def clear_vendor_data(apps, schema_editor):
    VendorProfile = apps.get_model('accounts', 'VendorProfile')
    VendorProfile.objects.update(vendor_data={})


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0001_initial'),
    ]

    operations = [
        migrations.AddField(
            model_name='vendorprofile',
            name='vendor_data',
            field=models.JSONField(blank=True, default=dict, help_text='Raw vendor document keyed by user_id'),
        ),
        migrations.RunPython(backfill_vendor_data, clear_vendor_data),
    ]
