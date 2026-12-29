# Generated migration to update VendorProfile fields to match Firestore schema

from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0003_vendorprofile_use_firebase_uid'),
    ]

    operations = [
        migrations.AlterField(
            model_name='vendorprofile',
            name='pricing',
            field=models.CharField(max_length=255, blank=True, default='', help_text="Pricing as string (e.g., '12000')"),
        ),
        migrations.AlterField(
            model_name='vendorprofile',
            name='rating',
            field=models.IntegerField(default=0),
        ),
    ]
