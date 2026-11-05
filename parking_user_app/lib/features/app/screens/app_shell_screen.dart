import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:parking_user_app/core/app_theme.dart';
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
import 'package:parking_user_app/features/parking/providers/parking_session_provider.dart';
import 'package:parking_user_app/features/parking/providers/reservation_provider.dart';
import 'package:parking_user_app/features/parking/providers/zone_provider.dart';
import 'package:parking_user_app/features/parking/screens/session_detail_screen.dart';
import 'package:parking_user_app/features/payments/screens/wallet_screen.dart';
import 'package:parking_user_app/features/rewards/screens/rewards_screen.dart';
import 'package:parking_user_app/features/support/screens/support_screen.dart';
import 'package:provider/provider.dart';

class AppShellScreen extends StatefulWidget {
  const AppShellScreen({super.key});

  @override
  State<AppShellScreen> createState() => _AppShellScreenState();
}

class _AppShellScreenState extends State<AppShellScreen> {
  int _selectedIndex = 0;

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
    final pages = <Widget>[
      _ExploreTab(onStartParking: _startParking),
      const _SessionsTab(),
      _ReservationsTab(onCreate: _createReservation),
      const WalletScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.local_parking_outlined),
            selectedIcon: Icon(Icons.local_parking_rounded),
            label: 'Explore',
          ),
          const NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer_rounded),
            label: 'Sessions',
          ),
          const NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available_rounded),
            label: 'Reserve',
          ),
          const NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded),
            label: 'Wallet',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.person_outline_rounded),
            ),
            selectedIcon: const Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Future<void> _startParking(Zone zone) async {
    final vehicles = context.read<VehicleProvider>().vehicles;
    if (vehicles.isEmpty) {
      _showMessage('Add a vehicle to your profile before starting parking.');
      return;
    }
    final selection = await showDialog<_SessionSelection>(
      context: context,
      builder: (context) => _SessionDialog(zone: zone, vehicles: vehicles),
    );
    if (selection == null || !mounted) return;
    final position = await LocationService().getCurrentPosition();
    if (!mounted) return;
    if (position == null) {
      _showMessage('Enable location services to start a parking session.');
      return;
    }
    final success = await context.read<ParkingSessionProvider>().startSession(
      vehicleId: selection.vehicleId,
      zoneId: zone.id,
      durationMinutes: selection.durationMinutes,
      latitude: position.latitude,
      longitude: position.longitude,
    );
    if (mounted) {
      _showMessage(
        success
            ? 'Parking session started.'
            : context.read<ParkingSessionProvider>().errorMessage ??
                  'Could not start your session.',
      );
    }
  }

  Future<void> _createReservation() async {
    final zones = context.read<ZoneProvider>().zones;
    final vehicles = context.read<VehicleProvider>().vehicles;
    if (zones.isEmpty || vehicles.isEmpty) {
      _showMessage('Add a vehicle and load an available parking zone first.');
      return;
    }
    final selection = await showDialog<_ReservationSelection>(
      context: context,
      builder: (context) =>
          _ReservationDialog(zones: zones, vehicles: vehicles),
    );
    if (selection == null || !mounted) return;
    final success = await context.read<ReservationProvider>().createReservation(
      vehicleId: selection.vehicleId,
      zoneId: selection.zoneId,
      reservedFrom: selection.reservedFrom,
      reservedUntil: selection.reservedFrom.add(
        Duration(minutes: selection.durationMinutes),
      ),
      confirmImmediately: true,
      paymentMethod: 'wallet',
    );
    if (mounted) {
      _showMessage(
        success
            ? 'Reservation created.'
            : context.read<ReservationProvider>().errorMessage ??
                  'Could not create your reservation.',
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ExploreTab extends StatelessWidget {
  const _ExploreTab({required this.onStartParking});

  final ValueChanged<Zone> onStartParking;

  @override
  Widget build(BuildContext context) {
    final zones = context.watch<ZoneProvider>();
    final user = context.watch<AuthProvider>().user;
    final sessions = context.watch<ParkingSessionProvider>().activeSessions;
    return Scaffold(
      appBar: AppBar(
        title: Text('Hi, ${user?.firstName ?? 'there'}'),
        actions: [
          IconButton(
            tooltip: 'Rewards',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const RewardsScreen())),
            icon: const Icon(Icons.stars_rounded),
          ),
          Consumer<NotificationProvider>(
            builder: (context, notifications, _) => IconButton(
              tooltip: 'Notifications',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationScreen()),
              ),
              icon: Badge(
                isLabelVisible: notifications.unreadCount > 0,
                label: Text('${notifications.unreadCount}'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Help',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SupportScreen())),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            tooltip: 'Refresh zones',
            onPressed: zones.fetchZones,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: zones.fetchZones,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [AppTheme.primaryDark, AppTheme.primaryColor],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Find parking nearby',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${zones.zones.length} parking zones available',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${sessions.length} active ${sessions.length == 1 ? 'session' : 'sessions'}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            if (sessions.isNotEmpty) ...[
              const SizedBox(height: 16),
              _ActiveSessionCard(session: sessions.first),
            ],
            const SizedBox(height: 20),
            Text('Nearby zones', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (zones.isLoading && zones.zones.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (zones.errorMessage != null && zones.zones.isEmpty)
              _EmptyState(
                icon: Icons.wifi_off_rounded,
                title: 'Could not load parking zones',
                message: zones.errorMessage!,
              )
            else if (zones.zones.isEmpty)
              const _EmptyState(
                icon: Icons.location_off_outlined,
                title: 'No parking zones found',
                message: 'Pull down to retry, or check back later.',
              )
            else
              ...zones.zones.map(
                (zone) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.local_parking_rounded),
                    ),
                    title: Text(zone.name),
                    subtitle: Text(
                      '${zone.availableSlots} spaces available'
                      '${zone.distanceKm == null ? '' : ' · ${zone.distanceKm!.toStringAsFixed(1)} km'}',
                    ),
                    trailing: FilledButton(
                      onPressed: zone.availableSlots > 0
                          ? () => onStartParking(zone)
                          : null,
                      child: const Text('Park'),
                    ),
                  ),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('My parking sessions'),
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
          ? const _EmptyState(
              icon: Icons.timer_off_outlined,
              title: 'No sessions yet',
              message:
                  'Your active and completed parking sessions will appear here.',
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
  const _ReservationsTab({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReservationProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reservations'),
        actions: [
          IconButton(
            onPressed: provider.fetchReservations,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onCreate,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Reserve'),
      ),
      body: provider.isLoading && provider.reservations.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : provider.reservations.isEmpty
          ? const _EmptyState(
              icon: Icons.event_busy_outlined,
              title: 'No reservations',
              message: 'Reserve a parking space in a nearby zone.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: provider.reservations.length,
              itemBuilder: (context, index) {
                final reservation = provider.reservations[index];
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
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.event_available_rounded,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reservation.zoneName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    reservation.vehiclePlate,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            _StatusPill(status: reservation.status),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 18,
                              color: AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${DateFormat('EEE, d MMM · h:mm a').format(reservation.startTime.toLocal())}'
                                ' – ${DateFormat('h:mm a').format(reservation.endTime.toLocal())}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            Text(
                              'UGX ${reservation.cost.toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          children: [
                            if (reservation.status == 'confirmed')
                              TextButton(
                                onPressed: () =>
                                    provider.confirmReservationWithWallet(
                                      reservation.id,
                                    ),
                                child: const Text('Pay with wallet'),
                              ),
                            if (reservation.isPendingPayment)
                              TextButton(
                                onPressed: () async {
                                  final started = await provider
                                      .startReservation(reservation.id);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        started
                                            ? 'Parking started.'
                                            : provider.errorMessage ??
                                                  'Could not start parking.',
                                      ),
                                    ),
                                  );
                                },
                                child: const Text('Start'),
                              ),
                            if (reservation.canCancel)
                              TextButton(
                                onPressed: () =>
                                    provider.cancelReservation(reservation.id),
                                child: const Text('Cancel'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _SessionSelection {
  const _SessionSelection(this.vehicleId, this.durationMinutes);

  final String vehicleId;
  final int durationMinutes;
}

class _SessionDialog extends StatefulWidget {
  const _SessionDialog({required this.zone, required this.vehicles});

  final Zone zone;
  final List<VehicleModel> vehicles;

  @override
  State<_SessionDialog> createState() => _SessionDialogState();
}

class _SessionDialogState extends State<_SessionDialog> {
  late String _vehicleId = widget.vehicles.first.id;
  int _durationMinutes = 60;

  int get _maxDurationMinutes => _maximumDurationMinutes(widget.zone);

  @override
  void initState() {
    super.initState();
    _durationMinutes = _durationMinutes.clamp(1, _maxDurationMinutes).toInt();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Start a parking session'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.zone.name,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _vehicleId,
            decoration: const InputDecoration(
              labelText: 'Vehicle',
              prefixIcon: Icon(Icons.directions_car_rounded),
            ),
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
          const SizedBox(height: 18),
          _DurationSelector(
            durationMinutes: _durationMinutes,
            maxDurationMinutes: _maxDurationMinutes,
            onChanged: (minutes) => setState(() => _durationMinutes = minutes),
          ),
          if (widget.zone.hourlyRate > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Estimated total: UGX ${(widget.zone.hourlyRate * _durationMinutes / 60).toStringAsFixed(0)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(
          context,
        ).pop(_SessionSelection(_vehicleId, _durationMinutes)),
        child: const Text('Continue'),
      ),
    ],
  );
}

class _ParkingSessionCard extends StatelessWidget {
  const _ParkingSessionCard({required this.session});

  final ParkingSession session;

  @override
  Widget build(BuildContext context) {
    final active = session.status == 'active';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ParkingSessionDetailScreen(session: session),
          ),
        ),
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
                          session.zoneName ?? 'Parking zone',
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
                          ? 'Time remaining'
                          : 'Ended ${DateFormat('EEE, d MMM · h:mm a').format((session.actualEndTime ?? session.plannedEndTime).toLocal())}',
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
                  Text(
                    'Tap for session details',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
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
                                  ? 'Session ended.'
                                  : context
                                            .read<ParkingSessionProvider>()
                                            .errorMessage ??
                                        'Could not end session.',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      label: const Text('End'),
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

class _ActiveSessionCard extends StatelessWidget {
  const _ActiveSessionCard({required this.session});

  final ParkingSession session;

  @override
  Widget build(BuildContext context) => Card(
    color: AppTheme.primaryDark,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ParkingSessionDetailScreen(session: session),
        ),
      ),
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
                  const Text(
                    'PARKING ACTIVE',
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
                    session.zoneName ?? 'Parking zone',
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
                    color: AppTheme.primaryColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Text(
                  'remaining',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.schedule_rounded, color: AppTheme.primaryDark),
            const SizedBox(width: 8),
            const Expanded(child: Text('Parking duration')),
          ],
        ),
        const SizedBox(height: 8),
        DurationKnob(
          minutes: durationMinutes,
          maxMinutes: maxDurationMinutes,
          onChanged: onChanged,
        ),
        Text(
          'Turn the dial clockwise to add time. Tap the center to enter '
          'minutes (1–$maxDurationMinutes).',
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
    _durationMinutes = _durationMinutes.clamp(1, _maxDurationMinutes).toInt();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reserve parking'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _zoneId,
            decoration: const InputDecoration(labelText: 'Zone'),
            items: widget.zones
                .map(
                  (zone) =>
                      DropdownMenuItem(value: zone.id, child: Text(zone.name)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _zoneId = value;
                  _durationMinutes = _durationMinutes
                      .clamp(1, _maxDurationMinutes)
                      .toInt();
                });
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _vehicleId,
            decoration: const InputDecoration(labelText: 'Vehicle'),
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
            onChanged: (minutes) => setState(() => _durationMinutes = minutes),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _chooseStartTime,
            icon: const Icon(Icons.calendar_month_rounded),
            label: Text(
              DateFormat('EEE, d MMM · h:mm a').format(_reservedFrom),
            ),
          ),
          if (!_reservedFrom.isAfter(DateTime.now()))
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Choose a future start time.',
                style: TextStyle(color: AppTheme.errorColor),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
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
        child: const Text('Create'),
      ),
    ],
  );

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

int _maximumDurationMinutes(Zone zone) =>
    (zone.maxDurationHours * 60).round().clamp(1, 360).toInt();

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 46, color: AppTheme.textSecondary),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  );
}
