import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/currency_formatter.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/core/widgets/duration_knob.dart';
import 'package:parking_user_app/core/location_service.dart';
import 'package:parking_user_app/features/auth/providers/auth_provider.dart';
import 'package:parking_user_app/features/auth/models/vehicle_model.dart';
import 'package:parking_user_app/features/auth/providers/vehicle_provider.dart';
import 'package:parking_user_app/features/auth/screens/profile_screen.dart';
import 'package:parking_user_app/features/notifications/providers/notification_provider.dart';
import 'package:parking_user_app/features/notifications/screens/notification_screen.dart';
import 'package:parking_user_app/features/parking/models/zone_model.dart';
import 'package:parking_user_app/features/parking/models/parking_session_model.dart';
import 'package:parking_user_app/features/parking/models/reservation_model.dart';
import 'package:parking_user_app/features/parking/providers/parking_session_provider.dart';
import 'package:parking_user_app/features/parking/providers/reservation_provider.dart';
import 'package:parking_user_app/features/parking/providers/zone_provider.dart';
import 'package:parking_user_app/features/parking/screens/session_detail_screen.dart';
import 'package:parking_user_app/features/parking/screens/zone_detail_screen.dart';
import 'package:parking_user_app/features/payments/providers/wallet_provider.dart';
import 'package:parking_user_app/features/payments/screens/wallet_screen.dart';
import 'package:parking_user_app/features/rewards/screens/rewards_screen.dart';
import 'package:parking_user_app/features/support/screens/support_screen.dart';
import 'package:parking_user_app/features/smart_parking/screens/smart_parking_screen.dart';
import 'package:provider/provider.dart';

class AppShellScreen extends StatefulWidget {
  const AppShellScreen({super.key});

  @override
  State<AppShellScreen> createState() => _AppShellScreenState();
}

class _AppShellScreenState extends State<AppShellScreen> {
  int _selectedIndex = 0;
  bool _smartParkingMode = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ZoneProvider>().fetchZones();
      context.read<ParkingSessionProvider>().fetchSessions();
      context.read<ReservationProvider>().fetchReservations();
      context.read<VehicleProvider>().fetchVehicles();
      context.read<NotificationProvider>().fetchAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = context.watch<NotificationProvider>().unreadCount;
    final l10n = AppLocalizations.of(context);
    final user = context.watch<AuthProvider>().user;
    final pages = <Widget>[
      _smartParkingMode
          ? SmartParkingScreen(
              displayName: user?.fullName,
              email: user?.email,
              phone: user?.phone,
              onOpenStandardParking: () =>
                  setState(() => _smartParkingMode = false),
            )
          : _ExploreTab(
              onStartParking: _startParking,
              onLocate: _locateNearbyZones,
              onOpenProfile: () => setState(() => _selectedIndex = 4),
              onOpenSmartParking: () =>
                  setState(() => _smartParkingMode = true),
            ),
      const _SessionsTab(),
      _ReservationsTab(
        onCreate: _createReservation,
        onStartReservation: _startReservation,
      ),
      const WalletScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: Icon(
              _smartParkingMode
                  ? Icons.electric_car_outlined
                  : Icons.local_parking_outlined,
            ),
            selectedIcon: Icon(
              _smartParkingMode
                  ? Icons.electric_car_rounded
                  : Icons.local_parking_rounded,
            ),
            label: _smartParkingMode ? l10n.smartParkingTab : l10n.explore,
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer_rounded),
            label: l10n.sessionsTab,
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available_rounded),
            label: l10n.reserveTab,
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded),
            label: l10n.walletTab,
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.person_outline_rounded),
            ),
            selectedIcon: const Icon(Icons.person_rounded),
            label: l10n.profile,
          ),
        ],
      ),
    );
  }

  Future<void> _startParking(
    Zone zone, {
    String? slotId,
    double? hourlyRate,
  }) async {
    final l10n = AppLocalizations.of(context);
    final vehicles = context.read<VehicleProvider>().vehicles;
    if (vehicles.isEmpty) {
      _showMessage(l10n.vehicleRequiredToStart);
      return;
    }
    final selection = await showDialog<_SessionSelection>(
      context: context,
      builder: (context) => _SessionDialog(
        zone: zone,
        vehicles: vehicles,
        selectedSlotId: slotId,
        hourlyRate: hourlyRate ?? zone.hourlyRate,
        onManageVehicles: () => setState(() => _selectedIndex = 4),
      ),
    );
    if (selection == null || !mounted) return;
    final location = await LocationService().getCurrentPosition(
      requestPermissionIfNeeded: true,
    );
    if (!mounted) return;
    final position = location.position;
    if (!location.isAvailable || position == null) {
      _showLocationIssue(location.status);
      return;
    }
    final sessionProvider = context.read<ParkingSessionProvider>();
    final startedSession = await sessionProvider.startSession(
      vehicleId: selection.vehicleId,
      zoneId: zone.id,
      slotId: selection.slotId,
      durationMinutes: selection.durationMinutes,
      latitude: position.latitude,
      longitude: position.longitude,
    );
    if (!mounted) return;
    if (startedSession == null) {
      _showMessage(sessionProvider.errorMessage ?? l10n.couldNotStartSession);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParkingSessionDetailScreen(session: startedSession),
      ),
    );
  }

  Future<void> _startReservation(String reservationId) async {
    final l10n = AppLocalizations.of(context);
    final location = await LocationService().getCurrentPosition(
      requestPermissionIfNeeded: true,
    );
    if (!mounted) return;
    final position = location.position;
    if (!location.isAvailable || position == null) {
      _showLocationIssue(location.status);
      return;
    }

    final provider = context.read<ReservationProvider>();
    final startedSession = await provider.startReservation(
      reservationId,
      latitude: position.latitude,
      longitude: position.longitude,
    );
    if (!mounted) return;
    if (startedSession == null) {
      _showMessage(
        context.read<ReservationProvider>().errorMessage ??
            l10n.couldNotStartParking,
      );
      return;
    }
    await context.read<ParkingSessionProvider>().fetchSessions();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParkingSessionDetailScreen(session: startedSession),
      ),
    );
  }

  Future<void> _locateNearbyZones() async {
    final status = await context.read<ZoneProvider>().locateNearbyZones();
    if (mounted && status != LocationAccessStatus.available) {
      _showLocationIssue(status);
    }
  }

  Future<void> _createReservation() async {
    final l10n = AppLocalizations.of(context);
    final zones = context
        .read<ZoneProvider>()
        .zones
        .where((zone) => zone.isReservable)
        .toList(growable: false);
    final vehicles = context.read<VehicleProvider>().vehicles;
    if (vehicles.isEmpty) {
      _showMessage(l10n.vehicleRequiredToReserve);
      return;
    }
    if (zones.isEmpty) {
      _showMessage(l10n.reservationUnavailable);
      return;
    }
    final selection = await showDialog<_ReservationSelection>(
      context: context,
      builder: (context) =>
          _ReservationDialog(zones: zones, vehicles: vehicles),
    );
    if (selection == null || !mounted) return;
    final reservation = await context
        .read<ReservationProvider>()
        .createReservation(
          vehicleId: selection.vehicleId,
          zoneId: selection.zoneId,
          reservedFrom: selection.reservedFrom,
          reservedUntil: selection.reservedFrom.add(
            Duration(minutes: selection.durationMinutes),
          ),
          confirmImmediately: true,
          paymentMethod: 'wallet',
        );
    if (!mounted) return;
    if (reservation == null) {
      _showMessage(l10n.couldNotCreateReservation);
      return;
    }
    final confirmed = reservation.status == 'confirmed';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          confirmed ? Icons.check_circle_rounded : Icons.event_note_rounded,
          color: confirmed ? AppTheme.successColor : AppTheme.primaryColor,
          size: 42,
        ),
        title: Text(
          confirmed ? l10n.reservationConfirmed : l10n.reservationPending,
          textAlign: TextAlign.center,
        ),
        content: Text(
          '${reservation.zoneName}\n'
          '${DateFormat('EEE, d MMM · h:mm a', Localizations.localeOf(context).toLanguageTag()).format(reservation.startTime.toLocal())}\n'
          '${formatZoneCurrency(context, amount: reservation.cost, currencyCode: reservation.currencyCode, currencySymbol: reservation.currencySymbol)}\n\n'
          '${confirmed ? l10n.reservationConfirmationSent : l10n.reservationWaitMessage}',
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.done),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showLocationIssue(LocationAccessStatus status) {
    final l10n = AppLocalizations.of(context);
    late final String message;
    String? actionLabel;
    VoidCallback? openSettings;
    switch (status) {
      case LocationAccessStatus.available:
        return;
      case LocationAccessStatus.servicesDisabled:
        message = l10n.locationServicesDisabled;
        actionLabel = l10n.locationSettings;
        openSettings = () => unawaited(Geolocator.openLocationSettings());
      case LocationAccessStatus.permissionDenied:
        message = l10n.locationPermissionDenied;
        actionLabel = l10n.appSettings;
        openSettings = () => unawaited(Geolocator.openAppSettings());
      case LocationAccessStatus.permissionDeniedForever:
        message = l10n.locationPermissionDenied;
        actionLabel = l10n.appSettings;
        openSettings = () => unawaited(Geolocator.openAppSettings());
      case LocationAccessStatus.unavailable:
        message = l10n.locationFixUnavailable;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: actionLabel == null || openSettings == null
            ? null
            : SnackBarAction(label: actionLabel, onPressed: openSettings),
      ),
    );
  }
}

enum _ExploreView { map, list }

bool _hasCoordinates(Zone zone) =>
    zone.latitude.abs() <= 90 &&
    zone.longitude.abs() <= 180 &&
    (zone.latitude != 0 || zone.longitude != 0);

class _ExploreTab extends StatefulWidget {
  const _ExploreTab({
    required this.onStartParking,
    required this.onLocate,
    required this.onOpenProfile,
    required this.onOpenSmartParking,
  });

  final Future<void> Function(Zone zone, {String? slotId, double? hourlyRate})
  onStartParking;
  final Future<void> Function() onLocate;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSmartParking;

  @override
  State<_ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<_ExploreTab> {
  _ExploreView _view = _ExploreView.map;
  bool _isLocating = false;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  LatLng? _mapCenter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    context.read<ZoneProvider>().clearSearch();
    _searchController.clear();
    setState(() => _mapCenter = null);
    setState(() => _isLocating = true);
    try {
      await widget.onLocate();
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _searchZones(ZoneProvider provider) async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      provider.clearSearch();
      setState(() => _mapCenter = null);
      return;
    }

    setState(() {
      _isSearching = true;
      _mapCenter = null;
    });
    try {
      final results = await provider.searchZones(query);
      if (!mounted) return;
      setState(() {
        if (results.isNotEmpty && _hasCoordinates(results.first)) {
          _mapCenter = LatLng(results.first.latitude, results.first.longitude);
        }
      });
      if (results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).noZonesMatch(query)),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).searchFailed)),
      );
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _openZoneDetails(Zone zone) async {
    final selection = await Navigator.of(context).push<ZoneStartSelection>(
      MaterialPageRoute(builder: (_) => ZoneDetailScreen(zone: zone)),
    );
    if (selection == null || !mounted) return;
    await widget.onStartParking(
      selection.zone,
      slotId: selection.slotId,
      hourlyRate: selection.hourlyRate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final zones = context.watch<ZoneProvider>();
    final visibleZones = zones.searchResults ?? zones.zones;
    final l10n = AppLocalizations.of(context);
    final user = context.watch<AuthProvider>().user;
    final sessions = context.watch<ParkingSessionProvider>().activeSessions;
    return Scaffold(
      appBar: _view == _ExploreView.map
          ? null
          : AppBar(
              title: Text(l10n.greeting(user?.firstName ?? l10n.userFallback)),
              actions: [
                IconButton(
                  tooltip: l10n.rewardsTitle,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RewardsScreen()),
                  ),
                  icon: const Icon(Icons.stars_rounded),
                ),
                Consumer<NotificationProvider>(
                  builder: (context, notifications, _) => IconButton(
                    tooltip: l10n.notifications,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationScreen(),
                      ),
                    ),
                    icon: Badge(
                      isLabelVisible: notifications.unreadCount > 0,
                      label: Text('${notifications.unreadCount}'),
                      child: const Icon(Icons.notifications_outlined),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.helpAndSupport,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SupportScreen()),
                  ),
                  icon: const Icon(Icons.help_outline_rounded),
                ),
                IconButton(
                  tooltip: l10n.refresh,
                  onPressed: zones.fetchZones,
                  icon: const Icon(Icons.refresh_rounded),
                ),
                IconButton(
                  tooltip: l10n.smartParking,
                  onPressed: widget.onOpenSmartParking,
                  icon: const Icon(Icons.electric_car_rounded),
                ),
              ],
            ),
      extendBodyBehindAppBar: _view == _ExploreView.map,
      body: _view == _ExploreView.map
          ? _buildMapCanvas(
              context,
              zones: zones,
              visibleZones: visibleZones,
              sessions: sessions,
            )
          : RefreshIndicator(
              onRefresh: zones.fetchZones,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  if (sessions.isNotEmpty) ...[
                    _ActiveSessionCard(session: sessions.first),
                    const SizedBox(height: 18),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.findParking,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _isLocating ? null : _locate,
                        icon: _isLocating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location_rounded, size: 18),
                        label: Text(
                          _isLocating ? l10n.locating : l10n.myLocation,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildSearchField(zones, l10n),
                  const SizedBox(height: 12),
                  SegmentedButton<_ExploreView>(
                    segments: [
                      ButtonSegment(
                        value: _ExploreView.map,
                        label: Text(l10n.map),
                        icon: const Icon(Icons.map_outlined),
                      ),
                      ButtonSegment(
                        value: _ExploreView.list,
                        label: Text(l10n.list),
                        icon: const Icon(Icons.view_list_rounded),
                      ),
                    ],
                    selected: {_view},
                    onSelectionChanged: (selection) =>
                        setState(() => _view = selection.first),
                  ),
                  const SizedBox(height: 16),
                  _buildZoneResults(context, zones, visibleZones),
                ],
              ),
            ),
    );
  }

  Widget _buildMapCanvas(
    BuildContext context, {
    required ZoneProvider zones,
    required List<Zone> visibleZones,
    required List<ParkingSession> sessions,
  }) {
    final topInset = MediaQuery.paddingOf(context).top;
    final l10n = AppLocalizations.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        _NearbyParkingMap(
          zones: visibleZones,
          userLocation: zones.userLocation,
          searchCenter: _mapCenter,
          onSelectZone: _openZoneDetails,
          fullScreen: true,
        ),
        Positioned(
          top: topInset + 10,
          left: 16,
          right: 16,
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.primaryDark,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 14,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.local_parking_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildSearchField(zones, AppLocalizations.of(context)),
              ),
              const SizedBox(width: 8),
              Consumer<NotificationProvider>(
                builder: (context, notifications, _) => Material(
                  color: Colors.white,
                  elevation: 8,
                  shadowColor: Colors.black.withValues(alpha: 0.14),
                  shape: const CircleBorder(),
                  child: PopupMenuButton<String>(
                    tooltip: l10n.more,
                    onSelected: (action) {
                      switch (action) {
                        case 'profile':
                          widget.onOpenProfile();
                          break;
                        case 'notifications':
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const NotificationScreen(),
                            ),
                          );
                          break;
                        case 'rewards':
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RewardsScreen(),
                            ),
                          );
                          break;
                        case 'help':
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SupportScreen(),
                            ),
                          );
                          break;
                        case 'refresh':
                          zones.fetchZones();
                          break;
                        case 'smartParking':
                          widget.onOpenSmartParking();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'profile',
                        child: ListTile(
                          leading: const Icon(Icons.person_outline_rounded),
                          title: Text(l10n.account),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'notifications',
                        child: ListTile(
                          leading: const Icon(Icons.notifications_outlined),
                          title: Text(l10n.notifications),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'rewards',
                        child: ListTile(
                          leading: const Icon(Icons.stars_rounded),
                          title: Text(l10n.rewardsTitle),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'help',
                        child: ListTile(
                          leading: const Icon(Icons.help_outline_rounded),
                          title: Text(l10n.helpAndSupport),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'refresh',
                        child: ListTile(
                          leading: const Icon(Icons.refresh_rounded),
                          title: Text(l10n.refresh),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'smartParking',
                        child: ListTile(
                          leading: const Icon(Icons.electric_car_rounded),
                          title: Text(l10n.smartParking),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(11),
                      child: Badge(
                        isLabelVisible: notifications.unreadCount > 0,
                        child: const Icon(
                          Icons.more_horiz_rounded,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 208,
          child: Column(
            children: [
              _MapCircleButton(
                tooltip: l10n.myLocation,
                icon: _isLocating
                    ? Icons.hourglass_top_rounded
                    : Icons.my_location_rounded,
                onPressed: _isLocating ? null : _locate,
              ),
              const SizedBox(height: 10),
              _MapCircleButton(
                tooltip: l10n.refresh,
                icon: Icons.refresh_rounded,
                onPressed: zones.fetchZones,
              ),
            ],
          ),
        ),
        DraggableScrollableSheet(
          initialChildSize: 0.34,
          minChildSize: 0.20,
          maxChildSize: 0.82,
          snap: true,
          snapSizes: const [0.34, 0.82],
          builder: (context, scrollController) => Material(
            color: AppTheme.backgroundColor,
            elevation: 18,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.findParking,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            zones.searchResults == null
                                ? zones.userLocation == null
                                      ? l10n.mapNearbyHint
                                      : l10n.nearestParking
                                : l10n.mapMatchingZones,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${visibleZones.length} ${l10n.parkingZones.toLowerCase()}',
                        style: const TextStyle(
                          color: AppTheme.primaryDark,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (sessions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _ActiveSessionCard(session: sessions.first),
                ],
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        zones.searchResults != null
                            ? l10n.mapSearchResults
                            : zones.userLocation == null
                            ? l10n.mapAvailableParking
                            : l10n.nearestParking,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _view = _ExploreView.list),
                      child: Text(l10n.mapListView),
                    ),
                  ],
                ),
                if (zones.isLoading && visibleZones.isEmpty)
                  const _ZoneLoadingCard()
                else if (zones.errorMessage != null && visibleZones.isEmpty)
                  _EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: l10n.couldNotLoadParkingZones,
                    message: l10n.pullToRetry,
                  )
                else if (visibleZones.isEmpty)
                  _EmptyState(
                    icon: Icons.location_off_outlined,
                    title: l10n.noParkingZones,
                    message: zones.searchResults == null
                        ? l10n.mapNearbyHint
                        : l10n.mapMatchingZones,
                    action: zones.searchResults == null
                        ? null
                        : FilledButton.tonal(
                            onPressed: () {
                              _searchController.clear();
                              zones.clearSearch();
                              setState(() => _mapCenter = null);
                            },
                            child: Text(l10n.mapShowAllZones),
                          ),
                  )
                else
                  ...visibleZones
                      .take(12)
                      .map(
                        (zone) => _ParkingZoneCard(
                          zone: zone,
                          onOpenDetails: () =>
                              unawaited(_openZoneDetails(zone)),
                        ),
                      ),
                if (zones.searchResults == null && zones.userLocation == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      l10n.mapDistanceHint,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(ZoneProvider zones, AppLocalizations l10n) =>
      Material(
        color: Colors.white,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(17),
        child: TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _searchZones(zones),
          decoration: InputDecoration(
            hintText: l10n.searchZonesHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _isSearching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _searchController.text.isNotEmpty
                ? IconButton(
                    tooltip: l10n.clearSearch,
                    onPressed: () {
                      _searchController.clear();
                      zones.clearSearch();
                      setState(() => _mapCenter = null);
                    },
                    icon: const Icon(Icons.close_rounded),
                  )
                : IconButton(
                    tooltip: l10n.searchParking,
                    onPressed: () => _searchZones(zones),
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: const BorderSide(
                color: AppTheme.primaryColor,
                width: 1.5,
              ),
            ),
          ),
        ),
      );

  Widget _buildZoneResults(
    BuildContext context,
    ZoneProvider zones,
    List<Zone> visibleZones,
  ) {
    final l10n = AppLocalizations.of(context);
    if (zones.isLoading && visibleZones.isEmpty) {
      return const _ZoneLoadingCard();
    }
    if (zones.errorMessage != null && visibleZones.isEmpty) {
      return _EmptyState(
        icon: Icons.wifi_off_rounded,
        title: l10n.couldNotLoadParkingZones,
        message: l10n.pullToRetry,
      );
    }
    if (visibleZones.isEmpty) {
      return _EmptyState(
        icon: Icons.location_off_outlined,
        title: l10n.noParkingZonesFound,
        message: l10n.pullToRetry,
      );
    }
    return Column(
      children: visibleZones
          .map(
            (zone) => _ParkingZoneCard(
              zone: zone,
              onOpenDetails: () => unawaited(_openZoneDetails(zone)),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _MapCircleButton extends StatelessWidget {
  const _MapCircleButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 8,
    shadowColor: Colors.black.withValues(alpha: 0.14),
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: AppTheme.primaryDark),
    ),
  );
}

class _NearbyParkingMap extends StatelessWidget {
  const _NearbyParkingMap({
    required this.zones,
    required this.userLocation,
    required this.searchCenter,
    required this.onSelectZone,
    this.fullScreen = false,
  });

  final List<Zone> zones;
  final LatLng? userLocation;
  final LatLng? searchCenter;
  final Future<void> Function(Zone) onSelectZone;
  final bool fullScreen;

  @override
  Widget build(BuildContext context) {
    final mappableZones = zones.where(_hasCoordinates).toList();
    if (mappableZones.isEmpty && userLocation == null) {
      return Container(
        height: fullScreen ? double.infinity : 250,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF1F5), Color(0xFFDCE9EF)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.map_outlined,
                size: 40,
                color: AppTheme.primarySoft,
              ),
              const SizedBox(height: 10),
              Text(
                fullScreen
                    ? AppLocalizations.of(context).zonePinsRequireLocation
                    : AppLocalizations.of(context).mapLocationsUnavailable,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final center =
        searchCenter ??
        userLocation ??
        LatLng(mappableZones.first.latitude, mappableZones.first.longitude);
    final markers = <gmaps.Marker>{
      for (final zone in mappableZones)
        gmaps.Marker(
          markerId: gmaps.MarkerId(zone.id),
          position: gmaps.LatLng(zone.latitude, zone.longitude),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueAzure,
          ),
          infoWindow: gmaps.InfoWindow(
            title: zone.name,
            snippet: zone.distanceKm == null
                ? '${zone.availableSlots} free'
                : '~ ${zone.distanceKm!.toStringAsFixed(1)} km',
          ),
          onTap: () => unawaited(onSelectZone(zone)),
        ),
      if (userLocation != null)
        gmaps.Marker(
          markerId: const gmaps.MarkerId('user-location'),
          position: gmaps.LatLng(
            userLocation!.latitude,
            userLocation!.longitude,
          ),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueBlue,
          ),
          infoWindow: gmaps.InfoWindow(
            title: AppLocalizations.of(context).myLocation,
          ),
        ),
    };

    final map = gmaps.GoogleMap(
      key: ValueKey('${center.latitude},${center.longitude}'),
      initialCameraPosition: gmaps.CameraPosition(
        target: gmaps.LatLng(center.latitude, center.longitude),
        zoom: userLocation == null ? 13 : 14,
      ),
      minMaxZoomPreference: const gmaps.MinMaxZoomPreference(3, 18),
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      circles: {
        for (final zone in mappableZones)
          gmaps.Circle(
            circleId: gmaps.CircleId(zone.id),
            center: gmaps.LatLng(zone.latitude, zone.longitude),
            radius: zone.radiusMeters.toDouble(),
            fillColor: AppTheme.primaryColor.withValues(alpha: 0.18),
            strokeColor: AppTheme.primaryColor.withValues(alpha: 0.8),
            strokeWidth: 2,
          ),
      },
      markers: markers,
    );
    if (fullScreen) return map;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(height: 270, child: map),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppTheme.accentSoft),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _ParkingZoneCard extends StatelessWidget {
  const _ParkingZoneCard({required this.zone, required this.onOpenDetails});

  final Zone zone;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final hasSpaces = zone.availableSlots > 0;
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE5F0F7), Color(0xFFF2F7FA)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: const Icon(
                    Icons.local_parking_rounded,
                    color: AppTheme.primaryColor,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        zone.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        zone.code.isEmpty
                            ? l10n.parkingZones
                            : '${l10n.zoneCode} ${zone.code}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: hasSpaces
                        ? AppTheme.successColor.withValues(alpha: 0.1)
                        : AppTheme.errorColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    hasSpaces
                        ? l10n.freeSpaces(zone.availableSlots)
                        : l10n.full,
                    style: TextStyle(
                      color: hasSpaces
                          ? AppTheme.successColor
                          : AppTheme.errorColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: zone.distanceKm == null
                        ? const Color(0xFFF1F4F6)
                        : const Color(0xFFEAF2F7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.near_me_rounded,
                        size: 17,
                        color: zone.distanceKm == null
                            ? AppTheme.textSecondary
                            : AppTheme.primaryColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        zone.distanceKm == null
                            ? l10n.distanceUnavailable
                            : '~ ${zone.distanceKm!.toStringAsFixed(1)} km',
                        style: TextStyle(
                          color: zone.distanceKm == null
                              ? AppTheme.textSecondary
                              : AppTheme.primaryDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    l10n.totalSpaces(zone.totalSlots),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  zone.hourlyRate > 0
                      ? '${formatZoneCurrency(context, amount: zone.hourlyRate, currencyCode: zone.currencyCode, currencySymbol: zone.currencySymbol)}/hr'
                      : l10n.rateAtCheckout,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onOpenDetails,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(l10n.viewParkingDetails),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionsTab extends StatelessWidget {
  const _SessionsTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ParkingSessionProvider>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sessionsTitle),
        actions: [
          IconButton(
            onPressed: provider.fetchSessions,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: provider.isLoading && provider.sessions.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : provider.sessions.isEmpty
          ? _EmptyState(
              icon: Icons.timer_off_outlined,
              title: l10n.noSessions,
              message: l10n.sessionsEmptyMessage,
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: provider.sessions.length,
              itemBuilder: (context, index) {
                final session = provider.sessions[index];
                return _ParkingSessionCard(session: session);
              },
            ),
    );
  }
}

class _ReservationsTab extends StatelessWidget {
  const _ReservationsTab({
    required this.onCreate,
    required this.onStartReservation,
  });

  final VoidCallback onCreate;
  final Future<void> Function(String reservationId) onStartReservation;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReservationProvider>();
    final zones = context.watch<ZoneProvider>().zones;
    final l10n = AppLocalizations.of(context);
    final canReserve = zones.any((zone) => zone.isReservable);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reservationsTitle),
        actions: [
          IconButton(
            onPressed: provider.fetchReservations,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: canReserve ? onCreate : null,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.reserveParking),
      ),
      body: provider.isLoading && provider.reservations.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
              children: [
                _ReservationsOverview(
                  total: provider.reservations.length,
                  upcoming: provider.reservations
                      .where(
                        (reservation) =>
                            reservation.status == 'confirmed' ||
                            reservation.isPendingPayment,
                      )
                      .length,
                ),
                const SizedBox(height: 18),
                if (zones.isNotEmpty && !canReserve)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      l10n.reservationUnavailable,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                if (provider.reservations.isEmpty)
                  _EmptyReservations(onCreate: onCreate)
                else
                  ...provider.reservations.map(
                    (reservation) => _ReservationCard(
                      reservation: reservation,
                      onPay: () async {
                        final paid = await provider
                            .confirmReservationWithWallet(reservation.id);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              paid
                                  ? l10n.reservationPaidConfirmed
                                  : l10n.couldNotConfirmReservationPayment,
                            ),
                          ),
                        );
                      },
                      onStart: () => onStartReservation(reservation.id),
                      onCancel: () async {
                        final cancelled = await provider.cancelReservation(
                          reservation.id,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              cancelled
                                  ? l10n.reservationCancelled
                                  : l10n.couldNotCancelReservation,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}

class _ReservationsOverview extends StatelessWidget {
  const _ReservationsOverview({required this.total, required this.upcoming});

  final int total;
  final int upcoming;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppTheme.primaryDark, AppTheme.primaryColor],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).yourParkingPlans,
                style: TextStyle(
                  color: AppTheme.accentSoft,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                AppLocalizations.of(context).reserveAheadArriveWithEase,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _HeroMetric(
                    icon: Icons.event_available_rounded,
                    label: AppLocalizations.of(context).upcomingCount(upcoming),
                  ),
                  const SizedBox(width: 8),
                  _HeroMetric(
                    icon: Icons.receipt_long_rounded,
                    label: AppLocalizations.of(context).totalCount(total),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(
          Icons.calendar_month_rounded,
          size: 48,
          color: AppTheme.accentColor,
        ),
      ],
    ),
  );
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.reservation,
    required this.onPay,
    required this.onStart,
    required this.onCancel,
  });

  final ReservationModel reservation;
  final VoidCallback onPay;
  final VoidCallback onStart;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final start = reservation.startTime.toLocal();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 58,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2F7),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Column(
                    children: [
                      Text(
                        DateFormat('MMM', locale).format(start).toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.primaryColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        DateFormat('d', locale).format(start),
                        style: const TextStyle(
                          color: AppTheme.primaryDark,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        DateFormat('EEE', locale).format(start),
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reservation.zoneName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.directions_car_rounded,
                            size: 15,
                            color: AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              reservation.vehiclePlate,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _StatusPill(status: reservation.status),
                    ],
                  ),
                ),
                Text(
                  formatZoneCurrency(
                    context,
                    amount: reservation.cost,
                    currencyCode: reservation.currencyCode,
                    currencySymbol: reservation.currencySymbol,
                  ),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppTheme.primaryDark,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1),
            ),
            Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 18,
                  color: AppTheme.primarySoft,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${DateFormat('h:mm a', locale).format(start)} – '
                    '${DateFormat('h:mm a', locale).format(reservation.endTime.toLocal())}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (reservation.isPendingPayment)
                  FilledButton.tonalIcon(
                    onPressed: onPay,
                    icon: const Icon(Icons.account_balance_wallet_rounded),
                    label: Text(l10n.pay),
                  )
                else if (reservation.status == 'confirmed')
                  FilledButton.icon(
                    onPressed: onStart,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.start),
                  ),
              ],
            ),
            if (reservation.canCancel) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onCancel,
                  child: Text(l10n.cancelReservation),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyReservations extends StatelessWidget {
  const _EmptyReservations({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 24),
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: AppTheme.accentSoft,
            borderRadius: BorderRadius.circular(25),
          ),
          child: const Icon(
            Icons.event_available_rounded,
            size: 36,
            color: AppTheme.primaryColor,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          AppLocalizations.of(context).emptyReservationTitle,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 7),
        Text(
          AppLocalizations.of(context).emptyReservationMessage,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add_rounded),
          label: Text(AppLocalizations.of(context).createReservation),
        ),
      ],
    ),
  );
}

class _SessionSelection {
  const _SessionSelection(this.vehicleId, this.durationMinutes, this.slotId);

  final String vehicleId;
  final int durationMinutes;
  final String? slotId;
}

class _SessionDialog extends StatefulWidget {
  const _SessionDialog({
    required this.zone,
    required this.vehicles,
    required this.hourlyRate,
    required this.onManageVehicles,
    this.selectedSlotId,
  });

  final Zone zone;
  final List<VehicleModel> vehicles;
  final String? selectedSlotId;
  final double hourlyRate;
  final VoidCallback onManageVehicles;

  @override
  State<_SessionDialog> createState() => _SessionDialogState();
}

class _SessionDialogState extends State<_SessionDialog> {
  late String _vehicleId = widget.vehicles.first.id;
  int _durationMinutes = 60;
  int _step = 0;

  int get _maxDurationMinutes => _maximumDurationMinutes(widget.zone);
  VehicleModel get _selectedVehicle =>
      widget.vehicles.firstWhere((vehicle) => vehicle.id == _vehicleId);
  double get _estimatedCost => widget.hourlyRate * _durationMinutes / 60;
  ParkingSlotModel? get _selectedSlot {
    for (final slot in widget.zone.slots) {
      if (slot.id == widget.selectedSlotId) return slot;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _durationMinutes = _durationMinutes.clamp(15, _maxDurationMinutes).toInt();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 460,
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primaryDark, AppTheme.primaryColor],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  if (_step > 0)
                    IconButton(
                      tooltip: AppLocalizations.of(context).back,
                      onPressed: () => setState(() => _step--),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                      ),
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.local_parking_rounded,
                        color: Colors.white,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            AppLocalizations.of(context).chooseVehicle,
                            AppLocalizations.of(context).parkingDuration,
                            AppLocalizations.of(context).reviewParking,
                          ][_step],
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.zone.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: AppLocalizations.of(context).close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: _step == 0
                    ? _buildVehicleStep(context)
                    : _step == 1
                    ? _buildDurationStep(context)
                    : _buildConfirmationStep(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildVehicleStep(BuildContext context) => Column(
    key: const ValueKey('vehicle-step'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        AppLocalizations.of(context).chooseVehiclePrompt,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 5),
      Text(
        AppLocalizations.of(context).vehicleCheckHint,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 15),
      for (final vehicle in widget.vehicles)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Material(
            color: _vehicleId == vehicle.id
                ? AppTheme.primaryColor.withValues(alpha: 0.07)
                : Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _vehicleId = vehicle.id),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _vehicleId == vehicle.id
                        ? AppTheme.primaryColor
                        : AppTheme.borderColor,
                    width: _vehicleId == vehicle.id ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.directions_car_filled_rounded,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vehicle.licensePlate,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${vehicle.make} ${vehicle.model} · ${vehicle.color}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _vehicleId == vehicle.id
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: _vehicleId == vehicle.id
                          ? AppTheme.primaryColor
                          : AppTheme.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 4),
      FilledButton.icon(
        onPressed: () => setState(() => _step = 1),
        icon: const Icon(Icons.arrow_forward_rounded),
        label: Text(AppLocalizations.of(context).chooseParkingTime),
      ),
      Center(
        child: TextButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onManageVehicles();
          },
          icon: const Icon(Icons.add_rounded),
          label: Text(AppLocalizations.of(context).manageVehicles),
        ),
      ),
    ],
  );

  Widget _buildDurationStep(BuildContext context) {
    final endTime = DateTime.now().add(Duration(minutes: _durationMinutes));
    return Column(
      key: const ValueKey('duration-step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ZoneContextChip(zone: widget.zone),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: _DurationSelector(
            durationMinutes: _durationMinutes,
            maxDurationMinutes: _maxDurationMinutes,
            onChanged: (minutes) => setState(() => _durationMinutes = minutes),
          ),
        ),
        const SizedBox(height: 8),
        _SelectionInfoRow(
          icon: Icons.schedule_rounded,
          label: AppLocalizations.of(context).endsAround,
          value: DateFormat(
            'h:mm a',
            Localizations.localeOf(context).toLanguageTag(),
          ).format(endTime),
        ),
        if (widget.selectedSlotId != null) ...[
          const SizedBox(height: 12),
          _SelectionInfoRow(
            icon: Icons.local_parking_rounded,
            label: AppLocalizations.of(context).selectedSpace,
            value:
                _selectedSlot?.code ??
                AppLocalizations.of(context).selectedSpace,
          ),
        ],
        const SizedBox(height: 12),
        _estimateCard(context),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => setState(() => _step = 2),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(AppLocalizations.of(context).reviewParking),
        ),
      ],
    );
  }

  Widget _buildConfirmationStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wallet = context.watch<WalletProvider>();
    final endTime = DateTime.now().add(Duration(minutes: _durationMinutes));
    final currencyMismatch = wallet.currency != widget.zone.currencyCode;
    return Column(
      key: const ValueKey('confirmation-step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.readyToPark,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 5),
        Text(
          l10n.reviewParkingHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        _SelectionInfoRow(
          icon: Icons.directions_car_rounded,
          label: l10n.chooseVehicle,
          value: _selectedVehicle.licensePlate,
        ),
        const SizedBox(height: 8),
        _SelectionInfoRow(
          icon: Icons.place_outlined,
          label: l10n.chooseZone,
          value: widget.zone.name,
        ),
        const SizedBox(height: 8),
        _SelectionInfoRow(
          icon: Icons.schedule_rounded,
          label: l10n.endsAround,
          value:
              '${DateFormat('h:mm a', Localizations.localeOf(context).toLanguageTag()).format(endTime)} · ${_formatSelectedDuration(l10n)}',
        ),
        if (_selectedSlot != null) ...[
          const SizedBox(height: 8),
          _SelectionInfoRow(
            icon: Icons.local_parking_rounded,
            label: l10n.space,
            value: _selectedSlot!.code,
          ),
        ],
        const SizedBox(height: 12),
        _estimateCard(context),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.walletPayment,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      wallet.balance == null
                          ? l10n.balanceCheckedOnStart
                          : l10n.availableBalanceValue(
                              formatZoneCurrency(
                                context,
                                amount: wallet.balance!,
                                currencyCode: wallet.currency,
                                currencySymbol: wallet.currencySymbol,
                              ),
                            ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (currencyMismatch) ...[
          const SizedBox(height: 8),
          Text(
            l10n.walletCurrencyMismatch(
              wallet.currency,
              widget.zone.currencyCode,
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.warningColor,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(
            _SessionSelection(
              _vehicleId,
              _durationMinutes,
              widget.selectedSlotId,
            ),
          ),
          icon: const Icon(Icons.local_parking_rounded),
          label: Text(l10n.start),
        ),
      ],
    );
  }

  Widget _estimateCard(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
    decoration: BoxDecoration(
      color: AppTheme.accentSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(Icons.receipt_long_rounded, color: AppTheme.primaryDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            AppLocalizations.of(context).estimatedTotal,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Text(
          formatZoneCurrency(
            context,
            amount: _estimatedCost,
            currencyCode: widget.zone.currencyCode,
            currencySymbol: widget.zone.currencySymbol,
          ),
          style: const TextStyle(
            color: AppTheme.primaryDark,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );

  String _formatSelectedDuration(AppLocalizations l10n) {
    final hours = _durationMinutes ~/ 60;
    final minutes = _durationMinutes % 60;
    if (hours == 0) return '$minutes ${l10n.minuteAbbrev}';
    if (minutes == 0) return '$hours ${l10n.hourAbbrev}';
    return l10n.durationHoursMinutes(hours, minutes);
  }
}

class _ZoneContextChip extends StatelessWidget {
  const _ZoneContextChip({required this.zone});

  final Zone zone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    decoration: BoxDecoration(
      color: AppTheme.primaryColor.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(Icons.local_parking_rounded, color: AppTheme.primaryColor),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            zone.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (zone.code.isNotEmpty)
          Text(
            zone.code,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
  );
}

class _SelectionInfoRow extends StatelessWidget {
  const _SelectionInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 19, color: AppTheme.primarySoft),
      const SizedBox(width: 9),
      Expanded(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}

class _ParkingSessionCard extends StatelessWidget {
  const _ParkingSessionCard({required this.session});

  final ParkingSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = session.status == 'active';
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _openSession(context, session),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.directions_car_rounded,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.vehiclePlate,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          session.zoneName ??
                              AppLocalizations.of(context).parkingZoneLabel,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  _StatusPill(status: session.status),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    active ? Icons.timer_outlined : Icons.schedule_rounded,
                    size: 18,
                    color: active
                        ? AppTheme.primaryDark
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      active
                          ? l10n.timeRemainingLabel
                          : l10n.endedAt(
                              DateFormat('EEE, d MMM · h:mm a', locale).format(
                                (session.actualEndTime ??
                                        session.plannedEndTime)
                                    .toLocal(),
                              ),
                            ),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  if (active)
                    _LiveCountdown(
                      endTime: session.plannedEndTime,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppTheme.primaryDark,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => _openSession(context, session),
                    icon: Icon(
                      active
                          ? Icons.qr_code_2_rounded
                          : Icons.receipt_long_rounded,
                      size: 17,
                    ),
                    label: Text(active ? l10n.viewPass : l10n.viewDetails),
                  ),
                  if (active)
                    TextButton.icon(
                      onPressed: () async {
                        final ended = await context
                            .read<ParkingSessionProvider>()
                            .endSession(session.id);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ended
                                  ? l10n.sessionEnded
                                  : l10n.couldNotEndSession,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      label: Text(l10n.endSession),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _openSession(BuildContext context, ParkingSession session) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParkingSessionDetailScreen(session: session),
    ),
  );
}

class _ActiveSessionCard extends StatelessWidget {
  const _ActiveSessionCard({required this.session});

  final ParkingSession session;

  @override
  Widget build(BuildContext context) => Card(
    color: AppTheme.primaryDark,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _openSession(context, session),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.local_parking_rounded,
                color: AppTheme.primaryDark,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).parkingActiveStatus,
                    style: TextStyle(
                      color: AppTheme.accentSoft,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    session.vehiclePlate,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    session.zoneName ??
                        AppLocalizations.of(context).parkingZoneLabel,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _LiveCountdown(
                  endTime: session.plannedEndTime,
                  style: const TextStyle(
                    color: AppTheme.accentColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  AppLocalizations.of(context).timeRemainingLabel,
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.qr_code_2_rounded,
                  color: AppTheme.accentColor,
                  size: 24,
                ),
                SizedBox(height: 3),
                Text(
                  AppLocalizations.of(context).passLabel,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _LiveCountdown extends StatefulWidget {
  const _LiveCountdown({required this.endTime, this.style});

  final DateTime endTime;
  final TextStyle? style;

  @override
  State<_LiveCountdown> createState() => _LiveCountdownState();
}

class _LiveCountdownState extends State<_LiveCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.endTime.difference(DateTime.now());
    if (remaining.isNegative) {
      return Text('00:00:00', style: widget.style);
    }
    final hours = remaining.inHours.toString().padLeft(2, '0');
    final minutes = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return Text('$hours:$minutes:$seconds', style: widget.style);
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final active = status == 'active' || status == 'confirmed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (active ? AppTheme.primaryColor : AppTheme.textSecondary)
            .withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
          color: active ? AppTheme.primaryDark : AppTheme.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _DurationSelector extends StatelessWidget {
  const _DurationSelector({
    required this.durationMinutes,
    required this.maxDurationMinutes,
    required this.onChanged,
  });

  final int durationMinutes;
  final int maxDurationMinutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.schedule_rounded, color: AppTheme.primaryDark),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.parkingDuration)),
          ],
        ),
        const SizedBox(height: 8),
        DurationKnob(
          minutes: durationMinutes,
          maxMinutes: maxDurationMinutes,
          minMinutes: 15,
          onChanged: onChanged,
        ),
        Text(
          l10n.durationDialHint(maxDurationMinutes),
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _ReservationSelection {
  const _ReservationSelection(
    this.zoneId,
    this.vehicleId,
    this.reservedFrom,
    this.durationMinutes,
  );

  final String zoneId;
  final String vehicleId;
  final DateTime reservedFrom;
  final int durationMinutes;
}

class _ReservationDialog extends StatefulWidget {
  const _ReservationDialog({required this.zones, required this.vehicles});

  final List<Zone> zones;
  final List<VehicleModel> vehicles;

  @override
  State<_ReservationDialog> createState() => _ReservationDialogState();
}

class _ReservationDialogState extends State<_ReservationDialog> {
  late String _zoneId = widget.zones.first.id;
  late String _vehicleId = widget.vehicles.first.id;
  DateTime _reservedFrom = DateTime.now().add(const Duration(minutes: 15));
  int _durationMinutes = 60;

  Zone get _selectedZone =>
      widget.zones.firstWhere((zone) => zone.id == _zoneId);
  int get _maxDurationMinutes => _maximumDurationMinutes(_selectedZone);

  @override
  void initState() {
    super.initState();
    _durationMinutes = _durationMinutes.clamp(15, _maxDurationMinutes).toInt();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return AlertDialog(
      title: Text(l10n.reserveParking),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _zoneId,
              decoration: InputDecoration(labelText: l10n.chooseZone),
              items: widget.zones
                  .map(
                    (zone) => DropdownMenuItem(
                      value: zone.id,
                      child: Text(zone.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _zoneId = value;
                    _durationMinutes = _durationMinutes
                        .clamp(15, _maxDurationMinutes)
                        .toInt();
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _vehicleId,
              decoration: InputDecoration(labelText: l10n.chooseVehicle),
              items: widget.vehicles
                  .map(
                    (vehicle) => DropdownMenuItem<String>(
                      value: vehicle.id,
                      child: Text(vehicle.licensePlate),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _vehicleId = value);
              },
            ),
            const SizedBox(height: 16),
            _DurationSelector(
              durationMinutes: _durationMinutes,
              maxDurationMinutes: _maxDurationMinutes,
              onChanged: (minutes) =>
                  setState(() => _durationMinutes = minutes),
            ),
            if (_selectedZone.hourlyRate > 0) ...[
              const SizedBox(height: 14),
              _ReservationPriceBreakdown(
                zone: _selectedZone,
                durationMinutes: _durationMinutes,
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _chooseStartTime,
              icon: const Icon(Icons.calendar_month_rounded),
              label: Text(
                DateFormat('EEE, d MMM · h:mm a', locale).format(_reservedFrom),
              ),
            ),
            if (!_reservedFrom.isAfter(DateTime.now()))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.chooseFutureStartTime,
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _reservedFrom.isAfter(DateTime.now())
              ? () => Navigator.of(context).pop(
                  _ReservationSelection(
                    _zoneId,
                    _vehicleId,
                    _reservedFrom,
                    _durationMinutes,
                  ),
                )
              : null,
          child: Text(l10n.create),
        ),
      ],
    );
  }

  Future<void> _chooseStartTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _reservedFrom,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_reservedFrom),
      initialEntryMode: TimePickerEntryMode.dial,
    );
    if (time == null || !mounted) return;
    setState(() {
      _reservedFrom = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }
}

class _ReservationPriceBreakdown extends StatelessWidget {
  const _ReservationPriceBreakdown({
    required this.zone,
    required this.durationMinutes,
  });

  final Zone zone;
  final int durationMinutes;

  @override
  Widget build(BuildContext context) {
    final parking =
        (zone.hourlyRate * durationMinutes / 60 * 100).roundToDouble() / 100;
    final serviceFee = (parking * 0.05 * 100).roundToDouble() / 100;
    final total = parking + serviceFee;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _PriceLine(
            label: AppLocalizations.of(context).parkingLabel,
            amount: parking,
            zone: zone,
          ),
          const SizedBox(height: 7),
          _PriceLine(
            label: AppLocalizations.of(context).serviceFeeRate(5),
            amount: serviceFee,
            zone: zone,
          ),
          const Divider(height: 18),
          _PriceLine(
            label: AppLocalizations.of(context).estimatedTotal,
            amount: total,
            zone: zone,
            isEmphasized: true,
          ),
        ],
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    required this.label,
    required this.amount,
    required this.zone,
    this.isEmphasized = false,
  });

  final String label;
  final double amount;
  final Zone zone;
  final bool isEmphasized;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        label,
        style: TextStyle(
          fontWeight: isEmphasized ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      Text(
        formatZoneCurrency(
          context,
          amount: amount,
          currencyCode: zone.currencyCode,
          currencySymbol: zone.currencySymbol,
        ),
        style: TextStyle(
          color: isEmphasized ? AppTheme.primaryDark : AppTheme.textPrimary,
          fontWeight: isEmphasized ? FontWeight.w900 : FontWeight.w600,
        ),
      ),
    ],
  );
}

int _maximumDurationMinutes(Zone zone) =>
    (zone.maxDurationHours * 60).round().clamp(15, 1440).toInt();

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2F7),
              borderRadius: BorderRadius.circular(25),
            ),
            child: Icon(icon, size: 36, color: AppTheme.primaryColor),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    ),
  );
}

class _ZoneLoadingCard extends StatelessWidget {
  const _ZoneLoadingCard();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: const Column(
      children: [
        _LoadingLine(width: 140, height: 15),
        SizedBox(height: 12),
        _LoadingLine(width: double.infinity, height: 12),
        SizedBox(height: 8),
        _LoadingLine(width: 190, height: 12),
      ],
    ),
  );
}

class _LoadingLine extends StatelessWidget {
  const _LoadingLine({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.borderColor.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}
