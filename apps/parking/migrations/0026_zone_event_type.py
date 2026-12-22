from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('parking', '0025_rename_parking_pric_zone_id_8b8b8b_idx_parking_pri_zone_id_7d2889_idx_and_more'),
    ]

    operations = [
        migrations.AlterField(
            model_name='zone',
            name='zone_type',
            field=models.CharField(
                choices=[
                    ('company', 'Company'),
                    ('private', 'Private'),
                    ('event', 'Event / Special Occasion'),
                ],
                default='company',
                max_length=20,
            ),
        ),
    ]
