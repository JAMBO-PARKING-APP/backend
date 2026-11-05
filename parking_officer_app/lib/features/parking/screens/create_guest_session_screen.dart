import 'package:flutter/material.dart';
import 'package:parking_officer_app/core/widgets/duration_knob.dart';
import 'package:provider/provider.dart';
import 'package:parking_officer_app/features/parking/models/zone_model.dart';
import 'package:parking_officer_app/features/parking/providers/non_app_user_session_provider.dart';
import 'package:parking_officer_app/features/parking/screens/non_app_user_session_screen.dart';

class CreateGuestSessionScreen extends StatelessWidget {
  const CreateGuestSessionScreen({super.key, this.initialPlate, this.zoneId});

  final String? initialPlate;
  final String? zoneId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => NonAppUserSessionProvider(),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Create Guest Session')),
          body: GuestSessionForm(
            initialPlate: initialPlate,
            initialZoneId: zoneId,
            onSessionCreated: (session) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      NonAppUserSessionScreen(initialSession: session),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class GuestSessionForm extends StatefulWidget {
  const GuestSessionForm({
    super.key,
    this.initialPlate,
    this.initialZoneId,
    required this.onSessionCreated,
  });

  final String? initialPlate;
  final String? initialZoneId;
  final ValueChanged<Map<String, dynamic>> onSessionCreated;

  @override
  State<GuestSessionForm> createState() => _GuestSessionFormState();
}

class _GuestSessionFormState extends State<GuestSessionForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _plateController;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  Zone? _selectedZone;
  int _durationMinutes = 60;

  @override
  void initState() {
    super.initState();
    _plateController = TextEditingController(
      text: widget.initialPlate?.toUpperCase() ?? '',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NonAppUserSessionProvider>().loadZones();
    });
  }

  @override
  void dispose() {
    _plateController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NonAppUserSessionProvider>(
      builder: (context, provider, _) {
        if (provider.isLoadingZones && provider.zones.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.zones.isNotEmpty && _selectedZone == null) {
          _selectedZone = provider.zones.firstWhere(
            (zone) => zone.id == widget.initialZoneId,
            orElse: () => provider.zones.first,
          );
          _durationMinutes = _durationMinutes
              .clamp(1, _maxDurationMinutes(_selectedZone!))
              .toInt();
        }

        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Enter the driver and vehicle details to start a parking session.',
                style: TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const Key('guest_license_plate'),
                controller: _plateController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'License plate',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.directions_car),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Enter a license plate'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('guest_driver_name'),
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Driver name',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Enter the driver name'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('guest_driver_phone'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Driver phone (optional)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 14),
              if (provider.zones.isEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No parking zones are available. Check your connection and try again.',
                      style: TextStyle(color: Colors.red),
                    ),
                    TextButton.icon(
                      onPressed: provider.isLoadingZones
                          ? null
                          : provider.loadZones,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                )
              else ...[
                DropdownButtonFormField<Zone>(
                  key: ValueKey('guest_zone_${_selectedZone?.id ?? 'unset'}'),
                  initialValue: _selectedZone,
                  decoration: const InputDecoration(
                    labelText: 'Parking zone',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.location_on),
                  ),
                  items: provider.zones
                      .map(
                        (zone) => DropdownMenuItem(
                          value: zone,
                          child: Text(
                            '${zone.name} (${zone.availableSlots} spaces)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (zone) {
                    if (zone == null) return;
                    setState(() {
                      _selectedZone = zone;
                      _durationMinutes = _durationMinutes
                          .clamp(1, _maxDurationMinutes(zone))
                          .toInt();
                    });
                  },
                  validator: (zone) =>
                      zone == null ? 'Select a parking zone' : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Parking duration')),
                    Text(
                      _formatDuration(_durationMinutes),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DurationKnob(
                  minutes: _durationMinutes,
                  maxMinutes: _maxDurationMinutes(_selectedZone!),
                  onChanged: (minutes) {
                    setState(() => _durationMinutes = minutes);
                  },
                ),
                Text(
                  'Turn the dial clockwise to add time. Tap the center to '
                  'enter minutes (1–'
                  '${_maxDurationMinutes(_selectedZone!)}).',
                  textAlign: TextAlign.center,
                ),
                if (_selectedZone!.hourlyRate > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Estimated total: UGX ${_formatAmount(_selectedZone!.hourlyRate * _durationMinutes / 60)}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ],
              if (provider.error != null) ...[
                const SizedBox(height: 12),
                Text(
                  provider.error!,
                  key: const Key('guest_session_error'),
                  style: const TextStyle(color: Colors.red),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  key: const Key('create_guest_session'),
                  onPressed: provider.isSubmitting || _selectedZone == null
                      ? null
                      : () => _submit(provider),
                  icon: provider.isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    provider.isSubmitting ? 'Creating session…' : 'Continue',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submit(NonAppUserSessionProvider provider) async {
    if (!_formKey.currentState!.validate() || _selectedZone == null) return;
    final created = await provider.createSession(
      licensePlate: _plateController.text,
      driverName: _nameController.text,
      driverPhone: _phoneController.text,
      zoneId: _selectedZone!.id,
      durationHours: _durationMinutes / 60,
    );
    if (created && mounted) {
      widget.onSessionCreated(provider.session!);
    }
  }

  String _formatAmount(double amount) => amount.toStringAsFixed(2);

  int _maxDurationMinutes(Zone zone) =>
      (zone.maxDurationHours * 60).round().clamp(1, 360).toInt();

  String _formatDuration(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (hours == 0) return '$remainder minutes';
    if (remainder == 0) return '$hours ${hours == 1 ? 'hour' : 'hours'}';
    return '$hours hr $remainder min';
  }
}
