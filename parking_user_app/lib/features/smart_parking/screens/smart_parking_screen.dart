import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' as geo;
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/core/location_service.dart';
import 'package:parking_user_app/features/parking/providers/zone_provider.dart';
import 'package:parking_user_app/features/payments/screens/payment_webview_screen.dart';
import 'package:parking_user_app/features/smart_parking/models/smart_parking_models.dart';
import 'package:parking_user_app/features/smart_parking/providers/smart_parking_controller.dart';
import 'package:parking_user_app/features/smart_parking/services/api_smart_parking_repository.dart';
import 'package:parking_user_app/features/smart_parking/services/smart_parking_repository.dart';
import 'package:parking_user_app/features/smart_parking/widgets/smart_radial_duration_picker.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

class SmartParkingScreen extends StatelessWidget {
  const SmartParkingScreen({
    super.key,
    this.repository,
    this.displayName,
    this.email,
    this.phone,
    this.onOpenStandardParking,
  });

  final SmartParkingRepository? repository;
  final String? displayName;
  final String? email;
  final String? phone;
  final VoidCallback? onOpenStandardParking;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          SmartParkingController(repository ?? ApiSmartParkingRepository())
            ..load(),
      child: _SmartParkingView(onOpenStandardParking: onOpenStandardParking),
    );
  }
}

class _SmartParkingView extends StatefulWidget {
  const _SmartParkingView({this.onOpenStandardParking});

  final VoidCallback? onOpenStandardParking;

  @override
  State<_SmartParkingView> createState() => _SmartParkingViewState();
}

class _SmartParkingViewState extends State<_SmartParkingView> {
  GoogleMapController? _mapController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _regionController = TextEditingController();
  final TextEditingController _nicknameController = TextEditingController();
  final GlobalKey<FormState> _vehicleFormKey = GlobalKey<FormState>();
  SmartVehicle? _editingVehicle;
  String _countryCode = 'DE';
  bool _expressPay = false;
  bool _rental = false;
  bool _electric = false;
  String? _deleteVehicleId;
  bool _deleteAccountConfirmedOnce = false;
  SmartParkingAccount? _accountDraft;
  bool _recentExpanded = false;
  bool _recentDismissed = false;
  double _zoom = 14;
  bool _gpsLocked = false;
  String? _lastCameraZoneId;

  @override
  void dispose() {
    _searchController.dispose();
    _plateController.dispose();
    _regionController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SmartParkingController>();
    final l10n = AppLocalizations.of(context);
    return PopScope<void>(
      canPop: controller.overlay == SmartParkingOverlay.none,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backFromOverlay(controller);
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Stack(
          fit: StackFit.expand,
          children: [
            _buildMap(controller),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 10,
              left: 14,
              right: 14,
              child: _buildTopBar(controller, l10n),
            ),
            Positioned(
              right: 14,
              top: MediaQuery.sizeOf(context).height * 0.38,
              child: Column(
                children: [
                  _MapAction(
                    icon: Icons.my_location_rounded,
                    tooltip: l10n.myLocation,
                    onTap: _recenter,
                  ),
                  const SizedBox(height: 10),
                  _MapAction(
                    icon: Icons.info_outline_rounded,
                    tooltip: l10n.zoneInformation,
                    onTap: () {
                      final zone = controller.selectedZone;
                      if (zone != null) controller.selectZone(zone);
                    },
                  ),
                ],
              ),
            ),
            if (controller.overlay == SmartParkingOverlay.drawer)
              _buildDrawer(controller, l10n),
            if (controller.overlay != SmartParkingOverlay.drawer)
              _buildBottomPanel(controller, l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(SmartParkingController controller) {
    final zones = controller.visibleZones;
    final selectedZone = controller.selectedZone;
    if (selectedZone != null && _lastCameraZoneId != selectedZone.id) {
      _lastCameraZoneId = selectedZone.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(
              selectedZone.centroid.latitude,
              selectedZone.centroid.longitude,
            ),
            _zoom,
          ),
        );
      });
    }
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(
          controller.selectedZone?.centroid.latitude ?? 52.5163,
          controller.selectedZone?.centroid.longitude ?? 13.3889,
        ),
        zoom: _zoom,
      ),
      minMaxZoomPreference: const MinMaxZoomPreference(4, 19),
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      onMapCreated: (mapController) => _mapController = mapController,
      onCameraMove: (position) {
        if (mounted && _zoom != position.zoom) {
          setState(() => _zoom = position.zoom);
        }
      },
      polygons: {
        for (final zone in zones)
          if (zone.polygon.length >= 3)
            Polygon(
              polygonId: PolygonId(zone.id),
              points: zone.polygon
                  .map((point) => LatLng(point.latitude, point.longitude))
                  .toList(growable: false),
              fillColor:
                  (zone.isCharging
                          ? AppTheme.successColor
                          : AppTheme.primaryColor)
                      .withValues(
                        alpha: zone.id == controller.selectedZone?.id
                            ? 0.28
                            : 0.14,
                      ),
              strokeColor: zone.isCharging
                  ? AppTheme.successColor
                  : AppTheme.primaryColor,
              strokeWidth: zone.id == controller.selectedZone?.id ? 3 : 2,
              consumeTapEvents: true,
              onTap: () =>
                  context.read<SmartParkingController>().selectZone(zone),
            ),
      },
      circles: {
        for (final zone in zones)
          Circle(
            circleId: CircleId(zone.id),
            center: LatLng(zone.centroid.latitude, zone.centroid.longitude),
            radius: 36,
            fillColor:
                (zone.isCharging
                        ? AppTheme.successColor
                        : AppTheme.primaryColor)
                    .withValues(alpha: 0.08),
            strokeColor:
                (zone.isCharging
                        ? AppTheme.successColor
                        : AppTheme.primaryColor)
                    .withValues(alpha: 0.35),
            strokeWidth: 1,
          ),
      },
      markers: {
        for (final zone in zones)
          Marker(
            markerId: MarkerId(zone.id),
            position: LatLng(zone.centroid.latitude, zone.centroid.longitude),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              zone.isCharging
                  ? BitmapDescriptor.hueGreen
                  : BitmapDescriptor.hueAzure,
            ),
            infoWindow: InfoWindow(
              title: zone.name,
              snippet: zone.isCharging
                  ? 'EV · ${zone.operator}'
                  : '${_money(zone.tariffRules.hourlyRate, zone.tariffRules.currencyCode)} / h',
            ),
            onTap: () =>
                context.read<SmartParkingController>().selectZone(zone),
          ),
      },
    );
  }

  Widget _buildTopBar(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Row(
    children: [
      _MapAction(
        icon: Icons.search_rounded,
        tooltip: l10n.search,
        onTap: () {
          _searchController.text = controller.query;
          controller.open(SmartParkingOverlay.search);
        },
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.smartParking,
                style: const TextStyle(
                  color: AppTheme.primaryDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                controller.selectedZone?.operator.trim().isNotEmpty == true
                    ? controller.selectedZone!.operator
                    : l10n.nearbyZones,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 9),
      _MapAction(
        icon: controller.evOnly ? Icons.bolt_rounded : Icons.ev_station_rounded,
        tooltip: l10n.chargingOverlay,
        active: controller.evOnly,
        onTap: controller.toggleEv,
      ),
      const SizedBox(width: 8),
      if (widget.onOpenStandardParking != null) ...[
        _MapAction(
          icon: Icons.local_parking_rounded,
          tooltip: l10n.standardParking,
          onTap: widget.onOpenStandardParking!,
        ),
        const SizedBox(width: 8),
      ],
      _MapAction(
        icon: Icons.menu_rounded,
        tooltip: l10n.account,
        onTap: () => controller.open(SmartParkingOverlay.drawer),
      ),
    ],
  );

  Widget _buildBottomPanel(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final isHome = controller.overlay == SmartParkingOverlay.none;
    final isExpanded = controller.overlay != SmartParkingOverlay.none;
    final isFullHeightOverlay = {
      SmartParkingOverlay.activity,
      SmartParkingOverlay.vehicles,
      SmartParkingOverlay.receipt,
    }.contains(controller.overlay);
    final availableHeight = MediaQuery.sizeOf(context).height;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: isHome
              ? math.min(availableHeight * 0.48, 430)
              : isFullHeightOverlay
              ? math.min(availableHeight * 0.9, 760)
              : math.min(availableHeight * 0.78, 690),
          decoration: BoxDecoration(
            color: AppTheme.backgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: AppTheme.borderColor),
            boxShadow: const [
              BoxShadow(
                color: Color(0x240B2940),
                blurRadius: 24,
                offset: Offset(0, -5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 9),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderColor,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  isFullHeightOverlay ? 6 : 10,
                  12,
                  isFullHeightOverlay ? 4 : 8,
                ),
                child: Row(
                  children: [
                    if (!isHome)
                      IconButton(
                        tooltip: l10n.back,
                        onPressed: () => _backFromOverlay(controller),
                        icon: const Icon(Icons.arrow_back_rounded),
                      )
                    else
                      const Icon(
                        Icons.local_parking_rounded,
                        color: AppTheme.primaryColor,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _currentOverlayTitle(controller, l10n),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (isExpanded)
                      IconButton(
                        tooltip: l10n.close,
                        onPressed: controller.closeOverlay,
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: SingleChildScrollView(
                    key: ValueKey(controller.overlay),
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    child: _overlayContent(controller, l10n),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _overlayTitle(SmartParkingOverlay overlay, AppLocalizations l10n) =>
      switch (overlay) {
        SmartParkingOverlay.none => l10n.nearbyZones,
        SmartParkingOverlay.drawer => l10n.smartParking,
        SmartParkingOverlay.search => l10n.search,
        SmartParkingOverlay.zoneInfo => l10n.zoneInformation,
        SmartParkingOverlay.vehicles => l10n.vehicles,
        SmartParkingOverlay.vehicleForm =>
          _editingVehicle == null ? l10n.addVehicle : l10n.editVehicle,
        SmartParkingOverlay.duration => l10n.durationDialTitle,
        SmartParkingOverlay.review => l10n.reviewParking,
        SmartParkingOverlay.activity => l10n.activity,
        SmartParkingOverlay.receipt => l10n.receipt,
        SmartParkingOverlay.account => l10n.account,
        SmartParkingOverlay.payments => l10n.payments,
      };

  String _currentOverlayTitle(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final session = controller.selectedSession;
    if (controller.overlay == SmartParkingOverlay.receipt &&
        session?.status == ParkingSessionStatus.active &&
        session!.endAt.isAfter(DateTime.now())) {
      return l10n.activeSession;
    }
    return _overlayTitle(controller.overlay, l10n);
  }

  void _backFromOverlay(SmartParkingController controller) {
    switch (controller.overlay) {
      case SmartParkingOverlay.duration:
        controller.open(SmartParkingOverlay.vehicles);
        break;
      case SmartParkingOverlay.review:
        controller.open(SmartParkingOverlay.duration);
        break;
      case SmartParkingOverlay.vehicleForm:
        controller.open(SmartParkingOverlay.vehicles);
        break;
      case SmartParkingOverlay.receipt:
        controller.open(SmartParkingOverlay.activity);
        break;
      default:
        controller.closeOverlay();
    }
  }

  Widget _overlayContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    if (controller.isLoading && controller.zones.isEmpty) {
      return const _PanelSkeleton();
    }
    if (controller.errorMessage != null) {
      if (controller.overlay == SmartParkingOverlay.none &&
          controller.zones.isEmpty) {
        return Column(
          children: [
            _ErrorMessage(
              message: _localizedError(controller.errorMessage!, l10n),
            ),
            FilledButton(onPressed: controller.load, child: Text(l10n.refresh)),
          ],
        );
      }
    }
    return switch (controller.overlay) {
      SmartParkingOverlay.none => _discoveryContent(controller, l10n),
      SmartParkingOverlay.drawer => const SizedBox.shrink(),
      SmartParkingOverlay.search => _searchContent(controller, l10n),
      SmartParkingOverlay.zoneInfo => _zoneInfoContent(controller, l10n),
      SmartParkingOverlay.vehicles => _vehiclesContent(controller, l10n),
      SmartParkingOverlay.vehicleForm => _vehicleFormContent(controller, l10n),
      SmartParkingOverlay.duration => _durationContent(controller, l10n),
      SmartParkingOverlay.review => _reviewContent(controller, l10n),
      SmartParkingOverlay.activity => _activityContent(controller, l10n),
      SmartParkingOverlay.receipt => _receiptContent(controller, l10n),
      SmartParkingOverlay.account => _accountContent(controller, l10n),
      SmartParkingOverlay.payments => _paymentsContent(controller, l10n),
    };
  }

  Widget _discoveryContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _demoNotice(l10n),
      const SizedBox(height: 10),
      if (_zoom < 10)
        OutlinedButton.icon(
          onPressed: () {
            setState(() => _zoom = 14);
            _mapController?.animateCamera(
              CameraUpdate.newLatLngZoom(
                controller.selectedZone == null
                    ? const LatLng(52.5163, 13.3889)
                    : LatLng(
                        controller.selectedZone!.centroid.latitude,
                        controller.selectedZone!.centroid.longitude,
                      ),
                14,
              ),
            );
          },
          icon: const Icon(Icons.zoom_in_rounded),
          label: Text(l10n.showNearbyZones),
        )
      else
        _locationStatus(l10n),
      const SizedBox(height: 12),
      _filterControls(controller, l10n),
      const SizedBox(height: 12),
      if (controller.sessions.any(
        (session) => session.status == ParkingSessionStatus.active,
      ))
        _activeSessionCard(controller, l10n),
      Text(
        l10n.nearbyZones,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 6),
      if (controller.visibleZones.isEmpty)
        _emptyZones(l10n, () => controller.open(SmartParkingOverlay.search))
      else
        for (final zone in controller.visibleZones)
          _zoneCard(zone, controller, l10n),
    ],
  );

  Widget _searchContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final recentSessions = controller.sessions;
    final shownSessions = _recentExpanded
        ? recentSessions
        : recentSessions.take(2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _demoNotice(l10n),
        const SizedBox(height: 12),
        TextField(
          controller: _searchController,
          autofocus: true,
          onChanged: controller.setQuery,
          onSubmitted: (query) {
            controller.setQuery(query);
            final matches = controller.visibleZones;
            if (matches.isNotEmpty) {
              _mapController?.animateCamera(
                CameraUpdate.newLatLngZoom(
                  LatLng(
                    matches.first.centroid.latitude,
                    matches.first.centroid.longitude,
                  ),
                  15,
                ),
              );
              setState(() => _zoom = 15);
            }
          },
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: l10n.searchNearby,
            suffixIcon: IconButton(
              tooltip: l10n.close,
              onPressed: () {
                _searchController.clear();
                controller.setQuery('');
              },
              icon: const Icon(Icons.close_rounded),
            ),
            filled: true,
          ),
        ),
        if (!_recentDismissed && recentSessions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.recentSessions,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _recentDismissed = true),
                child: Text(l10n.dismiss),
              ),
              IconButton(
                tooltip: _recentExpanded ? l10n.showLess : l10n.showMore,
                onPressed: () =>
                    setState(() => _recentExpanded = !_recentExpanded),
                icon: Icon(
                  _recentExpanded ? Icons.expand_less : Icons.expand_more,
                ),
              ),
            ],
          ),
          for (final session in shownSessions)
            _recentSessionRow(
              session,
              controller,
              l10n,
              Localizations.localeOf(context).toLanguageTag(),
            ),
        ],
        const SizedBox(height: 12),
        Text(
          l10n.nearbyZones,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        _filterControls(controller, l10n),
        const SizedBox(height: 8),
        for (final zone in controller.visibleZones)
          _zoneCard(zone, controller, l10n),
        if (controller.visibleZones.isEmpty)
          _emptyZones(l10n, () => controller.setQuery('')),
      ],
    );
  }

  Widget _zoneInfoContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final zone = controller.selectedZone;
    if (zone == null) return _emptyZones(l10n, controller.closeOverlay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _demoNotice(l10n),
        const SizedBox(height: 14),
        Row(
          children: [
            _ParkingBadge(ev: zone.isCharging),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                zone.name,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _InfoRow(label: l10n.zoneCode, value: _spacedCode(zone.code)),
        _InfoRow(label: l10n.operator, value: zone.operator),
        _InfoRow(
          label: l10n.tariff,
          value:
              '${_money(zone.tariffRules.hourlyRate, zone.tariffRules.currencyCode)}/h',
        ),
        _InfoRow(
          label: l10n.maxDuration,
          value: _durationLabel(zone.tariffRules.maxDurationMinutes),
        ),
        _InfoRow(
          label: l10n.expressPay,
          value: zone.supportsAnpr ? l10n.supported : l10n.notSupported,
        ),
        if (zone.tariffRules.freeMinutes > 0)
          _InfoRow(
            label: l10n.tariff,
            value:
                '${zone.tariffRules.freeMinutes} ${l10n.minuteAbbrev} ${l10n.freeMinutes}',
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () {
            if (controller.vehicles.isEmpty) {
              controller.open(SmartParkingOverlay.vehicleForm);
            } else {
              controller.open(SmartParkingOverlay.vehicles);
            }
          },
          icon: const Icon(Icons.local_parking_rounded),
          label: Text(l10n.selectVehicle),
        ),
      ],
    );
  }

  Widget _vehiclesContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _demoNotice(l10n),
      const SizedBox(height: 10),
      if (controller.vehicles.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(l10n.noVehicles),
        ),
      for (final vehicle in controller.vehicles)
        _vehicleCard(vehicle, controller, l10n),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => _openVehicleForm(),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.addVehicle),
      ),
    ],
  );

  Widget _vehicleFormContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Form(
    key: _vehicleFormKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _demoNotice(l10n),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _countryCode,
          decoration: InputDecoration(labelText: l10n.vehicleCountry),
          items: const [
            DropdownMenuItem(value: 'DE', child: Text('🇩🇪  DE')),
            DropdownMenuItem(value: 'AT', child: Text('🇦🇹  AT')),
            DropdownMenuItem(value: 'CH', child: Text('🇨🇭  CH')),
            DropdownMenuItem(value: 'NL', child: Text('🇳🇱  NL')),
            DropdownMenuItem(value: 'FR', child: Text('🇫🇷  FR')),
          ],
          onChanged: (value) => setState(() => _countryCode = value ?? 'DE'),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _plateController,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: l10n.licensePlate,
            prefixIcon: const Icon(Icons.directions_car_rounded),
            prefixText: '$_countryCode  ',
          ),
          validator: (value) {
            final plate = value?.trim() ?? '';
            return RegExp(r'^[A-Za-z0-9 -]{4,12}$').hasMatch(plate)
                ? null
                : l10n.vehicleRequiredFields;
          },
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _regionController,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: l10n.district,
            prefixIcon: const Icon(Icons.map_outlined),
          ),
          validator: (value) =>
              (value?.trim().isNotEmpty ?? false) ? null : l10n.district,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _nicknameController,
          decoration: InputDecoration(
            labelText: l10n.nickname,
            prefixIcon: const Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 12),
        _CapabilityTile(
          title: l10n.expressPay,
          helper: l10n.expressPayHelp,
          value: _expressPay,
          icon: Icons.camera_alt_outlined,
          onChanged: (value) => setState(() => _expressPay = value),
        ),
        _CapabilityTile(
          title: l10n.rentalVehicle,
          helper: l10n.rentalVehicleHelp,
          value: _rental,
          icon: Icons.key_outlined,
          onChanged: (value) => setState(() => _rental = value),
        ),
        _CapabilityTile(
          title: l10n.evMode,
          helper: l10n.evModeHelp,
          value: _electric,
          icon: Icons.bolt_rounded,
          onChanged: (value) => setState(() => _electric = value),
        ),
        if (controller.errorMessage != null)
          _ErrorMessage(
            message: _localizedError(controller.errorMessage!, l10n),
          ),
        if (_editingVehicle != null && _deleteVehicleId == _editingVehicle!.id)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.removeVehicleConfirm,
              style: const TextStyle(color: AppTheme.errorColor),
            ),
          ),
        if (_editingVehicle != null)
          TextButton.icon(
            onPressed: () {
              if (_deleteVehicleId != _editingVehicle!.id) {
                setState(() => _deleteVehicleId = _editingVehicle!.id);
              } else {
                unawaited(_removeVehicle(controller, _editingVehicle!.id));
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(l10n.removeVehicle),
          ),
        if (!_vehicleFieldsValid)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.vehicleRequiredFields,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
            ),
          ),
        FilledButton(
          onPressed: controller.isSaving || !_vehicleFieldsValid
              ? null
              : () => _saveVehicle(controller),
          child: controller.isSaving
              ? const CircularProgressIndicator()
              : Text(l10n.saveVehicle),
        ),
      ],
    ),
  );

  Widget _durationContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final zone = controller.selectedZone;
    if (zone == null) return const SizedBox.shrink();
    final endAt = DateTime.now().add(
      Duration(minutes: controller.durationMinutes),
    );
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _zonePill(zone),
        const SizedBox(height: 8),
        SmartRadialDurationPicker(
          minutes: controller.durationMinutes,
          maxMinutes: zone.tariffRules.maxDurationMinutes,
          onChanged: controller.setDuration,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              const Icon(Icons.schedule_rounded, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.endsAt)),
              Text(
                DateFormat('HH:mm', locale).format(endAt),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _priceRow(
          l10n.estimatedTotal,
          _money(
            _estimatedTotal(zone, controller.durationMinutes),
            zone.tariffRules.currencyCode,
          ),
        ),
        FilledButton(
          onPressed: controller.vehicles.isEmpty
              ? () => controller.open(SmartParkingOverlay.vehicleForm)
              : () => controller.open(SmartParkingOverlay.review),
          child: Text(l10n.continueParking),
        ),
      ],
    );
  }

  Widget _reviewContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final zone = controller.selectedZone;
    final vehicle = controller.selectedVehicle;
    if (zone == null || vehicle == null) {
      return _emptyZones(
        l10n,
        () => controller.open(SmartParkingOverlay.vehicles),
      );
    }
    final payment = controller.defaultPaymentMethod;
    final endsAt = DateTime.now().add(
      Duration(minutes: controller.durationMinutes),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _demoNotice(l10n),
        const SizedBox(height: 12),
        _InfoRow(label: l10n.chooseVehicle, value: vehicle.plate),
        _InfoRow(label: l10n.chooseZone, value: '${zone.code} · ${zone.name}'),
        _InfoRow(
          label: l10n.parkingWindow,
          value:
              '${DateFormat('HH:mm', Localizations.localeOf(context).toLanguageTag()).format(DateTime.now())} – ${DateFormat('HH:mm', Localizations.localeOf(context).toLanguageTag()).format(endsAt)}',
        ),
        _InfoRow(
          label: l10n.estimatedTotal,
          value: _money(
            _estimatedTotal(zone, controller.durationMinutes),
            zone.tariffRules.currencyCode,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.billingProfile,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        SegmentedButton<ParkingProfileType>(
          segments: [
            ButtonSegment(
              value: ParkingProfileType.private,
              label: Text(l10n.privateProfile),
            ),
            ButtonSegment(
              value: ParkingProfileType.business,
              label: Text(l10n.businessProfile),
            ),
          ],
          selected: {controller.profileType},
          onSelectionChanged: (value) => controller.setProfile(value.first),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => controller.open(SmartParkingOverlay.payments),
          icon: const Icon(Icons.payment_rounded),
          label: Text(
            '${l10n.paymentRail}: ${payment == null ? l10n.walletTab : _paymentMethodLabel(payment, l10n)}',
          ),
        ),
        if (controller.profileType == ParkingProfileType.business)
          Text(
            l10n.businessProfile,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: AppTheme.primaryColor),
          ),
        if (controller.errorMessage != null)
          _ErrorMessage(
            message: _localizedError(controller.errorMessage!, l10n),
          ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: controller.isSaving
              ? null
              : () => _startSession(controller, l10n),
          icon: const Icon(Icons.local_parking_rounded),
          label: Text(l10n.reviewAndStart),
        ),
      ],
    );
  }

  Widget _activityContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    if (controller.sessions.isEmpty) {
      return _emptyZones(l10n, controller.closeOverlay);
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final grouped = <String, List<SmartParkingSession>>{};
    for (final session in controller.sessions) {
      final group = DateFormat('MMMM yyyy', locale).format(session.startAt);
      grouped.putIfAbsent(group, () => []).add(session);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _demoNotice(l10n),
        for (final entry in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 5),
            child: Text(
              entry.key,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          for (final session in entry.value)
            _activitySession(session, controller, l10n, locale),
        ],
      ],
    );
  }

  Widget _receiptContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final session = controller.selectedSession;
    if (session == null) return _emptyZones(l10n, controller.closeOverlay);
    final zone = controller.zones
        .where((item) => item.id == session.zoneId)
        .firstOrNull;
    final vehicle = controller.vehicles
        .where((item) => item.id == session.vehicleId)
        .firstOrNull;
    if (session.status == ParkingSessionStatus.active &&
        session.endAt.isAfter(DateTime.now())) {
      return _activeSessionContent(controller, session, zone, vehicle, l10n);
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoRow(
          label: l10n.chooseVehicle,
          value: vehicle?.plate ?? session.vehicleId,
        ),
        _InfoRow(
          label: l10n.chooseZone,
          value: zone == null ? session.zoneId : '${zone.code} · ${zone.name}',
        ),
        _InfoRow(
          label: l10n.parkingWindow,
          value:
              '${DateFormat('d MMM, HH:mm', locale).format(session.startAt)} – ${DateFormat('d MMM, HH:mm', locale).format(session.endAt)}',
        ),
        _InfoRow(
          label: l10n.billingProfile,
          value: session.profileType == ParkingProfileType.business
              ? l10n.businessProfile
              : l10n.privateProfile,
        ),
        const Divider(height: 24),
        _priceRow(
          l10n.baseFare,
          _money(session.pricing.fare, session.pricing.currencyCode),
        ),
        _priceRow(
          l10n.serviceFee,
          _money(session.pricing.serviceFee, session.pricing.currencyCode),
        ),
        _priceRow(
          l10n.estimatedTotal,
          _money(session.pricing.total, session.pricing.currencyCode),
          strong: true,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: ValueKey('session-note-${session.id}'),
          initialValue: _noteDraftSessionId == session.id
              ? _noteDraft ?? session.note
              : session.note,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: l10n.sessionNote,
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) {
            _noteDraftSessionId = session.id;
            _noteDraft = value;
          },
        ),
        const SizedBox(height: 7),
        OutlinedButton(
          onPressed: controller.isSaving
              ? null
              : () async {
                  final success = await controller.saveNote(
                    session.id,
                    _noteDraftSessionId == session.id
                        ? _noteDraft ?? session.note
                        : session.note,
                  );
                  if (success && mounted) _showMessage(l10n.saveNote);
                },
          child: Text(l10n.saveNote),
        ),
        OutlinedButton.icon(
          onPressed: controller.isSaving
              ? null
              : () async {
                  final success = await controller.emailReceipt(
                    session.id,
                    locale: Localizations.localeOf(context).languageCode,
                  );
                  if (mounted) {
                    _showMessage(
                      success ? l10n.receiptSent : l10n.operationFailed,
                    );
                  }
                },
          icon: const Icon(Icons.email_outlined),
          label: Text(l10n.emailReceipt),
        ),
        TextButton.icon(
          onPressed: () => _showMessage(l10n.requestSupport),
          icon: const Icon(Icons.support_agent_rounded),
          label: Text(l10n.requestSupport),
        ),
      ],
    );
  }

  Widget _activeSessionContent(
    SmartParkingController controller,
    SmartParkingSession session,
    ParkingZone? zone,
    SmartVehicle? vehicle,
    AppLocalizations l10n,
  ) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final endTime = DateFormat('HH:mm', locale).format(session.endAt.toLocal());
    final qrData = session.qrCodeData?.trim().isNotEmpty == true
        ? session.qrCodeData!
        : session.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.successColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.successColor.withValues(alpha: 0.24),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.successColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.parkingIsActiveTitle,
                  style: const TextStyle(
                    color: AppTheme.successColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            children: [
              Text(
                l10n.timeRemaining,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              _SessionCountdown(
                endAt: session.endAt,
                onExpired: controller.load,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.sessionEndsAt(endTime),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: 190,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.showPassToOfficer,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _InfoRow(
          label: l10n.chooseVehicle,
          value: vehicle?.plate ?? session.vehicleId,
        ),
        _InfoRow(
          label: l10n.chooseZone,
          value: zone == null ? session.zoneId : '${zone.code} · ${zone.name}',
        ),
        _InfoRow(
          label: l10n.billingProfile,
          value: session.profileType == ParkingProfileType.business
              ? l10n.businessProfile
              : l10n.privateProfile,
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: controller.isSaving
              ? null
              : () => _stopSession(controller, session.id, l10n),
          icon: const Icon(Icons.stop_circle_outlined),
          label: Text(l10n.stopSession),
        ),
        OutlinedButton.icon(
          onPressed: controller.isSaving
              ? null
              : () => _extendSession(controller, session.id, l10n),
          icon: const Icon(Icons.add_alarm_rounded),
          label: Text(l10n.extendSession),
        ),
      ],
    );
  }

  String? _noteDraft;
  String? _noteDraftSessionId;

  Widget _accountContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final account = controller.account;
    if (account == null) return const _PanelSkeleton();
    _accountDraft ??= account;
    final draft = _accountDraft!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _demoNotice(l10n),
        const SizedBox(height: 12),
        SegmentedButton<ParkingProfileType>(
          segments: [
            ButtonSegment(
              value: ParkingProfileType.private,
              label: Text(l10n.privateProfile),
            ),
            ButtonSegment(
              value: ParkingProfileType.business,
              label: Text(l10n.businessProfile),
            ),
          ],
          selected: {controller.profileType},
          onSelectionChanged: (value) => controller.setProfile(value.first),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.profileDetails,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: draft.name,
          decoration: InputDecoration(labelText: l10n.name),
          onChanged: (value) =>
              _accountDraft = _accountCopy(_accountDraft!, name: value),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: draft.email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: l10n.email,
            helperText: draft.emailVerified ? null : l10n.emailUnverified,
          ),
          onChanged: (value) =>
              _accountDraft = _accountCopy(_accountDraft!, email: value),
        ),
        if (!draft.emailVerified)
          TextButton.icon(
            onPressed: () => _showMessage(l10n.verifyEmail),
            icon: const Icon(Icons.verified_outlined),
            label: Text(l10n.verifyEmail),
          ),
        TextFormField(
          initialValue: draft.address,
          decoration: InputDecoration(labelText: l10n.address),
          onChanged: (value) =>
              _accountDraft = _accountCopy(_accountDraft!, address: value),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: draft.phone,
          keyboardType: TextInputType.phone,
          readOnly: true,
          decoration: InputDecoration(labelText: l10n.phone),
        ),
        const SizedBox(height: 10),
        _InfoRow(
          label: l10n.credits,
          value: _money(draft.credits, draft.currencyCode),
        ),
        _InfoRow(label: l10n.promotions, value: '${draft.promotions}'),
        FilledButton(
          onPressed: controller.isSaving
              ? null
              : () async {
                  final success = await controller.saveAccount(
                    _accountDraft!.copyWith(
                      preferredProfile: controller.profileType,
                    ),
                  );
                  if (mounted) {
                    _showMessage(
                      success ? l10n.savedSuccessfully : l10n.operationFailed,
                    );
                  }
                },
          child: Text(l10n.saveChanges),
        ),
        const Divider(height: 28),
        TextButton.icon(
          onPressed: () => _showMessage(l10n.legalAndVignettes),
          icon: const Icon(Icons.policy_outlined),
          label: Text(l10n.legalAndVignettes),
        ),
        if (_deleteAccountConfirmedOnce)
          Text(
            l10n.deleteAccountSecondConfirm,
            style: const TextStyle(color: AppTheme.errorColor),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
          onPressed: () {
            if (!_deleteAccountConfirmedOnce) {
              setState(() => _deleteAccountConfirmedOnce = true);
            } else {
              setState(() => _deleteAccountConfirmedOnce = false);
              _showMessage(l10n.demoNotice);
            }
          },
          icon: const Icon(Icons.delete_forever_outlined),
          label: Text(l10n.deleteAccount),
        ),
      ],
    );
  }

  Widget _paymentsContent(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final method in controller.paymentMethods)
        Card(
          margin: const EdgeInsets.only(bottom: 7),
          child: ListTile(
            leading: Icon(_paymentIcon(method.rail)),
            title: Text(_paymentMethodLabel(method, l10n)),
            subtitle: Text(_paymentScopeLabel(method.scope, l10n)),
            trailing: method.isDefault
                ? const Icon(Icons.check_circle, color: AppTheme.successColor)
                : TextButton(
                    onPressed: () async {
                      final success = await controller.setDefaultPayment(
                        method.id,
                      );
                      if (!success && mounted) {
                        _showMessage(l10n.operationFailed);
                      }
                    },
                    child: Text(l10n.setAsDefault),
                  ),
          ),
        ),
    ],
  );

  Widget _buildDrawer(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Positioned.fill(
    child: Material(
      color: Colors.black.withValues(alpha: 0.42),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.closeOverlay,
              child: const SizedBox.expand(),
            ),
          ),
          SafeArea(
            left: false,
            child: Container(
              width: math.min(MediaQuery.sizeOf(context).width * 0.86, 390),
              height: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
              decoration: const BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(26),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.smartParking,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        onPressed: controller.closeOverlay,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  _demoNotice(l10n),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: ListView(
                        children: [
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 9,
                            crossAxisSpacing: 9,
                            childAspectRatio: 1.55,
                            children: [
                              _DrawerTile(
                                icon: Icons.history_rounded,
                                label: l10n.activity,
                                onTap: () => controller.open(
                                  SmartParkingOverlay.activity,
                                ),
                              ),
                              _DrawerTile(
                                icon: Icons.directions_car_rounded,
                                label: l10n.vehicles,
                                onTap: () => controller.open(
                                  SmartParkingOverlay.vehicles,
                                ),
                              ),
                              _DrawerTile(
                                icon: Icons.person_outline_rounded,
                                label: l10n.account,
                                onTap: () => controller.open(
                                  SmartParkingOverlay.account,
                                ),
                              ),
                              _DrawerTile(
                                icon: Icons.credit_card_rounded,
                                label: l10n.payments,
                                onTap: () => controller.open(
                                  SmartParkingOverlay.payments,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _DrawerRow(
                            icon: Icons.camera_alt_outlined,
                            title: l10n.expressPay,
                            onTap: () =>
                                controller.open(SmartParkingOverlay.vehicles),
                          ),
                          _DrawerRow(
                            icon: Icons.notifications_none_rounded,
                            title: l10n.notifications,
                            onTap: () => _showMessage(l10n.demoNotice),
                          ),
                          _DrawerRow(
                            icon: Icons.autorenew_rounded,
                            title: l10n.subscriptions,
                            onTap: () => _showMessage(l10n.demoNotice),
                          ),
                          _DrawerRow(
                            icon: Icons.business_outlined,
                            title: l10n.businessProfile,
                            onTap: () {
                              controller.setProfile(
                                ParkingProfileType.business,
                              );
                              controller.open(SmartParkingOverlay.account);
                            },
                          ),
                          _DrawerRow(
                            icon: Icons.confirmation_number_outlined,
                            title: l10n.permits,
                            onTap: () => _showMessage(l10n.demoNotice),
                          ),
                          _DrawerRow(
                            icon: Icons.inbox_outlined,
                            title: l10n.inbox,
                            onTap: () => _showMessage(l10n.demoNotice),
                          ),
                          _DrawerRow(
                            icon: Icons.help_outline_rounded,
                            title: l10n.helpAndSupport,
                            onTap: () => _showMessage(l10n.requestSupport),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _filterControls(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        _FilterChip(
          label: l10n.parkingZones,
          selected: controller.filter == SmartParkingFilter.all,
          onTap: () => controller.setFilter(SmartParkingFilter.all),
        ),
        _FilterChip(
          label: l10n.streetParking,
          selected: controller.filter == SmartParkingFilter.street,
          onTap: () => controller.setFilter(SmartParkingFilter.street),
        ),
        _FilterChip(
          label: l10n.garages,
          selected: controller.filter == SmartParkingFilter.garage,
          onTap: () => controller.setFilter(SmartParkingFilter.garage),
        ),
        _FilterChip(
          label: l10n.charging,
          selected: controller.filter == SmartParkingFilter.charging,
          onTap: () => controller.setFilter(SmartParkingFilter.charging),
        ),
      ],
    ),
  );

  Widget _zoneCard(
    ParkingZone zone,
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => controller.selectZone(zone),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            _ParkingBadge(ev: zone.isCharging),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    zone.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${zone.code} · ${zone.operator}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${_money(zone.tariffRules.hourlyRate, zone.tariffRules.currencyCode)}/h',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _vehicleCard(
    SmartVehicle vehicle,
    SmartParkingController controller,
    AppLocalizations l10n,
  ) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => controller.selectVehicle(vehicle.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.primaryDark,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                vehicle.country,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.plate,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    vehicle.nickname.isEmpty
                        ? vehicle.region
                        : '${vehicle.nickname} · ${vehicle.region}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (vehicle.isEv ||
                      vehicle.isRental ||
                      vehicle.expressPayEnabled)
                    Text(
                      [
                        if (vehicle.isEv) l10n.evMode,
                        if (vehicle.isRental) l10n.rentalVehicle,
                        if (vehicle.expressPayEnabled) l10n.expressPay,
                      ].join(' · '),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppTheme.primaryColor,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.setDefaultVehicle,
              onPressed: () async {
                final saved = await controller.setDefaultVehicle(vehicle.id);
                if (!saved && mounted) _showMessage(l10n.operationFailed);
              },
              icon: Icon(
                vehicle.isDefault ? Icons.star_rounded : Icons.star_outline,
                color: vehicle.isDefault
                    ? AppTheme.accentColor
                    : AppTheme.textSecondary,
              ),
            ),
            IconButton(
              tooltip: l10n.editVehicle,
              onPressed: () => _openVehicleForm(vehicle),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _activitySession(
    SmartParkingSession session,
    SmartParkingController controller,
    AppLocalizations l10n,
    String locale,
  ) {
    final zone = controller.zones.firstWhere(
      (item) => item.id == session.zoneId,
      orElse: () => controller.zones.first,
    );
    final vehicle = controller.vehicles.firstWhere(
      (item) => item.id == session.vehicleId,
      orElse: () => controller.vehicles.first,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
        leading: const _ParkingBadge(ev: false),
        title: Text(
          zone.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          '${DateFormat('d MMM · HH:mm', locale).format(session.startAt)} · ${vehicle.plate}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _money(session.pricing.total, session.pricing.currencyCode),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              session.status == ParkingSessionStatus.active
                  ? l10n.activeSession
                  : l10n.ended,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        onTap: () => controller.setSelectedSession(session.id),
      ),
    );
  }

  Widget _recentSessionRow(
    SmartParkingSession session,
    SmartParkingController controller,
    AppLocalizations l10n,
    String locale,
  ) {
    final zone = controller.zones.firstWhere(
      (item) => item.id == session.zoneId,
      orElse: () => controller.zones.first,
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.history_rounded),
      title: Text(zone.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(DateFormat.yMMMd(locale).format(session.startAt)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => controller.setSelectedSession(session.id),
    );
  }

  Widget _activeSessionCard(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) {
    final active = controller.sessions.firstWhere(
      (session) => session.status == ParkingSessionStatus.active,
    );
    return Card(
      color: AppTheme.primaryDark,
      child: ListTile(
        leading: const Icon(Icons.timer_rounded, color: Colors.white),
        title: Text(
          l10n.activeSession,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(
          DateFormat('HH:mm').format(active.endAt),
          style: const TextStyle(color: Colors.white70),
        ),
        trailing: TextButton(
          onPressed: () => controller.setSelectedSession(active.id),
          child: Text(
            l10n.receipt,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _locationStatus(AppLocalizations l10n) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppTheme.warningColor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: AppTheme.warningColor.withValues(alpha: 0.35)),
    ),
    child: Row(
      children: [
        const Icon(Icons.gps_not_fixed_rounded, color: AppTheme.warningColor),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _gpsLocked ? l10n.locationLocked : l10n.locationUncertain,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(l10n.locationDisclaimer),
            ],
          ),
        ),
        const Icon(Icons.help_outline_rounded),
      ],
    ),
  );

  Widget _demoNotice(AppLocalizations l10n) => const SizedBox.shrink();

  Widget _zonePill(ParkingZone zone) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(
      color: AppTheme.primaryDark,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        const Icon(Icons.local_parking_rounded, color: Colors.white),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${zone.code} · ${zone.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          tooltip: AppLocalizations.of(context).zoneInformation,
          visualDensity: VisualDensity.compact,
          onPressed: () => context.read<SmartParkingController>().open(
            SmartParkingOverlay.zoneInfo,
          ),
          icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
        ),
      ],
    ),
  );

  Widget _emptyZones(AppLocalizations l10n, VoidCallback onSearch) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Column(
      children: [
        const Icon(
          Icons.location_searching_rounded,
          size: 35,
          color: AppTheme.textSecondary,
        ),
        const SizedBox(height: 7),
        Text(
          l10n.noMatchingZones,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        TextButton.icon(
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded),
          label: Text(l10n.search),
        ),
      ],
    ),
  );

  Future<void> _startSession(
    SmartParkingController controller,
    AppLocalizations l10n,
  ) async {
    final success = await controller.startSession();
    final paymentUrl = controller.takePendingPaymentUrl();
    if (success && paymentUrl != null && mounted) {
      final navigator = Navigator.of(context);
      await navigator.push<void>(
        MaterialPageRoute(
          builder: (_) => PaymentWebviewScreen(url: paymentUrl),
        ),
      );
      if (mounted) await controller.load();
      return;
    }
    if (!success && mounted) {
      final error = controller.errorMessage ?? '';
      _showMessage(
        error.contains('Duration')
            ? l10n.tariffLimitReached
            : error.contains('vehicle')
            ? l10n.noVehicleSelected
            : l10n.operationFailed,
      );
    }
  }

  Future<void> _stopSession(
    SmartParkingController controller,
    String id,
    AppLocalizations l10n,
  ) async {
    final success = await controller.stopSession(id);
    if (success && mounted) _showMessage(l10n.sessionStopped);
  }

  Future<void> _extendSession(
    SmartParkingController controller,
    String id,
    AppLocalizations l10n,
  ) async {
    final success = await controller.extendSession(id, 15);
    if (mounted) {
      _showMessage(success ? l10n.savedSuccessfully : l10n.tariffLimitReached);
    }
  }

  Future<void> _removeVehicle(
    SmartParkingController controller,
    String id,
  ) async {
    final success = await controller.removeVehicle(id);
    if (success && mounted) {
      setState(() {
        _editingVehicle = null;
        _deleteVehicleId = null;
      });
      controller.open(SmartParkingOverlay.vehicles);
    } else if (mounted) {
      final error = controller.errorMessage ?? '';
      _showMessage(
        error.contains('At least one vehicle')
            ? AppLocalizations.of(context).vehicleMinimumRequired
            : AppLocalizations.of(context).operationFailed,
      );
    }
  }

  void _openVehicleForm([SmartVehicle? vehicle]) {
    setState(() {
      _editingVehicle = vehicle;
      _deleteVehicleId = null;
      _countryCode = vehicle?.country ?? 'DE';
      _plateController.text = vehicle?.plate ?? '';
      _regionController.text = vehicle?.region ?? '';
      _nicknameController.text = vehicle?.nickname ?? '';
      _expressPay = vehicle?.expressPayEnabled ?? false;
      _rental = vehicle?.isRental ?? false;
      _electric = vehicle?.isEv ?? false;
    });
    context.read<SmartParkingController>().open(
      SmartParkingOverlay.vehicleForm,
    );
  }

  Future<void> _saveVehicle(SmartParkingController controller) async {
    if (!(_vehicleFormKey.currentState?.validate() ?? false)) return;
    final previous = _editingVehicle;
    final vehicle = SmartVehicle(
      id: previous?.id ?? 'vehicle-${DateTime.now().microsecondsSinceEpoch}',
      country: _countryCode,
      plate: _plateController.text.trim(),
      region: _regionController.text.trim(),
      nickname: _nicknameController.text.trim(),
      isRental: _rental,
      isEv: _electric,
      expressPayEnabled: _expressPay,
      isDefault: previous?.isDefault ?? controller.vehicles.isEmpty,
    );
    final success = await controller.saveVehicle(vehicle);
    if (mounted && !success) {
      final error = controller.errorMessage ?? '';
      _showMessage(
        error.contains('already exists')
            ? AppLocalizations.of(context).vehicleAlreadyExists
            : AppLocalizations.of(context).operationFailed,
      );
    }
  }

  double _estimatedTotal(ParkingZone zone, int minutes) {
    final billable = (minutes - zone.tariffRules.freeMinutes)
        .clamp(0, minutes)
        .toDouble();
    final fare = zone.tariffRules.holidayFree
        ? 0.0
        : zone.tariffRules.hourlyRate * billable / 60;
    return fare + (fare == 0 ? 0 : 0.25);
  }

  String _money(double value, String currency) => NumberFormat.currency(
    locale: Localizations.localeOf(context).toLanguageTag(),
    name: currency,
    decimalDigits: currency == 'EUR' ? 2 : 0,
  ).format(value);

  String _durationLabel(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    final l10n = AppLocalizations.of(context);
    if (hours == 0) return '$remainder ${l10n.minuteAbbrev}';
    return remainder == 0
        ? '$hours ${l10n.hourAbbrev}'
        : '$hours ${l10n.hourAbbrev} $remainder ${l10n.minuteAbbrev}';
  }

  String _spacedCode(String code) => code
      .replaceAllMapped(RegExp(r'.{1,3}'), (match) => '${match[0]} ')
      .trim();

  SmartParkingAccount _accountCopy(
    SmartParkingAccount source, {
    String? name,
    String? email,
    String? address,
    String? phone,
  }) => SmartParkingAccount(
    name: name ?? source.name,
    email: email ?? source.email,
    address: address ?? source.address,
    phone: phone ?? source.phone,
    emailVerified: source.emailVerified,
    credits: source.credits,
    promotions: source.promotions,
    currencyCode: source.currencyCode,
    preferredProfile: source.preferredProfile,
    preferredPaymentRail: source.preferredPaymentRail,
  );

  String _paymentScopeLabel(PaymentScope scope, AppLocalizations l10n) =>
      switch (scope) {
        PaymentScope.private => l10n.privateProfile,
        PaymentScope.business => l10n.businessProfile,
        PaymentScope.both => '${l10n.privateProfile} · ${l10n.businessProfile}',
      };

  String _railLabel(PaymentRail rail, AppLocalizations l10n) => switch (rail) {
    PaymentRail.wallet => l10n.walletTab,
    PaymentRail.pesapal => 'PesaPal',
    PaymentRail.card => l10n.creditOrDebitCard,
    PaymentRail.applePay => l10n.applePay,
    PaymentRail.klarna => l10n.klarna,
    PaymentRail.directDebit => l10n.directDebit,
    PaymentRail.paypal => l10n.paypal,
  };

  String _paymentMethodLabel(SmartPaymentMethod method, AppLocalizations l10n) {
    if (method.rail == PaymentRail.card &&
        (method.label.contains('4242') || method.label.contains('••'))) {
      return '${l10n.creditOrDebitCard} •••• 4242';
    }
    if (method.rail == PaymentRail.wallet) return l10n.walletTab;
    if (method.rail == PaymentRail.directDebit) return l10n.directDebit;
    return _railLabel(method.rail, l10n);
  }

  String _localizedError(String error, AppLocalizations l10n) {
    if (error.contains('Duration')) return l10n.tariffLimitReached;
    if (error.contains('vehicle')) return l10n.noVehicleSelected;
    if (error.contains('already exists')) return l10n.vehicleAlreadyExists;
    return l10n.operationFailed;
  }

  IconData _paymentIcon(PaymentRail rail) => switch (rail) {
    PaymentRail.wallet => Icons.account_balance_wallet_outlined,
    PaymentRail.pesapal => Icons.payment_rounded,
    PaymentRail.card => Icons.credit_card_rounded,
    PaymentRail.applePay => Icons.phone_iphone_rounded,
    PaymentRail.klarna => Icons.shopping_bag_outlined,
    PaymentRail.directDebit => Icons.account_balance_rounded,
    PaymentRail.paypal => Icons.account_balance_wallet_rounded,
  };

  bool get _vehicleFieldsValid =>
      RegExp(r'^[A-Za-z0-9 -]{4,12}$').hasMatch(_plateController.text.trim()) &&
      _regionController.text.trim().isNotEmpty &&
      _countryCode.length == 2;

  Future<void> _recenter() async {
    final l10n = AppLocalizations.of(context);
    final provider = context.read<ZoneProvider>();
    final status = await provider.locateNearbyZones();
    if (!mounted) return;
    final position = provider.userLocation;
    if (status != LocationAccessStatus.available || position == null) {
      final message = switch (status) {
        LocationAccessStatus.permissionDenied ||
        LocationAccessStatus.permissionDeniedForever =>
          l10n.locationPermissionDenied,
        LocationAccessStatus.servicesDisabled => l10n.locationServicesDisabled,
        LocationAccessStatus.unavailable => l10n.locationFixUnavailable,
        LocationAccessStatus.available => l10n.locationFixUnavailable,
      };
      _showMessage(message);
      setState(() => _gpsLocked = false);
      return;
    }
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(position.latitude, position.longitude),
        15,
      ),
    );
    final smartZones = context.read<SmartParkingController>().zones;
    final nearestMeters = smartZones
        .map(
          (zone) => const geo.Distance().as(
            geo.LengthUnit.Meter,
            geo.LatLng(position.latitude, position.longitude),
            geo.LatLng(zone.centroid.latitude, zone.centroid.longitude),
          ),
        )
        .fold<double>(double.infinity, math.min);
    setState(() {
      _gpsLocked = nearestMeters <= 100;
      _zoom = 15;
    });
  }

  void _showMessage(String text) {
    if (!mounted || text.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Widget _priceRow(String label, String value, {bool strong = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: strong ? AppTheme.primaryDark : AppTheme.textSecondary,
                  fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: AppTheme.primaryDark,
                fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
}

class _MapAction extends StatelessWidget {
  const _MapAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? AppTheme.primaryDark : Colors.white,
    elevation: 6,
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      color: active ? Colors.white : AppTheme.primaryDark,
      icon: Icon(icon),
    ),
  );
}

class _ParkingBadge extends StatelessWidget {
  const _ParkingBadge({required this.ev});

  final bool ev;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: ev
          ? AppTheme.successColor.withValues(alpha: 0.11)
          : AppTheme.primaryColor.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(
      ev ? Icons.bolt_rounded : Icons.local_parking_rounded,
      color: ev ? AppTheme.successColor : AppTheme.primaryColor,
    ),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 7),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryColor.withValues(alpha: 0.12),
      labelStyle: TextStyle(
        color: selected ? AppTheme.primaryDark : AppTheme.textSecondary,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

class _CapabilityTile extends StatelessWidget {
  const _CapabilityTile({
    required this.title,
    required this.helper,
    required this.value,
    required this.icon,
    required this.onChanged,
  });

  final String title;
  final String helper;
  final bool value;
  final IconData icon;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 6),
    child: SwitchListTile(
      value: value,
      onChanged: onChanged,
      secondary: Icon(icon, color: AppTheme.primaryColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(helper),
      activeThumbColor: AppTheme.primaryColor,
    ),
  );
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppTheme.primaryColor),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DrawerRow extends StatelessWidget {
  const _DrawerRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: AppTheme.primaryColor),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(vertical: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.errorColor.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(message, style: const TextStyle(color: AppTheme.errorColor)),
  );
}

class _PanelSkeleton extends StatelessWidget {
  const _PanelSkeleton();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        height: 18,
        width: 170,
        decoration: BoxDecoration(
          color: AppTheme.borderColor,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < 2; i++) ...[
        Container(
          height: 56,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppTheme.borderColor),
          ),
        ),
        const SizedBox(height: 8),
      ],
    ],
  );
}

class _SessionCountdown extends StatefulWidget {
  const _SessionCountdown({required this.endAt, required this.onExpired});

  final DateTime endAt;
  final Future<void> Function() onExpired;

  @override
  State<_SessionCountdown> createState() => _SessionCountdownState();
}

class _SessionCountdownState extends State<_SessionCountdown> {
  Timer? _timer;
  bool _expiryNotified = false;

  int get _secondsRemaining =>
      math.max(0, widget.endAt.difference(DateTime.now()).inSeconds).toInt();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_secondsRemaining == 0) _notifyExpired();
    });
    if (_secondsRemaining == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifyExpired());
    }
  }

  @override
  void didUpdateWidget(covariant _SessionCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endAt != widget.endAt) {
      _expiryNotified = false;
      if (_secondsRemaining == 0) _notifyExpired();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _notifyExpired() {
    if (_expiryNotified || !mounted) return;
    _expiryNotified = true;
    unawaited(widget.onExpired());
  }

  @override
  Widget build(BuildContext context) {
    final seconds = _secondsRemaining;
    final hours = (seconds ~/ 3600).toString().padLeft(2, '0');
    final minutes = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
    final remainingSeconds = (seconds % 60).toString().padLeft(2, '0');
    return Text(
      '$hours:$minutes:$remainingSeconds',
      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
        color: AppTheme.primaryDark,
        fontWeight: FontWeight.w900,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
