import 'dart:io';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/localizations.dart';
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
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profile)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.borderColor),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryDark.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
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
                        backgroundColor: AppTheme.primaryColor.withValues(
                          alpha: 0.09,
                        ),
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
                                        : l10n.userFallback[0])
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: AppTheme.primaryDark,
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
                            color: AppTheme.primaryColor,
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
                        user?.fullName ?? l10n.userFallback,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.phone ?? '',
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                      if ((user?.email ?? '').isNotEmpty)
                        Text(
                          user!.email!,
                          style: const TextStyle(color: AppTheme.textSecondary),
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
                  label: l10n.savedVehicles,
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
                  label: l10n.phoneStatus,
                  value: user?.isPhoneVerified == true
                      ? l10n.verified
                      : l10n.notVerified,
                  tint: user?.isPhoneVerified == true
                      ? const Color(0xFFE8F5EF)
                      : AppTheme.accentSoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _ProfileCard(
            title: l10n.accountDetails,
            child: Column(
              children: [
                _ProfileRow(
                  label: l10n.role,
                  value: user?.role ?? l10n.driverRole,
                ),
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
                      decoration: InputDecoration(
                        labelText: l10n.activeCountryRegion,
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
                            SnackBar(content: Text(l10n.appRegionUpdated)),
                          );
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),
                _ProfileRow(
                  label: l10n.phoneVerified,
                  value: user?.isPhoneVerified == true ? l10n.yes : l10n.no,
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
                    label: Text(l10n.appLanguage),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _ProfileCard(
            title: l10n.myVehicles,
            action: FilledButton.tonalIcon(
              onPressed: _openAddVehicleSheet,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.addShort),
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
                        vehicleProvider.errorMessage == null
                            ? l10n.noVehicles
                            : l10n.vehicleLoadFailed,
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
                                tooltip: l10n.removeVehicle,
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
            title: l10n.helpAndSupport,
            child: Column(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SupportScreen()),
                    );
                  },
                  icon: const Icon(Icons.support_agent_rounded),
                  label: Text(l10n.helpAndSupport),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.read<AuthProvider>().logout(),
                  icon: const Icon(Icons.logout_rounded),
                  label: Text(l10n.logout),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.errorColor.withValues(alpha: 0.055),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.errorColor.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.deleteAccount,
                        style: const TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _confirmDeleteAccount,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: Text(l10n.deleteAccount),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.errorColor,
                          minimumSize: const Size.fromHeight(48),
                          side: const BorderSide(color: AppTheme.errorColor),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  '${l10n.appVersion}: ${AppConstants.appVersion}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddVehicleSheet() async {
    final l10n = AppLocalizations.of(context);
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
                      l10n.addVehicle,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.addVehicleDescription,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: plate,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: l10n.licensePlate,
                        prefixIcon: const Icon(Icons.pin_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? l10n.enterLicensePlate
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: make,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.make,
                        prefixIcon: const Icon(Icons.factory_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? l10n.enterVehicleMake
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: model,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.model,
                        prefixIcon: const Icon(Icons.directions_car_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? l10n.enterVehicleModel
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: color,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.color,
                        prefixIcon: const Icon(Icons.palette_outlined),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? l10n.enterVehicleColor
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
                      label: Text(
                        isSubmitting ? l10n.saving : l10n.saveVehicle,
                      ),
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
      DialogHelper.showSuccess(context, l10n.vehicleAdded, l10n.vehicleSaved);
    } else {
      DialogHelper.showError(
        context,
        l10n.couldNotAddVehicle,
        l10n.reviewDetailsAndRetry,
      );
    }
  }

  Future<void> _confirmDeleteVehicle(String vehicleId) async {
    final l10n = AppLocalizations.of(context);
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removeVehicleTitle),
        content: Text(l10n.vehicleWillBeRemoved),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepVehicle),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.removeVehicle),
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
        content: Text(
          error == null ? l10n.vehicleRemoved : l10n.vehicleRemoveFailed,
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final l10n = AppLocalizations.of(context);
    final firstConfirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccountTitle),
        content: Text(l10n.deleteAccountWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.continueLabel),
          ),
        ],
      ),
    );
    if (firstConfirmation != true || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccount),
        content: Text(l10n.deleteAccountSecondConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.deletePermanently),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final result = await AuthService().deleteAccount();
    if (!mounted) return;
    if (result['success'] == true) {
      DialogHelper.showSuccess(
        context,
        l10n.accountDeleted,
        l10n.accountDeletedMessage,
      );
    } else {
      DialogHelper.showError(
        context,
        l10n.deleteFailed,
        l10n.deleteAccountFailure,
      );
    }
  }

  Future<void> _pickAndUploadProfilePic() async {
    final l10n = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(l10n.takePhoto),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chooseFromLibrary),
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.cameraAccessUnavailable)));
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
          l10n.photoUnavailable,
          l10n.photoSourceUnavailable,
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
              l10n.success,
              l10n.profilePictureUpdated,
            );
          }
        } else {
          if (mounted) {
            DialogHelper.showError(context, l10n.failed, l10n.uploadFailed);
          }
        }
      } catch (e) {
        debugPrint('Failed to upload profile image: $e');
        if (mounted) {
          DialogHelper.showError(context, l10n.error, l10n.errorUploadingImage);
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
