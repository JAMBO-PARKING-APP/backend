from django import forms
from django.contrib.auth.forms import UserCreationForm
from django.utils.translation import gettext_lazy as _

from apps.accounts.models import User
from apps.common.models import Country
from apps.parking.models import Zone


class UserAdminChangeForm(forms.ModelForm):
    class Meta:
        model = User
        fields = (
            'phone',
            'country',
            'email',
            'first_name',
            'last_name',
            'address',
            'parking_profile',
            'parking_payment_method',
            'role',
            'profile_photo',
            'is_active',
            'is_verified',
            'can_receive_chats',
            'assigned_zones',
            'app_version',
            'device_model',
            'device_os',
            'last_login_device',
            'deletion_requested_at',
            'deletion_planned_at',
            'is_staff',
            'is_superuser',
        )
        widgets = {
            'address': forms.Textarea(attrs={'rows': 3}),
            'assigned_zones': forms.SelectMultiple(attrs={'size': 6}),
            'deletion_requested_at': forms.DateTimeInput(
                format='%Y-%m-%dT%H:%M',
                attrs={'type': 'datetime-local'},
            ),
            'deletion_planned_at': forms.DateTimeInput(
                format='%Y-%m-%dT%H:%M',
                attrs={'type': 'datetime-local'},
            ),
        }

    def __init__(self, *args, requester=None, country_id=None, **kwargs):
        super().__init__(*args, **kwargs)
        self.requester = requester
        self.country_id = country_id
        for field in self.fields.values():
            if isinstance(field.widget, forms.CheckboxInput):
                field.widget.attrs['class'] = 'form-check-input'
            elif isinstance(field.widget, forms.SelectMultiple):
                field.widget.attrs['class'] = 'form-select'
            elif isinstance(field.widget, forms.Select):
                field.widget.attrs['class'] = 'form-select'
            else:
                field.widget.attrs['class'] = 'form-control'

        if requester and not requester.is_superuser:
            self.fields.pop('is_staff')
            self.fields.pop('is_superuser')
            self.fields['role'].choices = [
                choice for choice in self.fields['role'].choices
                if choice[0] != 'admin'
            ]
            self.fields['country'].disabled = True
        else:
            self.fields['is_staff'].help_text = _(
                'Allows this account to access Django admin.'
            )
            self.fields['is_superuser'].help_text = _(
                'Grants every Django permission. Assign only when required.'
            )

        if country_id:
            self.fields['assigned_zones'].queryset = Zone.objects.filter(
                country_id=country_id
            ).order_by('name')
            if 'country' in self.fields:
                self.fields['country'].queryset = Country.objects.filter(
                    pk=country_id
                )
        elif requester and requester.country_id:
            self.fields['assigned_zones'].queryset = Zone.objects.filter(
                country_id=requester.country_id
            ).order_by('name')

    def clean_is_active(self):
        is_active = self.cleaned_data['is_active']
        if (
            self.requester and self.instance.pk == self.requester.pk and
            self.instance.is_active and not is_active
        ):
            raise forms.ValidationError(_('You cannot deactivate your own account.'))
        return is_active


class UserAdminCreateForm(UserCreationForm):
    class Meta:
        model = User
        fields = (
            'phone',
            'country',
            'first_name',
            'last_name',
            'email',
            'role',
            'is_active',
        )

    def __init__(self, *args, requester=None, country_id=None, **kwargs):
        super().__init__(*args, **kwargs)
        for field in self.fields.values():
            if isinstance(field.widget, forms.CheckboxInput):
                field.widget.attrs['class'] = 'form-check-input'
            elif isinstance(field.widget, forms.Select):
                field.widget.attrs['class'] = 'form-select'
            else:
                field.widget.attrs['class'] = 'form-control'
        if requester and not requester.is_superuser:
            self.fields['role'].choices = [
                choice for choice in self.fields['role'].choices
                if choice[0] != 'admin'
            ]
            self.fields['country'].disabled = True
        if country_id:
            self.fields['country'].queryset = Country.objects.filter(pk=country_id)
