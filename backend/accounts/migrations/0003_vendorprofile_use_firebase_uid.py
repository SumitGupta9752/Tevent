from django.db import migrations


def normalize_vendor_profiles(apps, schema_editor):
    VendorProfile = apps.get_model('accounts', 'VendorProfile')

    for vendor in VendorProfile.objects.select_related('user').all():
        vendor.firestore_user_id = vendor.user.firebase_uid

        vendor_data = dict(vendor.vendor_data or {})
        vendor_data.pop('services', None)
        vendor.vendor_data = vendor_data

        vendor.save(update_fields=['firestore_user_id', 'vendor_data'])


def reverse_normalize_vendor_profiles(apps, schema_editor):
    VendorProfile = apps.get_model('accounts', 'VendorProfile')

    for vendor in VendorProfile.objects.select_related('user').all():
        vendor.firestore_user_id = vendor.user.user_id
        vendor.save(update_fields=['firestore_user_id'])


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0002_vendorprofile_vendor_data'),
    ]

    operations = [
        migrations.RunPython(normalize_vendor_profiles, reverse_normalize_vendor_profiles),
    ]
