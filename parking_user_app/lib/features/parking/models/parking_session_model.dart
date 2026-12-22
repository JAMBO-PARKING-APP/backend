class ParkingSession {
  final String id;
  final String vehiclePlate;
  final String? slotCode;
  final String? slotNumber;
  final DateTime startTime;
  final DateTime plannedEndTime;
  final int durationMinutes;
  final double amountDue;
  final String status;
  final String? driverName;
  final String? driverPhone;

  final DateTime? actualEndTime;
  final String? zoneName;
  final String? qrCodeData;

  final bool canExtend;
  final String currencyCode;
  final String currencySymbol;
  final double hourlyRate;
  final int maxDurationHours;

  ParkingSession({
    required this.id,
    required this.vehiclePlate,
    this.slotCode,
    this.slotNumber,
    required this.startTime,
    required this.plannedEndTime,
    this.actualEndTime,
    required this.durationMinutes,
    required this.amountDue,
    required this.status,
    this.driverName,
    this.driverPhone,
    this.zoneName,
    this.qrCodeData,
    this.canExtend = true,
    this.currencyCode = 'UGX',
    this.currencySymbol = 'UGX',
    this.hourlyRate = 0,
    this.maxDurationHours = 24,
  });

  factory ParkingSession.fromJson(Map<String, dynamic> json) {
    final maxDuration = json['max_duration_hours'];
    return ParkingSession(
      id: json['id'] ?? '',
      vehiclePlate:
          json['vehicle_plate'] ?? json['vehicle']?['license_plate'] ?? '',
      slotCode: json['slot_code'] ?? json['parking_slot']?['code'],
      slotNumber: json['slot_number'] ?? json['parking_slot']?['slot_number'],
      startTime: DateTime.parse(json['start_time']),
      plannedEndTime: DateTime.parse(json['planned_end_time']),
      actualEndTime: json['actual_end_time'] != null
          ? DateTime.parse(json['actual_end_time'])
          : null,
      durationMinutes: json['duration_minutes'] ?? 0,
      amountDue:
          double.tryParse(
            json['amount_due']?.toString() ??
                json['final_cost']?.toString() ??
                json['estimated_cost']?.toString() ??
                '0',
          ) ??
          0.0,
      status: json['status'] ?? 'active',
      driverName:
          json['driver_name'] ?? json['vehicle']?['owner']?['full_name'],
      driverPhone: json['driver_phone'] ?? json['vehicle']?['owner']?['phone'],
      zoneName: json['zone_name'],
      qrCodeData: json['qr_code_data']?.toString(),
      canExtend: json['can_extend'] ?? true,
      currencyCode: json['currency']?.toString() ?? 'UGX',
      currencySymbol:
          json['currency_symbol']?.toString() ??
          json['currency']?.toString() ??
          'UGX',
      hourlyRate: double.tryParse(json['hourly_rate']?.toString() ?? '') ?? 0,
      maxDurationHours: maxDuration is num
          ? maxDuration.toInt()
          : int.tryParse(maxDuration?.toString() ?? '') ?? 24,
    );
  }
}
