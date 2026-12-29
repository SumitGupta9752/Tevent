from django.db import migrations


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0005_customuser_has_profile'),
    ]

    operations = [
        migrations.RemoveField(
            model_name='customuser',
            name='has_profile',
        ),
    ]
