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
            return _LoadError(
              message: 'Could not load this parking zone.',
              onRetry: _retry,
            );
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
                      label: 'Spaces available',
                      value: '${zone.availableSlots} of ${zone.totalSlots}',
                      color: AppTheme.successColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _InfoTile(
                      icon: Icons.schedule_rounded,
                      label: 'Maximum stay',
                      value: '${zone.maxDurationHours} hours',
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
                  'About this location',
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
                      'Choose a space',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    'Optional',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pick an available space or let the attendant assign one.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              if (availableSlots.isEmpty)
                const _AutoAssignNotice()
              else
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    ChoiceChip(
                      label: const Text('Auto-assign'),
                      selected: _selectedSlotId == null,
                      onSelected: (_) => setState(() => _selectedSlotId = null),
                    ),
                    for (final slot in availableSlots)
                      ChoiceChip(
                        label: Text(slot.code),
                        selected: _selectedSlotId == slot.id,
                        onSelected: (_) =>
                            setState(() => _selectedSlotId = slot.id),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                'Space availability is checked again when you start parking.',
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
                  'Current hourly rate',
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
                    child: const Text('Price unavailable · Retry'),
                  )
                else
                  Text(
                    '${formatZoneCurrency(context, amount: rate!.hourlyRate, currencyCode: zone.currencyCode, currencySymbol: zone.currencySymbol)} / hour',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppTheme.primaryDark,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              ],
            ),
          ),
          if (rate?.isDynamic == true)
            const Tooltip(
              message: 'Price may change based on demand or time.',
              child: Icon(Icons.bolt_rounded, color: AppTheme.accentColor),
            ),
        ],
      ),
    );
  }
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
    child: const Row(
      children: [
        Icon(Icons.info_outline_rounded, color: AppTheme.primaryColor),
        SizedBox(width: 10),
        Expanded(
          child: Text('Spaces at this location are assigned automatically.'),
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
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
