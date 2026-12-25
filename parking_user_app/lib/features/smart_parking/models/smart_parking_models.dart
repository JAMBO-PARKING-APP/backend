enum ParkingProfileType { private, business }

enum ParkingSessionStatus { active, completed, stopped }

enum PaymentRail {
  wallet,
  pesapal,
  card,
  applePay,
  klarna,
  directDebit,
  paypal,
}

enum PaymentScope { private, business, both }

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

class ParkingTariffRules {
  const ParkingTariffRules({
    required this.hourlyRate,
    required this.currencyCode,
    required this.maxDurationMinutes,
    this.freeMinutes = 0,
    this.holidayFree = false,
  });

  final double hourlyRate;
  final String currencyCode;
  final int maxDurationMinutes;
  final int freeMinutes;
  final bool holidayFree;
}

class ParkingZone {
  const ParkingZone({
    required this.id,
    required this.code,
    required this.name,
    required this.centroid,
    required this.tariffRules,
    required this.operator,
    required this.supportsAnpr,
    required this.supportsEv,
    required this.type,
    this.polygon = const [],
  });

  final String id;
  final String code;
  final String name;
  final GeoPoint centroid;
  final List<GeoPoint> polygon;
  final ParkingTariffRules tariffRules;
  final String operator;
  final bool supportsAnpr;
  final bool supportsEv;
  final String type;

  bool get isGarage => type == 'garage';
  bool get isCharging => type == 'charging';
}

class SmartVehicle {
  const SmartVehicle({
    required this.id,
    required this.country,
    required this.plate,
    required this.region,
    this.nickname = '',
    this.isRental = false,
    this.isEv = false,
    this.expressPayEnabled = false,
    this.isDefault = false,
  });

  final String id;
  final String country;
  final String plate;
  final String region;
  final String nickname;
  final bool isRental;
  final bool isEv;
  final bool expressPayEnabled;
  final bool isDefault;

  SmartVehicle copyWith({
    String? country,
    String? plate,
    String? region,
    String? nickname,
    bool? isRental,
    bool? isEv,
    bool? expressPayEnabled,
    bool? isDefault,
  }) => SmartVehicle(
    id: id,
    country: country ?? this.country,
    plate: plate ?? this.plate,
    region: region ?? this.region,
    nickname: nickname ?? this.nickname,
    isRental: isRental ?? this.isRental,
    isEv: isEv ?? this.isEv,
    expressPayEnabled: expressPayEnabled ?? this.expressPayEnabled,
    isDefault: isDefault ?? this.isDefault,
  );
}

class SmartPricingBreakdown {
  const SmartPricingBreakdown({
    required this.fare,
    required this.serviceFee,
    required this.currencyCode,
  });

  final double fare;
  final double serviceFee;
  final String currencyCode;

  double get total => fare + serviceFee;
}

class SmartParkingSession {
  const SmartParkingSession({
    required this.id,
    required this.zoneId,
    required this.vehicleId,
    required this.profileType,
    required this.startAt,
    required this.endAt,
    required this.status,
    required this.pricing,
    this.note = '',
    this.qrCodeData,
  });

  final String id;
  final String zoneId;
  final String vehicleId;
  final ParkingProfileType profileType;
  final DateTime startAt;
  final DateTime endAt;
  final ParkingSessionStatus status;
  final SmartPricingBreakdown pricing;
  final String note;
  final String? qrCodeData;

  SmartParkingSession copyWith({
    DateTime? endAt,
    ParkingSessionStatus? status,
    SmartPricingBreakdown? pricing,
    String? note,
    String? qrCodeData,
  }) => SmartParkingSession(
    id: id,
    zoneId: zoneId,
    vehicleId: vehicleId,
    profileType: profileType,
    startAt: startAt,
    endAt: endAt ?? this.endAt,
    status: status ?? this.status,
    pricing: pricing ?? this.pricing,
    note: note ?? this.note,
    qrCodeData: qrCodeData ?? this.qrCodeData,
  );
}

class SmartPaymentMethod {
  const SmartPaymentMethod({
    required this.id,
    required this.rail,
    required this.label,
    required this.isDefault,
    required this.scope,
  });

  final String id;
  final PaymentRail rail;
  final String label;
  final bool isDefault;
  final PaymentScope scope;

  SmartPaymentMethod copyWith({bool? isDefault}) => SmartPaymentMethod(
    id: id,
    rail: rail,
    label: label,
    isDefault: isDefault ?? this.isDefault,
    scope: scope,
  );
}

class SmartParkingAccount {
  const SmartParkingAccount({
    required this.name,
    required this.email,
    required this.address,
    required this.phone,
    required this.emailVerified,
    required this.credits,
    required this.promotions,
    this.currencyCode = 'EUR',
    this.preferredProfile = ParkingProfileType.private,
    this.preferredPaymentRail = PaymentRail.wallet,
  });

  final String name;
  final String email;
  final String address;
  final String phone;
  final bool emailVerified;
  final double credits;
  final int promotions;
  final String currencyCode;
  final ParkingProfileType preferredProfile;
  final PaymentRail preferredPaymentRail;

  SmartParkingAccount copyWith({
    String? name,
    String? email,
    String? address,
    String? phone,
    bool? emailVerified,
    double? credits,
    int? promotions,
    String? currencyCode,
    ParkingProfileType? preferredProfile,
    PaymentRail? preferredPaymentRail,
  }) => SmartParkingAccount(
    name: name ?? this.name,
    email: email ?? this.email,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    emailVerified: emailVerified ?? this.emailVerified,
    credits: credits ?? this.credits,
    promotions: promotions ?? this.promotions,
    currencyCode: currencyCode ?? this.currencyCode,
    preferredProfile: preferredProfile ?? this.preferredProfile,
    preferredPaymentRail: preferredPaymentRail ?? this.preferredPaymentRail,
  );
}
