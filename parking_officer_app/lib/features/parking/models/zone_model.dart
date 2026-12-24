class Zone {
  final String id;
  final String name;
  final String code;
  final double latitude;
  final double longitude;
  final int totalSlots;
  final int availableSlots;
  final int occupiedSlots;
  final double hourlyRate;
  final double maxDurationHours;
  final double radiusMeters;
  final List<ParkingSlot> slots;

  Zone({
    required this.id,
    required this.name,
    required this.code,
    required this.latitude,
    required this.longitude,
    required this.totalSlots,
    required this.availableSlots,
    required this.occupiedSlots,
    this.hourlyRate = 0,
    this.maxDurationHours = 24,
    this.radiusMeters = 100,
    this.slots = const [],
  });

  factory Zone.fromJson(Map<String, dynamic> json) {
    return Zone(
      id: json['id'] ?? (json['zone_id'] ?? ''),
      name: json['name'] ?? (json['zone_name'] ?? ''),
      code: json['code'] ?? '',
      latitude: double.tryParse(json['latitude']?.toString() ?? '0') ?? 0.0,
      longitude: double.tryParse(json['longitude']?.toString() ?? '0') ?? 0.0,
      totalSlots: json['total_slots'] ?? 0,
      availableSlots: json['available_slots'] ?? 0,
      occupiedSlots: json['occupied_slots'] ?? 0,
      hourlyRate: double.tryParse(json['hourly_rate']?.toString() ?? '') ?? 0,
      maxDurationHours:
          double.tryParse(json['max_duration_hours']?.toString() ?? '') ?? 24,
      radiusMeters:
          double.tryParse(json['radius_meters']?.toString() ?? '') ?? 100,
      slots: json['slots'] is List
          ? (json['slots'] as List)
                .whereType<Map>()
                .map(
                  (slot) =>
                      ParkingSlot.fromJson(Map<String, dynamic>.from(slot)),
                )
                .toList(growable: false)
          : const [],
    );
  }
}

class ParkingSlot {
  const ParkingSlot({
    required this.id,
    required this.code,
    required this.status,
    required this.type,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.rotation,
  });

  final String id;
  final String code;
  final String status;
  final String type;
  final double x;
  final double y;
  final double width;
  final double height;
  final double rotation;

  factory ParkingSlot.fromJson(Map<String, dynamic> json) {
    double number(dynamic value, double fallback) =>
        double.tryParse(value?.toString() ?? '') ?? fallback;

    return ParkingSlot(
      id: json['id']?.toString() ?? '',
      code: json['slot_code']?.toString() ?? '',
      status: json['status']?.toString() ?? 'unknown',
      type: json['slot_type']?.toString() ?? 'regular',
      x: number(json['diagram_x'], 0),
      y: number(json['diagram_y'], 0),
      width: number(json['diagram_width'], 40),
      height: number(json['diagram_height'], 80),
      rotation: number(json['diagram_rotation'], 0),
    );
  }
}
