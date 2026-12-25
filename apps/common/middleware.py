import time
from .models import set_current_country, get_current_country
from .utils import get_country_from_coords
from django.core.cache import cache
from django.utils import timezone
import logging

logger = logging.getLogger(__name__)

class RegionalContextMiddleware:
    """Middleware to set the regional context (Country) for the current thread.
    
    This identifies the user's country from their profile and sets it in a 
    thread-safe way so that the RegionalManager can automatically filter queries.
    """
    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        previous_country = get_current_country()
        set_current_country(None)
        if not request.session.get('all_countries_scope'):
            country_id = request.headers.get('X-Country-ID') or request.headers.get('X-Country-Code')
            if not country_id:
                country_id = request.META.get('HTTP_X_COUNTRY_ID') or request.META.get('HTTP_X_COUNTRY_CODE')

            if country_id:
                from .models import Country
                try:
                    if len(country_id) == 2:
                        country = Country.objects.get(iso_code=country_id.upper(), is_active=True)
                    else:
                        country = Country.objects.get(id=country_id, is_active=True)
                    set_current_country(country)
                    logger.debug(f"RegionalContext: Set country to {country.name} via header {country_id}")
                except (Country.DoesNotExist, Exception) as e:
                    logger.warning(f"RegionalContext: Failed to set country via header {country_id}: {e}")

            if not get_current_country():
                lat = request.headers.get('X-Latitude') or request.META.get('HTTP_X_LATITUDE')
                lon = request.headers.get('X-Longitude') or request.META.get('HTTP_X_LONGITUDE')

                if lat and lon:
                    try:
                        country = get_country_from_coords(lat, lon)
                        if country:
                            set_current_country(country)
                            logger.debug(f"RegionalContext: Set country to {country.name} via GPS coords ({lat}, {lon})")
                    except Exception as e:
                        logger.error(f"RegionalContext: GPS resolution failed: {e}")

            if request.user.is_authenticated and not get_current_country():
                session_country_id = request.session.get('selected_country_id')
                if session_country_id:
                    from .models import Country
                    try:
                        country = Country.objects.get(id=session_country_id)
                        set_current_country(country)
                    except Country.DoesNotExist:
                        pass

            if request.user.is_authenticated and not get_current_country():
                country = getattr(request.user, 'country', None)
                if country:
                    set_current_country(country)
                    logger.debug(f"RegionalContext: Set country to {country.name} via user profile")
        
        current_country = get_current_country()
        if request.user.is_authenticated and current_country != previous_country:
            request.user.clear_wallet_cache()
            logger.debug(f"RegionalContext: Cleared wallet cache due to country change from {previous_country} to {current_country}")
        
        start_time = time.time()
        response = self.get_response(request)
        duration = time.time() - start_time

        # Isolated Monitoring Logic
        try:
            if request.path.startswith('/api/'):
                country = get_current_country() or getattr(request.user, 'country', None)
                if country:
                    country_code = getattr(country, 'iso_code', None) or str(country.id)
                    now = timezone.now()
                    date_key = now.strftime('%Y%m%d')
                    hour_key = now.strftime('%Y%m%d%H')
                    
                    status_cat = f"{response.status_code // 100}xx"
                    
                    minute_key = now.strftime('%Y%m%d%H%M')
                    
                    keys = [
                        f"monitor:requests:country:{country_code}:total",
                        f"monitor:requests:country:{country_code}:{date_key}",
                        f"monitor:requests:country:{country_code}:{hour_key}",
                        f"monitor:requests:country:{country_code}:min:{minute_key}",
                        f"monitor:requests:country:{country_code}:{status_cat}",
                    ]
                    for key in keys:
                        # TTL for per-minute keys is shorter (30 mins) to save space
                        ttl = 600 if ':min:' in key else 604800
                        cache.add(key, 0, timeout=ttl)
                        cache.incr(key)
                    
                    # Track last latency and seen time
                    cache.set(f"monitor:latency:country:{country_code}:last", duration, timeout=300)
                    cache.set(
                        f"monitor:requests:country:{country_code}:last_seen",
                        now.isoformat(),
                        timeout=60 * 60 * 24 * 7,
                    )
        except Exception as e:
            # Ensuring monitoring logic NEVER breaks the main request
            logger.debug(f"RegionalContextTracking: Silently failed to update monitor counts: {e}")

        set_current_country(None)
        return response
