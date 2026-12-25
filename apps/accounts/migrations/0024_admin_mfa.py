from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('accounts', '0022_user_address_user_parking_payment_method_and_more'),
        ('accounts', '0023_alter_vehicle_color_alter_vehicle_make_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='user',
            name='admin_email_otp_enabled',
            field=models.BooleanField(default=False, verbose_name='Admin email OTP enabled'),
        ),
        migrations.AddField(
            model_name='user',
            name='admin_totp_secret',
            field=models.CharField(blank=True, max_length=255, verbose_name='Admin authenticator secret'),
        ),
        migrations.AddField(
            model_name='user',
            name='admin_totp_last_counter',
            field=models.BigIntegerField(blank=True, null=True, verbose_name='Last accepted authenticator counter'),
        ),
    ]
