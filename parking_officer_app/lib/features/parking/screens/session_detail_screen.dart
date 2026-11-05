import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:parking_officer_app/features/parking/models/parking_session_model.dart';
import 'package:parking_officer_app/features/violations/screens/violation_form_screen.dart';
import 'package:parking_officer_app/core/app_theme.dart';

class SessionDetailScreen extends StatefulWidget {
  final ParkingSession session;
  final String zoneId;

  const SessionDetailScreen({
    super.key,
    required this.session,
    required this.zoneId,
  });

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.session.status == 'active') {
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
    final now = DateTime.now();
    final isExpired =
        widget.session.status == 'expired' ||
        (widget.session.status == 'active' &&
            widget.session.plannedEndTime.isBefore(now));
    final isActive = widget.session.status == 'active' && !isExpired;
    final remaining = widget.session.plannedEndTime.difference(now);

    return Scaffold(
      appBar: AppBar(title: const Text('Session Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildVehicleHeader(),
            const SizedBox(height: 24),
            _buildInfoCard(context, isActive, isExpired, remaining),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  children: [
                    _buildDetailRow('Zone', widget.session.zoneName ?? 'N/A'),
                    _buildDetailRow('Slot', widget.session.slotCode ?? 'N/A'),
                    _buildDetailRow(
                      'Start Time',
                      DateFormat(
                        'MMM d, h:mm a',
                      ).format(widget.session.startTime.toLocal()),
                    ),
                    _buildDetailRow(
                      'Planned End',
                      DateFormat(
                        'MMM d, h:mm a',
                      ).format(widget.session.plannedEndTime.toLocal()),
                    ),
                    _buildDetailRow(
                      'Duration',
                      '${widget.session.durationMinutes} minutes',
                    ),
                    _buildDetailRow(
                      'Amount Due',
                      'UGX ${widget.session.amountDue.toStringAsFixed(0)}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),

            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ViolationFormScreen(
                      vehiclePlate: widget.session.vehiclePlate,
                      zoneId: widget.zoneId,
                      sessionId: widget.session.id,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text(
                'ISSUE VIOLATION',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          const Text(
            'VEHICLE PLATE',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.session.vehiclePlate,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    bool isActive,
    bool isExpired,
    Duration remaining,
  ) {
    final statusColor = isActive
        ? AppTheme.successColor
        : isExpired
        ? AppTheme.errorColor
        : AppTheme.textSecondary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(
            isExpired
                ? Icons.warning_amber_rounded
                : isActive
                ? Icons.check_circle_outline
                : Icons.history_rounded,
            color: statusColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isActive
                      ? 'ACTIVE SESSION'
                      : isExpired
                      ? 'SESSION EXPIRED'
                      : widget.session.status.toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
                Text(
                  isActive
                      ? '${_formatRemaining(remaining)} remaining'
                      : isExpired
                      ? 'Expired ${DateFormat('h:mm a').format(widget.session.plannedEndTime.toLocal())}'
                      : 'Ended ${DateFormat('h:mm a').format((widget.session.actualEndTime ?? widget.session.plannedEndTime).toLocal())}',
                  style: TextStyle(color: statusColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 14),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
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
