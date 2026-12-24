import 'package:flutter/material.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/currency_formatter.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/features/parking/models/zone_model.dart';
import 'package:parking_user_app/features/parking/services/zone_service.dart';

class ZoneStartSelection {
  const ZoneStartSelection({
    required this.zone,
    required this.hourlyRate,
    this.slotId,
  });

  final Zone zone;
  final double hourlyRate;
  final String? slotId;
}

class ZoneDetailScreen extends StatefulWidget {
  const ZoneDetailScreen({super.key, required this.zone});

  final Zone zone;

  @override
  State<ZoneDetailScreen> createState() => _ZoneDetailScreenState();
}

class _ZoneDetailScreenState extends State<ZoneDetailScreen> {
  final ZoneService _zoneService = ZoneService();
  late Future<Zone> _zoneFuture;
  late Future<ZoneCurrentRate> _rateFuture;
  String? _selectedSlotId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _zoneFuture = _zoneService.getZoneDetail(widget.zone.id);
    _rateFuture = _zoneService.getCurrentRate(widget.zone.id);
  }

  Future<void> _retry() async {
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.parkingZones)),
      body: FutureBuilder<Zone>(
        future: _zoneFuture,
        builder: (context, zoneSnapshot) {
          if (zoneSnapshot.hasError) {
            return _LoadError(message: l10n.zoneLoadFailed, onRetry: _retry);
          }
          if (!zoneSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final zone = zoneSnapshot.data!;
          return FutureBuilder<ZoneCurrentRate>(
            future: _rateFuture,
            builder: (context, rateSnapshot) {
              final rate = rateSnapshot.data;
              return _buildDetails(
                context,
                zone,
                rate,
                isRateLoading:
                    rateSnapshot.connectionState != ConnectionState.done,
                rateError: rateSnapshot.error,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildDetails(
    BuildContext context,
    Zone zone,
    ZoneCurrentRate? rate, {
    required bool isRateLoading,
    required Object? rateError,
  }) {
    final l10n = AppLocalizations.of(context);
    final availableSlots = zone.slots
        .where((slot) => slot.isAvailable && slot.id.isNotEmpty)
        .toList(growable: false);
    if (_selectedSlotId != null &&
        !availableSlots.any((slot) => slot.id == _selectedSlotId)) {
      _selectedSlotId = null;
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              _ZoneHero(zone: zone),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _InfoTile(
                      icon: Icons.local_parking_rounded,
                      label: l10n.spacesAvailable,
                      value: l10n.parkingSpacesValue(
                        zone.availableSlots,
                        zone.totalSlots,
                      ),
                      color: AppTheme.successColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _InfoTile(
                      icon: Icons.schedule_rounded,
                      label: l10n.maxDuration,
                      value: l10n.hoursValue(zone.maxDurationHours),
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _RateCard(
                zone: zone,
                rate: rate,
                isLoading: isRateLoading,
                hasError: rateError != null,
                onRetryRate: () {
                  setState(() {
                    _rateFuture = _zoneService.getCurrentRate(zone.id);
                  });
                },
              ),
              if (zone.description.trim().isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  l10n.aboutThisLocation,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  zone.description,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.chooseParkingSpace,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    l10n.optionalLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.chooseParkingSpaceHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              if (zone.slots.isEmpty)
                const _AutoAssignNotice()
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        _SpaceLegendItem(
                          color: AppTheme.successColor,
                          label: l10n.available,
                        ),
                        _SpaceLegendItem(
                          color: AppTheme.primaryColor,
                          label: l10n.occupied,
                        ),
                        _SpaceLegendItem(
                          color: Colors.orange.shade700,
                          label: l10n.slotReserved,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = (constraints.maxWidth / 108)
                            .floor()
                            .clamp(2, 4)
                            .toInt();
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 1,
                              ),
                          itemCount: zone.slots.length + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return _ParkingSpaceCard(
                                code: l10n.autoAssign,
                                type: l10n.parkingSlotLabel,
                                status: l10n.available,
                                statusColor: AppTheme.primaryColor,
                                icon: Icons.auto_awesome_rounded,
                                selected: _selectedSlotId == null,
                                available: true,
                                onTap: () =>
                                    setState(() => _selectedSlotId = null),
                              );
                            }

                            final slot = zone.slots[index - 1];
                            final status = slot.status.toLowerCase();
                            final isAvailable =
                                slot.isAvailable && slot.id.isNotEmpty;
                            final statusColor = switch (status) {
                              'available' => AppTheme.successColor,
                              'reserved' => Colors.orange.shade700,
                              'occupied' => AppTheme.primaryColor,
                              _ => AppTheme.textSecondary,
                            };
                            final type = slot.type.toLowerCase();
                            final icon =
                                type.contains('electric') || type == 'ev'
                                ? Icons.bolt_rounded
                                : type.contains('accessible') ||
                                      type == 'disabled'
                                ? Icons.accessible_rounded
                                : Icons.local_parking_rounded;
                            return _ParkingSpaceCard(
                              code: slot.code,
                              type: l10n.slotTypeLabel(slot.type),
                              status: switch (status) {
                                'available' => l10n.available,
                                'occupied' => l10n.occupied,
                                'reserved' => l10n.slotReserved,
                                _ => l10n.slotUnavailable,
                              },
                              statusColor: statusColor,
                              icon: icon,
                              selected: _selectedSlotId == slot.id,
                              available: isAvailable,
                              onTap: () =>
                                  setState(() => _selectedSlotId = slot.id),
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                l10n.spaceAvailabilityRechecked,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: zone.availableSlots <= 0 || rate == null
                  ? null
                  : () => Navigator.of(context).pop(
                      ZoneStartSelection(
                        zone: zone,
                        hourlyRate: rate.hourlyRate,
                        slotId: _selectedSlotId,
                      ),
                    ),
              icon: const Icon(Icons.local_parking_rounded),
              label: Text(
                zone.availableSlots <= 0
                    ? 'No spaces available'
                    : rate == null
                    ? 'Loading current price'
                    : AppLocalizations.of(context).start,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ZoneHero extends StatelessWidget {
  const _ZoneHero({required this.zone});

  final Zone zone;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        height: 214,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (zone.imageUrl != null)
              Image.network(
                zone.imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallback(),
              )
            else
              _fallback(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC062C49)],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (zone.code.isNotEmpty)
                    Text(
                      'ZONE ${zone.code}',
                      style: const TextStyle(
                        color: AppTheme.accentSoft,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    zone.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${zone.latitude.toStringAsFixed(5)}, ${zone.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallback() => Container(
    color: AppTheme.primaryDark,
    child: const Center(
      child: Icon(Icons.local_parking_rounded, color: Colors.white24, size: 70),
    ),
  );
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 11),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

class _RateCard extends StatelessWidget {
  const _RateCard({
    required this.zone,
    required this.rate,
    required this.isLoading,
    required this.hasError,
    required this.onRetryRate,
  });

  final Zone zone;
  final ZoneCurrentRate? rate;
  final bool isLoading;
  final bool hasError;
  final VoidCallback onRetryRate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.accentSoft,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.accentColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.payments_outlined,
              color: AppTheme.primaryDark,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).currentHourlyRate,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (isLoading)
                  const SizedBox(
                    height: 21,
                    width: 21,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (hasError || rate == null)
                  TextButton(
                    onPressed: onRetryRate,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text(
                      AppLocalizations.of(context).priceUnavailableRetry,
                    ),
                  )
                else
                  Text(
                    '${formatZoneCurrency(context, amount: rate!.hourlyRate, currencyCode: zone.currencyCode, currencySymbol: zone.currencySymbol)} / ${AppLocalizations.of(context).perHour}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppTheme.primaryDark,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              ],
            ),
          ),
          if (rate?.isDynamic == true)
            Tooltip(
              message: AppLocalizations.of(context).dynamicRateTooltip,
              child: Icon(Icons.bolt_rounded, color: AppTheme.accentColor),
            ),
        ],
      ),
    );
  }
}

class _ParkingSpaceCard extends StatelessWidget {
  const _ParkingSpaceCard({
    required this.code,
    required this.type,
    required this.status,
    required this.statusColor,
    required this.icon,
    required this.selected,
    required this.available,
    required this.onTap,
  });

  final String code;
  final String type;
  final String status;
  final Color statusColor;
  final IconData icon;
  final bool selected;
  final bool available;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = available ? statusColor : AppTheme.textSecondary;
    final background = selected
        ? AppTheme.primaryColor.withValues(alpha: 0.1)
        : available
        ? statusColor.withValues(alpha: 0.055)
        : AppTheme.textSecondary.withValues(alpha: 0.06);
    return Semantics(
      button: available,
      selected: selected,
      label: '$code, $type, $status',
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: available ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? AppTheme.primaryColor
                    : statusColor.withValues(alpha: available ? 0.42 : 0.2),
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: foreground),
                    const Spacer(),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: AppTheme.primaryColor,
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: available
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: foreground,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpaceLegendItem extends StatelessWidget {
  const _SpaceLegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppTheme.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class _AutoAssignNotice extends StatelessWidget {
  const _AutoAssignNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppTheme.surfaceColor,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline_rounded, color: AppTheme.primaryColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(AppLocalizations.of(context).spacesAssignedAutomatically),
        ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 42,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: onRetry,
            child: Text(AppLocalizations.of(context).tryAgain),
          ),
        ],
      ),
    ),
  );
}
