import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:parking_officer_app/features/parking/providers/zone_provider.dart';
import 'package:parking_officer_app/features/parking/models/zone_model.dart';
import 'package:parking_officer_app/features/parking/screens/scanner_screen.dart';
import 'package:parking_officer_app/features/violations/screens/violation_form_screen.dart';
import 'package:parking_officer_app/features/parking/screens/session_detail_screen.dart';
import 'package:parking_officer_app/features/parking/screens/non_app_user_session_screen.dart';
import 'package:parking_officer_app/core/app_theme.dart';
import 'package:parking_officer_app/core/localizations.dart';

class ZoneDetailScreen extends StatefulWidget {
  final Zone zone;
  const ZoneDetailScreen({super.key, required this.zone});

  @override
  State<ZoneDetailScreen> createState() => _ZoneDetailScreenState();
}

class _ZoneDetailScreenState extends State<ZoneDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ZoneProvider>().selectZone(widget.zone.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.zone.name)),
      body: Consumer<ZoneProvider>(
        builder: (context, zoneProvider, _) {
          if (zoneProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          final zone = zoneProvider.selectedZone ?? widget.zone;
          final sessions = zoneProvider.activeSessions;

          return RefreshIndicator(
            onRefresh: () => zoneProvider.selectZone(zone.id),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _buildMap(zone)),
                SliverToBoxAdapter(child: _buildZoneSummary(zone)),
                SliverToBoxAdapter(child: _buildSlotBoard(zone)),
                SliverToBoxAdapter(child: _buildActions(context, zone)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      '${l10n.activeSessions} (${sessions.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                if (sessions.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text(l10n.noActiveSessionsInZone)),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final session = sessions[index];
                      return Card(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFEAF1F5),
                            child: Icon(
                              Icons.directions_car_rounded,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          title: Text(
                            session.vehiclePlate,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text('Slot: ${session.slotCode ?? 'N/A'}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => SessionDetailScreen(
                                  session: session,
                                  zoneId: zone.id,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }, childCount: sessions.length),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMap(Zone zone) {
    if (zone.latitude == 0 && zone.longitude == 0) {
      return const SizedBox.shrink();
    }
    final center = LatLng(zone.latitude, zone.longitude);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 148,
          child: GoogleMap(
            initialCameraPosition: CameraPosition(target: center, zoom: 16),
            circles: {
              Circle(
                circleId: const CircleId('zone-boundary'),
                center: center,
                radius: zone.radiusMeters,
                fillColor: AppTheme.primaryColor.withValues(alpha: 0.14),
                strokeColor: AppTheme.primaryColor.withValues(alpha: 0.75),
                strokeWidth: 2,
              ),
            },
            markers: {
              Marker(
                markerId: const MarkerId('zone-center'),
                position: center,
                infoWindow: InfoWindow(title: zone.name, snippet: zone.code),
              ),
            },
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
          ),
        ),
      ),
    );
  }

  Widget _buildSlotBoard(Zone zone) {
    if (zone.slots.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.parkingSpaces,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              Text(
                l10n.slotOccupancy(zone.availableSlots, zone.occupiedSlots),
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.maxWidth / 94)
                  .floor()
                  .clamp(2, 4)
                  .toInt();
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 9,
                  mainAxisSpacing: 9,
                  childAspectRatio: 1.12,
                ),
                itemCount: zone.slots.length,
                itemBuilder: (context, index) {
                  final slot = zone.slots[index];
                  final status = slot.status.toLowerCase();
                  final color = switch (status) {
                    'available' => AppTheme.successColor,
                    'reserved' => Colors.orange.shade700,
                    'disabled' => Colors.grey.shade600,
                    _ => AppTheme.primaryColor,
                  };
                  final icon = switch (slot.type.toLowerCase()) {
                    'electric' => Icons.bolt_rounded,
                    'disabled' => Icons.accessible_rounded,
                    _ => Icons.local_parking_rounded,
                  };
                  return Tooltip(
                    message: l10n.parkingSlotType(slot.type),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: color.withValues(alpha: 0.32),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(icon, size: 18, color: color),
                              const Spacer(),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            slot.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            l10n.slotState(status),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: color,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildZoneSummary(Zone zone) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      color: AppTheme.primaryColor.withValues(alpha: 0.05),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(label: l10n.total, value: '${zone.totalSlots}'),
          _StatItem(
            label: l10n.occupied,
            value: '${zone.occupiedSlots}',
            color: Colors.blue,
          ),
          _StatItem(
            label: l10n.available,
            value: '${zone.availableSlots}',
            color: AppTheme.successColor,
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context, Zone zone) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // First row: Scan QR and Search Plate
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ScannerScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l10n.scanQr),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final plate = await _showSearchDialog(context);
                    if (plate != null && context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ViolationFormScreen(
                            vehiclePlate: plate,
                            zoneId: zone.id,
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.search),
                  label: Text(l10n.searchPlate),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.black,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Second row: Create Non-App User Session
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      NonAppUserSessionScreen(zoneId: zone.id),
                ),
              );
            },
            icon: const Icon(Icons.person_add),
            label: Text(l10n.createGuestSession),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<String?> _showSearchDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    String? plate;
    TextEditingController plateController = TextEditingController();

    return showDialog<String?>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.searchVehiclePlate),
          content: TextField(
            controller: plateController,
            decoration: InputDecoration(
              hintText: l10n.enterVehiclePlate,
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.characters,
            onChanged: (value) {
              plate = value.toUpperCase();
            },
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
            ElevatedButton(
              child: const Text('Search'),
              onPressed: () {
                Navigator.of(dialogContext).pop(plate);
              },
            ),
          ],
        );
      },
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _StatItem({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}
