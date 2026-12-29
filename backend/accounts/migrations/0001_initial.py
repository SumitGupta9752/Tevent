import django.db.models.deletion
from django.conf import settings
from django.db import migrations, models


class Migration(migrations.Migration):

    initial = True

    dependencies = [
        ('auth', '0012_alter_user_first_name_max_length'),
    ]

    operations = [
        migrations.CreateModel(
            name='CustomUser',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('password', models.CharField(max_length=128, verbose_name='password')),
                ('is_superuser', models.BooleanField(default=False, help_text='Designates that this user has all permissions without explicitly assigning them.', verbose_name='superuser status')),
                ('firebase_uid', models.CharField(db_index=True, max_length=255, unique=True)),
                ('user_id', models.CharField(db_index=True, max_length=255, unique=True)),
                ('email', models.EmailField(db_index=True, max_length=254, unique=True)),
                ('name', models.CharField(default='', max_length=255)),
                ('mobile', models.CharField(blank=True, max_length=20)),
                ('role', models.CharField(choices=[('EventHoster', 'Event Hoster'), ('Vendor', 'Vendor'), ('EventPlanner', 'Event Planner')], max_length=50)),
                ('profilepic', models.URLField(blank=True, null=True)),
                ('is_active', models.BooleanField(default=True)),
                ('is_staff', models.BooleanField(default=False)),
                ('is_verified', models.BooleanField(default=False)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('updated_at', models.DateTimeField(auto_now=True)),
                ('last_login', models.DateTimeField(blank=True, null=True)),
                ('groups', models.ManyToManyField(blank=True, help_text='The groups this user belongs to. A user will get all permissions granted to each of their groups.', related_name='user_set', related_query_name='user', to='auth.group', verbose_name='groups')),
                ('user_permissions', models.ManyToManyField(blank=True, help_text='Specific permissions for this user.', related_name='user_set', related_query_name='user', to='auth.permission', verbose_name='user permissions')),
            ],
            options={
                'ordering': ['-created_at'],
                'verbose_name': 'User',
                'verbose_name_plural': 'Users',
                'swappable': 'AUTH_USER_MODEL',
            },
        ),
        migrations.CreateModel(
            name='PlannerPackage',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('firestore_user_id', models.CharField(db_index=True, max_length=255)),
                ('package_id', models.CharField(db_index=True, max_length=255, unique=True)),
                ('package_name', models.CharField(max_length=255)),
                ('business_name', models.CharField(max_length=255)),
                ('location', models.CharField(max_length=255)),
                ('description', models.TextField(blank=True)),
                ('service_details', models.TextField(blank=True)),
                ('services', models.JSONField(blank=True, default=list, help_text='Array of services')),
                ('pricing', models.JSONField(blank=True, help_text='Pricing structure', null=True)),
                ('images', models.JSONField(blank=True, default=list, help_text='Array of image URLs')),
                ('is_active', models.BooleanField(default=True)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('updated_at', models.DateTimeField(auto_now=True)),
                ('user', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='planner_packages', to=settings.AUTH_USER_MODEL)),
            ],
            options={
                'ordering': ['-created_at'],
                'verbose_name': 'Planner Package',
                'verbose_name_plural': 'Planner Packages',
            },
        ),
        migrations.CreateModel(
            name='VendorProfile',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('firestore_user_id', models.CharField(db_index=True, max_length=255, unique=True)),
                ('business_name', models.CharField(max_length=255)),
                ('category', models.CharField(choices=[('photographer', 'Photographer'), ('videographer', 'Videographer'), ('dj', 'DJ/Music'), ('catering', 'Catering'), ('decorator', 'Decorator'), ('florist', 'Florist'), ('makeup', 'Makeup Artist'), ('invitation', 'Invitation Designer'), ('transportation', 'Transportation'), ('venue', 'Venue'), ('other', 'Other')], max_length=100)),
                ('location', models.CharField(max_length=255)),
                ('description', models.TextField(blank=True)),
                ('services', models.JSONField(blank=True, default=list, help_text='Array of services offered')),
                ('service_details', models.TextField(blank=True, help_text='Detailed service description')),
                ('pricing', models.JSONField(blank=True, help_text='Pricing structure (flexible format)', null=True)),
                ('rating', models.FloatField(default=0.0)),
                ('rating_count', models.IntegerField(default=0)),
                ('rating_total', models.FloatField(blank=True, default=0.0, null=True)),
                ('images', models.JSONField(blank=True, default=list, help_text='Array of image URLs')),
                ('image', models.URLField(blank=True, help_text='Legacy single image URL', null=True)),
                ('is_active', models.BooleanField(default=True)),
                ('name', models.CharField(blank=True, max_length=255)),
                ('service_type', models.CharField(blank=True, max_length=100)),
                ('price_range', models.CharField(blank=True, max_length=50)),
                ('experience', models.IntegerField(blank=True, default=0)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('updated_at', models.DateTimeField(auto_now=True)),
                ('user', models.OneToOneField(on_delete=django.db.models.deletion.CASCADE, related_name='vendor_profile', to=settings.AUTH_USER_MODEL)),
            ],
            options={
                'ordering': ['-created_at'],
                'verbose_name': 'Vendor Profile',
                'verbose_name_plural': 'Vendor Profiles',
            },
        ),
        migrations.CreateModel(
            name='VerificationToken',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('token', models.CharField(max_length=255, unique=True)),
                ('token_type', models.CharField(choices=[('email_verification', 'Email Verification'), ('password_reset', 'Password Reset')], max_length=20)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('expires_at', models.DateTimeField()),
                ('is_used', models.BooleanField(default=False)),
                ('user', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='verification_tokens', to=settings.AUTH_USER_MODEL)),
            ],
            options={
                'ordering': ['-created_at'],
            },
        ),
        migrations.AddIndex(
            model_name='customuser',
            index=models.Index(fields=['email'], name='accounts_cu_email_5ce40b_idx'),
        ),
        migrations.AddIndex(
            model_name='customuser',
            index=models.Index(fields=['firebase_uid'], name='accounts_cu_firebas_73d54b_idx'),
        ),
        migrations.AddIndex(
            model_name='customuser',
            index=models.Index(fields=['user_id'], name='accounts_cu_user_id_c51731_idx'),
        ),
    ]
