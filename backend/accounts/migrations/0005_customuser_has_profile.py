# Generated migration to add has_profile field to CustomUser

from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0004_update_vendor_fields'),
    ]

    operations = [
        migrations.AddField(
            model_name='customuser',
            name='has_profile',
            field=models.BooleanField(default=False),
        ),
    ]
