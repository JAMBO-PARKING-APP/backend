class Zone {
  final String id;
  final String name;
  final String code;
  final double latitude;
  final double longitude;
  final int totalSlots;
  final int availableSlots;
  final int occupiedSlots;
  final String description;
  final String? imageUrl;
  final String? googleMapsUrl;
  final double? distanceKm;
  final double hourlyRate;
  final double maxDurationHours;
  final int radiusMeters;
  final String zoneType;
  final bool supportsReservations;
  final String currencyCode;
  final String currencySymbol;
  final List<ParkingSlotModel> slots;

  Zone({
    required this.id,
    required this.name,
    required this.code,
    required this.latitude,
    required this.longitude,
    required this.totalSlots,
    required this.availableSlots,
    required this.occupiedSlots,
    this.description = '',
    this.imageUrl,
    this.googleMapsUrl,
    this.distanceKm,
    this.hourlyRate = 0,
    this.maxDurationHours = 24,
    this.radiusMeters = 100,
    this.zoneType = 'company',
    this.supportsReservations = false,
    this.currencyCode = 'UGX',
    this.currencySymbol = 'UGX',
    this.slots = const [],
  });

  factory Zone.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    final zoneType = json['zone_type']?.toString() ?? 'company';
    final supportsReservations = json['supports_reservations'] is bool
        ? json['supports_reservations'] as bool
        : zoneType != 'company';
    final currencyCode = json['currency']?.toString() ?? 'UGX';
    final slotPayload = json['slots'];

    String? imageFrom(dynamic value) {
      final v = value?.toString();
      if (v == null || v.isEmpty || v == 'null') return null;
      return v;
    }

    return Zone(
      id: json['id'] ?? (json['zone_id'] ?? ''),
      name: json['name'] ?? (json['zone_name'] ?? ''),
      code: json['code'] ?? '',
      latitude: double.tryParse(json['latitude']?.toString() ?? '0') ?? 0.0,
      longitude: double.tryParse(json['longitude']?.toString() ?? '0') ?? 0.0,
      totalSlots: parseInt(json['total_slots']) > 0
          ? parseInt(json['total_slots'])
          : parseInt(json['capacity']),
      availableSlots: parseInt(json['available_slots']),
      occupiedSlots: parseInt(json['occupied_slots']),
      description: json['description']?.toString() ?? '',
      imageUrl: imageFrom(json['zone_image']),
      googleMapsUrl: json['google_maps_url'],
      distanceKm: null,
      hourlyRate: double.tryParse(json['hourly_rate']?.toString() ?? '') ?? 0,
      maxDurationHours:
          double.tryParse(json['max_duration_hours']?.toString() ?? '') ?? 24,
      radiusMeters: parseInt(json['radius_meters']) > 0
          ? parseInt(json['radius_meters'])
          : 100,
      zoneType: zoneType,
      supportsReservations: supportsReservations,
      currencyCode: currencyCode,
      currencySymbol: json['currency_symbol']?.toString() ?? currencyCode,
      slots: slotPayload is List
          ? slotPayload
                .whereType<Map>()
                .map(
                  (slot) =>
                      ParkingSlotModel.fromJson(slot.cast<String, dynamic>()),
                )
                .toList(growable: false)
          : const [],
    );
  }

  bool get isReservable =>
      supportsReservations && {'private', 'event'}.contains(zoneType);

  Zone copyWith({
    String? id,
    String? name,
    String? code,
    double? latitude,
    double? longitude,
    int? totalSlots,
    int? availableSlots,
    int? occupiedSlots,
    String? description,
    String? imageUrl,
    String? googleMapsUrl,
    double? distanceKm,
    double? hourlyRate,
    double? maxDurationHours,
    int? radiusMeters,
    String? zoneType,
    bool? supportsReservations,
    String? currencyCode,
    String? currencySymbol,
    List<ParkingSlotModel>? slots,
  }) {
    return Zone(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      totalSlots: totalSlots ?? this.totalSlots,
      availableSlots: availableSlots ?? this.availableSlots,
      occupiedSlots: occupiedSlots ?? this.occupiedSlots,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      googleMapsUrl: googleMapsUrl ?? this.googleMapsUrl,
      distanceKm: distanceKm ?? this.distanceKm,
      hourlyRate: hourlyRate ?? this.hourlyRate,
      maxDurationHours: maxDurationHours ?? this.maxDurationHours,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      zoneType: zoneType ?? this.zoneType,
      supportsReservations: supportsReservations ?? this.supportsReservations,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      slots: slots ?? this.slots,
    );
  }
}

class ParkingSlotModel {
  const ParkingSlotModel({
    required this.id,
    required this.code,
    required this.status,
    required this.type,
  });

  final String id;
  final String code;
  final String status;
  final String type;

  bool get isAvailable => status.toLowerCase() == 'available';

  factory ParkingSlotModel.fromJson(Map<String, dynamic> json) {
    return ParkingSlotModel(
      id: json['id']?.toString() ?? '',
      code: json['slot_code']?.toString() ?? '',
      status: json['status']?.toString() ?? 'unknown',
      type: json['slot_type']?.toString() ?? 'regular',
    );
  }
}
