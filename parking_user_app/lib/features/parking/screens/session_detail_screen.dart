import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/currency_formatter.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/core/widgets/duration_knob.dart';
import 'package:parking_user_app/features/parking/models/parking_session_model.dart';
import 'package:parking_user_app/features/parking/providers/parking_session_provider.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

class ParkingSessionDetailScreen extends StatefulWidget {
  const ParkingSessionDetailScreen({super.key, required this.session});

  final ParkingSession session;

  @override
  State<ParkingSessionDetailScreen> createState() =>
      _ParkingSessionDetailScreenState();
}

class _ParkingSessionDetailScreenState
    extends State<ParkingSessionDetailScreen> {
  late ParkingSession _session;
  Timer? _timer;
  bool _isEnding = false;
  bool _isExtending = false;
  bool _isSendingReceipt = false;

  bool get _isActive =>
      _session.status.toLowerCase() == 'active' &&
      _session.plannedEndTime.isAfter(DateTime.now());

  int get _maxExtensionMinutes {
    final plannedMinutes = _session.plannedEndTime
        .difference(_session.startTime)
        .inMinutes;
    return (_session.maxDurationHours * 60 - plannedMinutes)
        .clamp(0, 1440)
        .toInt();
  }

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    if (_session.status.toLowerCase() == 'active') {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final statusColor = _isActive
        ? AppTheme.successColor
        : session.status.toLowerCase() == 'expired'
        ? AppTheme.errorColor
        : AppTheme.textSecondary;

    return Scaffold(
      backgroundColor: AppTheme.primaryDark,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryDark,
        foregroundColor: Colors.white,
        title: Text(l10n.parkingPass),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              _isActive ? l10n.parkingIsActiveTitle : l10n.parkingSessionLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              session.zoneName ?? l10n.parkingZoneLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.parkingPassLabel,
                              style: TextStyle(
                                color: AppTheme.primaryColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                            _StatusBadge(
                              label: _isActive
                                  ? l10n.activeSession
                                  : l10n.ended,
                              color: statusColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: AppTheme.borderColor),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: QrImageView(
                            data: session.qrCodeData?.trim().isNotEmpty == true
                                ? session.qrCodeData!
                                : 'ID: ${session.id}\nVEHICLE: ${session.vehiclePlate}',
                            version: QrVersions.auto,
                            size: 202,
                            backgroundColor: Colors.white,
                            errorCorrectionLevel: QrErrorCorrectLevel.M,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _isActive
                              ? l10n.showPassToOfficer
                              : l10n.inactivePass,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 28,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 24,
                          right: 24,
                          top: 14,
                          child: const _DashedDivider(),
                        ),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: _TicketNotch(),
                        ),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: _TicketNotch(),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                    child: Column(
                      children: [
                        _TicketDetailRow(
                          label: l10n.parkingAmount,
                          value: formatZoneCurrency(
                            context,
                            amount: session.amountDue,
                            currencyCode: session.currencyCode,
                            currencySymbol: session.currencySymbol,
                          ),
                          icon: Icons.payments_outlined,
                        ),
                        _TicketDetailRow(
                          label: l10n.vehicleLabel,
                          value: session.vehiclePlate,
                          icon: Icons.directions_car_rounded,
                        ),
                        _TicketDetailRow(
                          label: l10n.parkingZoneLabel,
                          value: session.zoneName ?? l10n.parkingZoneLabel,
                          icon: Icons.location_on_outlined,
                        ),
                        if ((session.slotCode ?? session.slotNumber) != null)
                          _TicketDetailRow(
                            label: l10n.parkingSlotLabel,
                            value: session.slotCode ?? session.slotNumber!,
                            icon: Icons.local_parking_rounded,
                          ),
                        _TicketDetailRow(
                          label: l10n.started,
                          value: DateFormat(
                            'EEE, d MMM · h:mm a',
                            locale,
                          ).format(session.startTime.toLocal()),
                          icon: Icons.login_rounded,
                        ),
                        _TicketDetailRow(
                          label: _isActive ? l10n.timeRemaining : l10n.ended,
                          value: _isActive
                              ? _formatRemaining(
                                  session.plannedEndTime.difference(
                                    DateTime.now(),
                                  ),
                                )
                              : DateFormat(
                                  'EEE, d MMM · h:mm a',
                                  locale,
                                ).format(
                                  (session.actualEndTime ??
                                          session.plannedEndTime)
                                      .toLocal(),
                                ),
                          icon: Icons.schedule_rounded,
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: session.id));
                if (!context.mounted) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.parkingPassCopied)));
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white70),
              ),
              icon: const Icon(Icons.copy_rounded),
              label: Text(l10n.copyPassId),
            ),
            if (_isActive) ...[
              const SizedBox(height: 10),
              if (_session.canExtend && _maxExtensionMinutes >= 15)
                OutlinedButton.icon(
                  onPressed: _isExtending ? null : _extendSession,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  icon: _isExtending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.more_time_rounded),
                  label: Text(
                    _isExtending ? l10n.extendingParking : l10n.extendParking,
                  ),
                ),
              if (!_session.canExtend)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    l10n.sessionCannotExtendReserved,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              if (_session.canExtend && _maxExtensionMinutes < 15)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    l10n.maximumParkingDurationReached,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _isEnding ? null : _endSession,
                icon: _isEnding
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.stop_circle_outlined),
                label: Text(_isEnding ? l10n.endingSession : l10n.endSession),
              ),
            ] else ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _isSendingReceipt ? null : _emailReceipt,
                icon: _isSendingReceipt
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.email_outlined),
                label: Text(l10n.emailReceipt),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _endSession() async {
    final l10n = AppLocalizations.of(context);
    final shouldEnd = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.endParkingSessionTitle),
        content: Text(l10n.sessionEndConfirmationBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepActive),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.endSession),
          ),
        ],
      ),
    );
    if (shouldEnd != true || !mounted) return;

    setState(() => _isEnding = true);
    final provider = context.read<ParkingSessionProvider>();
    final ended = await provider.endSession(_session.id);
    if (!mounted) return;
    setState(() {
      _isEnding = false;
      for (final session in provider.sessions) {
        if (session.id == _session.id) {
          _session = session;
          break;
        }
      }
    });
    if (!ended) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.couldNotEndSession)));
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.sessionEnded)));
  }

  Future<void> _emailReceipt() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _isSendingReceipt = true);
    final sent = await context.read<ParkingSessionProvider>().emailReceipt(
      _session.id,
      locale: Localizations.localeOf(context).languageCode,
    );
    if (!mounted) return;
    setState(() => _isSendingReceipt = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? l10n.receiptSent
              : context.read<ParkingSessionProvider>().errorMessage ??
                    l10n.operationFailed,
        ),
      ),
    );
  }

  Future<void> _extendSession() async {
    final l10n = AppLocalizations.of(context);
    final durationMinutes = await showDialog<int>(
      context: context,
      builder: (_) => _ExtensionDurationDialog(
        session: _session,
        maxMinutes: _maxExtensionMinutes,
      ),
    );
    if (durationMinutes == null || !mounted) return;

    setState(() => _isExtending = true);
    final provider = context.read<ParkingSessionProvider>();
    final extended = await provider.extendSession(
      sessionId: _session.id,
      durationMinutes: durationMinutes,
    );
    if (!mounted) return;
    setState(() {
      _isExtending = false;
      if (extended != null) _session = extended;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          extended == null ? l10n.sessionExtensionFailed : l10n.sessionExtended,
        ),
      ),
    );
  }

  String _formatRemaining(Duration remaining) {
    if (remaining.isNegative) return '00:00:00';
    final hours = remaining.inHours.toString().padLeft(2, '0');
    final minutes = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.7,
      ),
    ),
  );
}

class _TicketDetailRow extends StatelessWidget {
  const _TicketDetailRow({
    required this.label,
    required this.value,
    required this.icon,
    this.isLast = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool isLast;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
    child: Row(
      children: [
        Icon(icon, size: 19, color: AppTheme.primarySoft),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TicketNotch extends StatelessWidget {
  const _TicketNotch();

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: const BoxDecoration(
      color: AppTheme.primaryDark,
      shape: BoxShape.circle,
    ),
  );
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 1, child: CustomPaint(painter: _DashedLinePainter()));
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.borderColor
      ..strokeWidth = 1.5;
    const dashWidth = 6.0;
    const gapWidth = 4.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dashWidth, 0), paint);
      x += dashWidth + gapWidth;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ExtensionDurationDialog extends StatefulWidget {
  const _ExtensionDurationDialog({
    required this.session,
    required this.maxMinutes,
  });

  final ParkingSession session;
  final int maxMinutes;

  @override
  State<_ExtensionDurationDialog> createState() =>
      _ExtensionDurationDialogState();
}

class _ExtensionDurationDialogState extends State<_ExtensionDurationDialog> {
  late int _minutes = 60.clamp(15, widget.maxMinutes).toInt();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final extensionCost = widget.session.hourlyRate * _minutes / 60;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.extendParking),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.currentSessionEnds(
              DateFormat(
                'EEE, d MMM · h:mm a',
                locale,
              ).format(widget.session.plannedEndTime.toLocal()),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          DurationKnob(
            minutes: _minutes,
            minMinutes: 15,
            maxMinutes: widget.maxMinutes,
            onChanged: (minutes) => setState(() => _minutes = minutes),
          ),
          const SizedBox(height: 8),
          Text(
            widget.session.hourlyRate > 0
                ? l10n.estimatedAdditionalCost(
                    formatZoneCurrency(
                      context,
                      amount: extensionCost,
                      currencyCode: widget.session.currencyCode,
                      currencySymbol: widget.session.currencySymbol,
                    ),
                  )
                : l10n.currentRateUnavailable,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.notNow),
        ),
        FilledButton(
          onPressed: widget.session.hourlyRate > 0
              ? () => Navigator.of(context).pop(_minutes)
              : null,
          child: Text(l10n.extendByMinutes(_minutes)),
        ),
      ],
    );
  }
}
