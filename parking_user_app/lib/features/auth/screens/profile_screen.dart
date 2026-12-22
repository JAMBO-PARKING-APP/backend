import 'dart:io';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/features/auth/providers/auth_provider.dart';
import 'package:parking_user_app/features/auth/providers/vehicle_provider.dart';
import 'package:parking_user_app/features/settings/screens/language_selection_screen.dart';
import 'package:parking_user_app/features/support/screens/support_screen.dart';
import 'package:parking_user_app/features/auth/services/auth_service.dart';
import 'package:provider/provider.dart';
import 'package:parking_user_app/core/dialog_helper.dart';
import 'package:parking_user_app/features/parking/providers/country_provider.dart';
import 'package:parking_user_app/core/storage_manager.dart';
import 'package:parking_user_app/core/constants.dart';
import 'package:parking_user_app/features/parking/providers/parking_session_provider.dart';
import 'package:parking_user_app/features/parking/providers/reservation_provider.dart';
import 'package:parking_user_app/features/parking/providers/zone_provider.dart';
import 'package:parking_user_app/features/payments/providers/wallet_provider.dart';
import 'package:parking_user_app/features/notifications/providers/notification_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isUploadingProfilePic = false;
  String? _selectedCountryCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      context.read<AuthProvider>().refreshProfile();
      context.read<VehicleProvider>().fetchVehicles();
      context.read<CountryProvider>().loadCountries();
      final code = await StorageManager().getSelectedCountryCode();
      if (mounted && code != null) {
        setState(() => _selectedCountryCode = code);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final vehicleProvider = context.watch<VehicleProvider>();
    final vehicles = vehicleProvider.vehicles;
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primaryDark, AppTheme.primaryColor],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryDark.withValues(alpha: 0.12),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _pickAndUploadProfilePic,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: Colors.white,
                        backgroundImage:
                            (user?.profilePhoto != null &&
                                user!.profilePhoto!.isNotEmpty)
                            ? NetworkImage(user.profilePhoto!)
                            : null,
                        child:
                            (user?.profilePhoto == null ||
                                user!.profilePhoto!.isEmpty)
                            ? Text(
                                (user?.firstName.isNotEmpty == true
                                        ? user!.firstName[0]
                                        : 'U')
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 24,
                                ),
                              )
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppTheme.accentColor,
                            shape: BoxShape.circle,
                          ),
                          child: _isUploadingProfilePic
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.fullName ?? 'User',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.phone ?? '',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if ((user?.email ?? '').isNotEmpty)
                        Text(
                          user!.email!,
                          style: const TextStyle(color: Colors.white70),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ProfileSummaryTile(
                  icon: Icons.directions_car_rounded,
                  label: 'Saved vehicles',
                  value: '${vehicles.length}',
                  tint: const Color(0xFFE8F1F7),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ProfileSummaryTile(
                  icon: user?.isPhoneVerified == true
                      ? Icons.verified_user_rounded
                      : Icons.phone_android_rounded,
                  label: 'Phone status',
                  value: user?.isPhoneVerified == true
                      ? 'Verified'
                      : 'Not verified',
                  tint: user?.isPhoneVerified == true
                      ? const Color(0xFFE8F5EF)
                      : AppTheme.accentSoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _ProfileCard(
            title: 'Account details',
            child: Column(
              children: [
                _ProfileRow(label: 'Role', value: user?.role ?? 'driver'),
                const SizedBox(height: 12),
                Consumer<CountryProvider>(
                  builder: (context, prov, _) {
                    if (prov.countries.isEmpty) return const SizedBox.shrink();
                    final sortedCountries = prov.countries
                        .where((c) => c.isActive)
                        .toList();
                    if (sortedCountries.isEmpty) return const SizedBox.shrink();
                    final zoneProvider = context.read<ZoneProvider>();
                    final sessionProvider = context
                        .read<ParkingSessionProvider>();
                    final reservationProvider = context
                        .read<ReservationProvider>();
                    final walletProvider = context.read<WalletProvider>();
                    final notificationProvider = context
                        .read<NotificationProvider>();
                    final messenger = ScaffoldMessenger.of(context);

                    return DropdownButtonFormField<String>(
                      decoration: const InputDecoration(
                        labelText: 'Active Country/Region',
                      ),
                      initialValue: _selectedCountryCode,
                      items: sortedCountries
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.code,
                              child: Text('${c.flag} ${c.name}'),
                            ),
                          )
                          .toList(),
                      onChanged: (newCode) async {
                        if (newCode != null) {
                          setState(() => _selectedCountryCode = newCode);
                          await StorageManager().saveSelectedCountryCode(
                            newCode,
                          );
                          if (!mounted) return;

                          zoneProvider.fetchZones();
                          sessionProvider.fetchSessions();
                          reservationProvider.fetchReservations();
                          walletProvider.loadWallet();
                          notificationProvider.fetchAll();

                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('App region updated securely.'),
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),
                _ProfileRow(
                  label: 'Phone verified',
                  value: user?.isPhoneVerified == true ? 'Yes' : 'No',
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              const LanguageSelectionScreen(allowBack: true),
                        ),
                      );
                    },
                    icon: const Icon(Icons.translate_rounded),
                    label: const Text('Choose app language'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _ProfileCard(
            title: 'My vehicles',
            action: FilledButton.tonalIcon(
              onPressed: _openAddVehicleSheet,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
            child: vehicleProvider.isLoading && vehicles.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : vehicles.isEmpty
                ? Column(
                    children: [
                      const Icon(
                        Icons.directions_car_outlined,
                        size: 36,
                        color: AppTheme.primarySoft,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        vehicleProvider.errorMessage ??
                            'Add a vehicle to start a parking session.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  )
                : Column(
                    children: vehicles
                        .map(
                          (vehicle) => Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppTheme.borderColor),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.fromLTRB(
                                12,
                                2,
                                6,
                                2,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.accentSoft,
                                child: const Icon(
                                  Icons.directions_car_rounded,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                              title: Text(
                                vehicle.licensePlate,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              subtitle: Text(
                                '${vehicle.make} ${vehicle.model} · ${vehicle.color}',
                              ),
                              trailing: IconButton(
                                tooltip: 'Remove vehicle',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppTheme.errorColor,
                                ),
                                onPressed: () =>
                                    _confirmDeleteVehicle(vehicle.id),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
          ),
          const SizedBox(height: 18),
          _ProfileCard(
            title: 'Account & Support',
            child: Column(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SupportScreen()),
                    );
                  },
                  icon: const Icon(Icons.support_agent_rounded),
                  label: const Text('Help & support'),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => context.read<AuthProvider>().logout(),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _confirmDeleteAccount,
                  icon: const Icon(
                    Icons.delete_forever_rounded,
                    color: AppTheme.errorColor,
                  ),
                  label: const Text(
                    'Delete Account',
                    style: TextStyle(color: AppTheme.errorColor),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppTheme.errorColor),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'App Version: ${AppConstants.appVersion}',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddVehicleSheet() async {
    final plate = TextEditingController();
    final make = TextEditingController();
    final model = TextEditingController();
    final color = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        var isSubmitting = false;
        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Add a vehicle',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Save your vehicle details for faster parking.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: plate,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'License plate',
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter a license plate'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: make,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Make',
                        prefixIcon: Icon(Icons.factory_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter the vehicle make'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: model,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        prefixIcon: Icon(Icons.directions_car_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter the vehicle model'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: color,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Color',
                        prefixIcon: Icon(Icons.palette_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter the vehicle color'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setSheetState(() => isSubmitting = true);
                              final ok = await sheetContext
                                  .read<VehicleProvider>()
                                  .createVehicle(
                                    licensePlate: plate.text.trim(),
                                    make: make.text.trim(),
                                    model: model.text.trim(),
                                    color: color.text.trim(),
                                  );
                              if (!sheetContext.mounted) return;
                              Navigator.of(sheetContext).pop(ok);
                            },
                      icon: isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add_rounded),
                      label: Text(isSubmitting ? 'Saving...' : 'Save vehicle'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    plate.dispose();
    make.dispose();
    model.dispose();
    color.dispose();
    if (!mounted || added == null) return;
    if (added) {
      DialogHelper.showSuccess(context, 'Vehicle added', 'Vehicle saved.');
    } else {
      DialogHelper.showError(
        context,
        'Could not add vehicle',
        context.read<VehicleProvider>().errorMessage ??
            'Please review the details and try again.',
      );
    }
  }

  Future<void> _confirmDeleteVehicle(String vehicleId) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove vehicle?'),
        content: const Text(
          'This vehicle will be removed from your saved vehicles.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep vehicle'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;
    await context.read<VehicleProvider>().deleteVehicle(vehicleId);
    if (!mounted) return;
    final error = context.read<VehicleProvider>().errorMessage;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error == null ? 'Vehicle removed.' : 'Error: $error'),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text(
          'Are you sure you want to permanently delete your account? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (!mounted) return;
      final result = await AuthService().deleteAccount();
      if (!mounted) return;
      if (result['success'] == true) {
        DialogHelper.showSuccess(
          context,
          'Account Deleted',
          'Your account has been deleted.',
        );
      } else {
        DialogHelper.showError(
          context,
          'Delete Failed',
          result['message'] ?? 'Failed to delete account.',
        );
      }
    }
  }

  Future<void> _pickAndUploadProfilePic() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from library'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || source == null) return;

    if (source == ImageSource.camera) {
      PermissionStatus status;
      try {
        status = await Permission.camera.request();
      } on PlatformException catch (error) {
        debugPrint('Unable to request camera permission: $error');
        status = PermissionStatus.denied;
      }
      if (!mounted) return;
      if (!status.isGranted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Camera access is unavailable. Choose a photo from your '
              'library or enable camera access in Settings.',
            ),
          ),
        );
        return;
      }
    }

    final picker = ImagePicker();
    XFile? pickedFile;
    try {
      pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 80,
      );
    } on PlatformException catch (error) {
      debugPrint('Unable to select profile photo: $error');
      if (mounted) {
        DialogHelper.showError(
          context,
          'Photo unavailable',
          'Unable to access the selected photo source. You can choose '
              'another option or review permissions in Settings.',
        );
      }
      return;
    }

    if (pickedFile != null) {
      if (!mounted) return;
      setState(() => _isUploadingProfilePic = true);
      try {
        final authService = AuthService();
        final result = await authService.uploadProfilePicture(
          File(pickedFile.path),
        );

        if (result['success'] == true) {
          if (mounted) {
            await context.read<AuthProvider>().checkAuth();
            if (!mounted) return;
            DialogHelper.showSuccess(
              context,
              'Success',
              'Profile picture updated.',
            );
          }
        } else {
          if (mounted) {
            DialogHelper.showError(
              context,
              'Failed',
              result['message'] ?? 'Upload failed.',
            );
          }
        }
      } catch (e) {
        if (mounted) {
          DialogHelper.showError(context, 'Error', 'Error uploading image.');
        }
      } finally {
        if (mounted) setState(() => _isUploadingProfilePic = false);
      }
    }
  }
}

class _ProfileSummaryTile extends StatelessWidget {
  const _ProfileSummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.tint,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 19, color: AppTheme.primaryDark),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppTheme.primaryDark,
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

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
