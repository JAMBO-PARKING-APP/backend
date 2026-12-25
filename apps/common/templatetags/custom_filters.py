from django import template

register = template.Library()


@register.filter
def replace(value, arg):
    """
    Replace all instances of arg with an empty string in value.
    Usage: {{ value|replace:"substring" }}
    Or replace one character with another: {{ value|replace:"old, new" }}
    """
    if ',' in str(arg):
        old, new = arg.split(',', 1)
        return str(value).replace(old.strip(), new.strip())
    else:
        return str(value).replace(str(arg), '')


@register.filter
def underscore_to_space(value):
    """
    Replace underscores with spaces and apply title case.
    Usage: {{ value|underscore_to_space }}
    Example: "check_plate" -> "Check Plate"
    """
    return str(value).replace('_', ' ').title()


@register.filter
def currency_for(record, fallback=''):
    if record is None:
        return fallback

    country = getattr(record, 'country', None)
    if country is None:
        for relation in (
            'zone',
            'parking_session',
            'reservation',
            'original_transaction',
            'transaction',
            'related_transaction',
            'user',
        ):
            related = getattr(record, relation, None)
            country = getattr(related, 'country', None) if related else None
            if country is not None:
                break

    if country is not None:
        return country.currency or country.currency_symbol or fallback
    return fallback
