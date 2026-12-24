(() => {
    const configElement = document.getElementById('zone-map-config');
    const mapElement = document.getElementById('zoneMap');
    if (!configElement || !mapElement) return;

    const setMapMessage = (message) => {
        mapElement.replaceChildren();
        const alert = document.createElement('div');
        alert.className = 'alert alert-warning m-3';
        alert.setAttribute('role', 'status');
        alert.textContent = message;
        mapElement.appendChild(alert);
    };

    let config;
    try {
        config = JSON.parse(configElement.textContent);
    } catch (error) {
        console.error('Unable to parse zone map configuration.', error);
        const errorMessage = document.getElementById('zone-map-config-error')?.textContent.trim();
        setMapMessage(errorMessage);
        return;
    }

    if (!config.apiKey) {
        setMapMessage(config.messages.apiKeyMissing);
        return;
    }

    let loadTimeout = window.setTimeout(() => {
        setMapMessage(config.messages.loadFailed);
    }, 15000);

    window.gm_authFailure = () => {
        window.clearTimeout(loadTimeout);
        setMapMessage(config.messages.loadFailed);
    };

    window.initializeZoneMap = () => {
        window.clearTimeout(loadTimeout);
        if (!window.google?.maps) {
            setMapMessage(config.messages.loadFailed);
            return;
        }

        const center = { lat: 0.3476, lng: 32.5825 };
        mapElement.replaceChildren();
        const map = new google.maps.Map(mapElement, {
            center,
            zoom: 12,
            mapTypeControl: false,
            streetViewControl: false,
            fullscreenControl: true,
            zoomControl: true,
        });
        const bounds = new google.maps.LatLngBounds();
        const infoWindow = new google.maps.InfoWindow();
        const markers = [];

        (config.zones || []).forEach((zone) => {
            if (!Number.isFinite(zone.latitude) || !Number.isFinite(zone.longitude)) return;

            const occupancy = zone.totalSlots > 0
                ? Math.min(100, Math.round(zone.occupiedSlots * 100 / zone.totalSlots))
                : 0;
            const color = !zone.isActive
                ? '#7e8896'
                : occupancy > 80 ? '#d63939' : occupancy > 60 ? '#f59f00' : '#2fb344';
            const position = { lat: zone.latitude, lng: zone.longitude };
            const marker = new google.maps.Marker({
                map,
                position,
                title: zone.name,
                icon: {
                    path: google.maps.SymbolPath.CIRCLE,
                    scale: 9,
                    fillColor: color,
                    fillOpacity: 1,
                    strokeColor: '#ffffff',
                    strokeWeight: 2,
                },
            });
            const content = document.createElement('div');
            content.className = 'zone-map-info';

            const title = document.createElement('h3');
            title.textContent = zone.name;
            content.appendChild(title);

            const occupancyText = document.createElement('p');
            occupancyText.textContent = `${config.messages.occupancy}: ${occupancy}% · ${zone.occupiedSlots}/${zone.totalSlots}`;
            content.appendChild(occupancyText);

            const rate = document.createElement('p');
            rate.textContent = `${config.messages.rate}: ${zone.currencySymbol}${Number(zone.hourlyRate).toFixed(2)}`;
            content.appendChild(rate);

            const details = document.createElement('a');
            details.href = zone.detailUrl;
            details.textContent = config.messages.viewDetails;
            content.appendChild(details);

            marker.addListener('click', () => {
                infoWindow.setContent(content);
                infoWindow.open({ map, anchor: marker });
            });
            markers.push({ marker, zone });
            bounds.extend(position);
        });

        if (!markers.length) {
            map.setCenter(center);
            map.setZoom(12);
            setMapMessage(config.messages.noCoordinates);
            return;
        }

        const selected = markers.find(({ zone }) => zone.id === config.selectedZoneId);
        if (selected) {
            map.setCenter(selected.marker.getPosition());
            map.setZoom(16);
            google.maps.event.trigger(selected.marker, 'click');
        } else if (markers.length === 1) {
            map.setCenter(markers[0].marker.getPosition());
            map.setZoom(15);
        } else {
            map.fitBounds(bounds, 48);
        }

        window.zoneMap = map;
    };

    const script = document.createElement('script');
    const scriptUrl = new URL('https://maps.googleapis.com/maps/api/js');
    scriptUrl.searchParams.set('key', config.apiKey);
    scriptUrl.searchParams.set('callback', 'initializeZoneMap');
    scriptUrl.searchParams.set('language', config.language);
    script.async = true;
    script.defer = true;
    script.src = scriptUrl.toString();
    script.onerror = () => {
        window.clearTimeout(loadTimeout);
        setMapMessage(config.messages.loadFailed);
    };
    document.head.appendChild(script);
})();
