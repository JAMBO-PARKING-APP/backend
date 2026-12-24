import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/features/notifications/providers/notification_provider.dart';
import 'package:provider/provider.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationProvider>().fetchAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notifications),
        actions: [
          if (provider.unreadCount > 0)
            TextButton(
              onPressed: provider.markAllRead,
              child: Text(l10n.markAllRead),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.fetchAll,
        child: provider.isLoading && provider.notifications.isEmpty
            ? ListView(
                children: [
                  SizedBox(
                    height: 300,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              )
            : provider.errorMessage != null && provider.notifications.isEmpty
            ? ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(l10n.notificationLoadFailed),
                  ),
                ],
              )
            : provider.notifications.isEmpty
            ? ListView(
                children: [
                  SizedBox(
                    height: 300,
                    child: Center(child: Text(l10n.noNotifications)),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: provider.notifications.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final notification = provider.notifications[index];
                  return Card(
                    color: notification.isRead
                        ? Colors.white
                        : const Color(0xFFEAF3F9),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: notification.isRead
                            ? Colors.white
                            : const Color(0xFFD8EAF5),
                        child: Icon(
                          notification.isRead
                              ? Icons.notifications_none_rounded
                              : Icons.notifications_active_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      title: Text(
                        notification.title,
                        style: TextStyle(
                          fontWeight: notification.isRead
                              ? FontWeight.w600
                              : FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        '${notification.message}\n'
                        '${DateFormat('d MMM y, HH:mm').format(notification.createdAt.toLocal())}',
                      ),
                      isThreeLine: true,
                      onTap: notification.isRead
                          ? null
                          : () => provider.markRead(notification),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
