import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:parking_officer_app/features/enforcement/providers/officer_provider.dart';
import 'package:parking_officer_app/core/app_theme.dart';
import 'package:parking_officer_app/core/localizations.dart';
import 'package:intl/intl.dart';

class ActivityHistoryScreen extends StatefulWidget {
  const ActivityHistoryScreen({super.key});

  @override
  State<ActivityHistoryScreen> createState() => _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends State<ActivityHistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchData();
    });
  }

  void _fetchData() {
    context.read<OfficerProvider>().fetchQRScans();
    context.read<OfficerProvider>().fetchActivityLogs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(l10n.activityLogs),
        bottom: TabBar(
          controller: _tabController,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            letterSpacing: 1.0,
          ),
          tabs: [
            Tab(text: l10n.scans.toUpperCase()),
            Tab(text: l10n.activity.toUpperCase()),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildScansTab(), _buildActivityTab()],
      ),
    );
  }

  Widget _buildScansTab() {
    return Consumer<OfficerProvider>(
      builder: (context, provider, _) {
        final l10n = AppLocalizations.of(context);
        if (provider.isLoadingQRScans && provider.qrScans.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.qrScansError != null && provider.qrScans.isEmpty) {
          return _buildLoadError(
            l10n,
            provider.qrScansError!,
            provider.fetchQRScans,
          );
        }

        if (provider.qrScans.isEmpty) {
          return _buildEmptyState(l10n.noScans, Icons.qr_code_2_rounded);
        }

        return RefreshIndicator(
          onRefresh: () async => provider.fetchQRScans(),
          child: ListView.builder(
            padding: const EdgeInsets.all(24),
            itemCount: provider.qrScans.length,
            itemBuilder: (context, index) {
              final scan = provider.qrScans[index];
              return _buildTimelineItem(
                scan.vehiclePlate,
                scan.zoneName,
                _formatTime(context, scan.createdAt),
                _getStatusIcon(scan.scanStatus),
                _getStatusColor(scan.scanStatus),
                isLast: index == provider.qrScans.length - 1,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildActivityTab() {
    return Consumer<OfficerProvider>(
      builder: (context, provider, _) {
        final l10n = AppLocalizations.of(context);
        if (provider.isLoadingActivityLogs && provider.activityLogs.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.activityLogsError != null &&
            provider.activityLogs.isEmpty) {
          return _buildLoadError(
            l10n,
            provider.activityLogsError!,
            provider.fetchActivityLogs,
          );
        }

        if (provider.activityLogs.isEmpty) {
          return _buildEmptyState(l10n.noActionsLogged, Icons.history_rounded);
        }

        return RefreshIndicator(
          onRefresh: () async => provider.fetchActivityLogs(),
          child: ListView.builder(
            padding: const EdgeInsets.all(24),
            itemCount: provider.activityLogs.length,
            itemBuilder: (context, index) {
              final log = provider.activityLogs[index];
              return _buildTimelineItem(
                _formatAction(log.action),
                _formatDetails(log.details, l10n),
                _formatTime(context, log.createdAt),
                _actionIcon(log.action),
                _actionColor(log.action),
                isLast: index == provider.activityLogs.length - 1,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildTimelineItem(
    String title,
    String subtitle,
    String time,
    IconData icon,
    Color color, {
    bool isLast = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: color.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              if (!isLast)
                Expanded(child: Container(width: 2, color: Colors.grey[200])),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.grey[200]),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 2.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadError(
    AppLocalizations l10n,
    String message,
    Future<void> Function() onRetry,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppTheme.errorColor,
            ),
            const SizedBox(height: 14),
            Text(
              l10n.logsLoadFailed,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => onRetry(),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  String _formatAction(String action) {
    if (action.trim().isEmpty) return AppLocalizations.of(context).activity;
    return action
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  String _formatDetails(String details, AppLocalizations l10n) {
    if (details.isEmpty) return l10n.noAdditionalDetails;
    return details;
  }

  String _formatTime(BuildContext context, DateTime time) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return DateFormat.yMMMd(locale).add_Hm().format(time.toLocal());
  }

  IconData _actionIcon(String action) {
    final normalized = action.toLowerCase();
    if (normalized.contains('scan')) return Icons.qr_code_scanner_rounded;
    if (normalized.contains('violation')) return Icons.gavel_rounded;
    if (normalized.contains('session')) return Icons.directions_car_rounded;
    return Icons.history_rounded;
  }

  Color _actionColor(String action) {
    final normalized = action.toLowerCase();
    if (normalized.contains('violation')) return AppTheme.errorColor;
    if (normalized.contains('session')) return AppTheme.successColor;
    return AppTheme.primaryColor;
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'valid':
        return AppTheme.successColor;
      case 'expired':
        return AppTheme.warningColor;
      case 'invalid':
        return AppTheme.errorColor;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'valid':
        return Icons.verified_rounded;
      case 'expired':
        return Icons.timer_outlined;
      case 'invalid':
        return Icons.gavel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }
}
