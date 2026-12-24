import 'package:parking_user_app/features/smart_parking/models/smart_parking_models.dart';

class SmartParkingSnapshot {
  const SmartParkingSnapshot({
    required this.zones,
    required this.vehicles,
    required this.sessions,
    required this.paymentMethods,
    required this.account,
  });

  final List<ParkingZone> zones;
  final List<SmartVehicle> vehicles;
  final List<SmartParkingSession> sessions;
  final List<SmartPaymentMethod> paymentMethods;
  final SmartParkingAccount account;
}

abstract interface class SmartParkingRepository {
  Future<SmartParkingSnapshot> load();
  Future<SmartVehicle> saveVehicle(SmartVehicle vehicle);
  Future<void> removeVehicle(String id);
  Future<void> setDefaultVehicle(String id);
  Future<SmartParkingStartResult> startSession({
    required String idempotencyKey,
    required String zoneId,
    required String vehicleId,
    required ParkingProfileType profileType,
    required int durationMinutes,
  });
  Future<SmartParkingSession> extendSession({
    required String idempotencyKey,
    required String sessionId,
    required int additionalMinutes,
  });
  Future<SmartParkingSession> stopSession({
    required String idempotencyKey,
    required String sessionId,
  });
  Future<void> saveSessionNote(String sessionId, String note);
  Future<void> setDefaultPaymentMethod(String id);
  Future<SmartPaymentMethod> addPaymentMethod({
    required PaymentRail rail,
    required PaymentScope scope,
  });
  Future<void> saveAccount(SmartParkingAccount account);
  Future<void> sendReceipt(String sessionId, {String locale = 'en'});
}

class SmartParkingStartResult {
  const SmartParkingStartResult.session(this.session) : paymentUrl = null;
  const SmartParkingStartResult.paymentRequired(this.paymentUrl)
    : session = null;

  final SmartParkingSession? session;
  final String? paymentUrl;
}

class DemoSmartParkingRepository implements SmartParkingRepository {
  DemoSmartParkingRepository({SmartParkingAccount? account})
    : _account =
          account ??
          const SmartParkingAccount(
            name: 'Alex Example',
            email: 'alex@example.test',
            address: 'Berlin, Germany',
            phone: '+49 30 555 0100',
            emailVerified: false,
            credits: 12.5,
            promotions: 1,
          ) {
    final now = DateTime.now();
    _sessions = [
      SmartParkingSession(
        id: 'demo-session-1',
        zoneId: 'berlin-441006',
        vehicleId: 'vehicle-b-ab307',
        profileType: ParkingProfileType.private,
        startAt: now.subtract(const Duration(days: 2, hours: 1)),
        endAt: now.subtract(const Duration(days: 2)),
        status: ParkingSessionStatus.completed,
        pricing: const SmartPricingBreakdown(
          fare: 3.5,
          serviceFee: 0.25,
          currencyCode: 'EUR',
        ),
      ),
    ];
  }

  final _zones = const <ParkingZone>[
    ParkingZone(
      id: 'berlin-441006',
      code: '441006',
      name: 'Friedrichstraße',
      centroid: GeoPoint(52.5163, 13.3889),
      polygon: [
        GeoPoint(52.5171, 13.3878),
        GeoPoint(52.5171, 13.3900),
        GeoPoint(52.5155, 13.3900),
        GeoPoint(52.5155, 13.3878),
      ],
      tariffRules: ParkingTariffRules(
        hourlyRate: 2.5,
        currencyCode: 'EUR',
        maxDurationMinutes: 240,
        freeMinutes: 0,
      ),
      operator: 'Berlin Parking Authority',
      supportsAnpr: false,
      supportsEv: false,
      type: 'street',
    ),
    ParkingZone(
      id: 'berlin-mitte-garage',
      code: 'GAR-MITTE',
      name: 'Parkhaus am Gendarmenmarkt',
      centroid: GeoPoint(52.5137, 13.3928),
      tariffRules: ParkingTariffRules(
        hourlyRate: 3.2,
        currencyCode: 'EUR',
        maxDurationMinutes: 1440,
      ),
      operator: 'Parkraum Mitte GmbH',
      supportsAnpr: true,
      supportsEv: true,
      type: 'garage',
    ),
    ParkingZone(
      id: 'berlin-charge-ost',
      code: 'EV-OST-12',
      name: 'Ladepunkt Unter den Linden',
      centroid: GeoPoint(52.5179, 13.4014),
      tariffRules: ParkingTariffRules(
        hourlyRate: 0.65,
        currencyCode: 'EUR',
        maxDurationMinutes: 360,
      ),
      operator: 'DemoCharge',
      supportsAnpr: true,
      supportsEv: true,
      type: 'charging',
    ),
  ];
  final List<SmartVehicle> _vehicles = [
    const SmartVehicle(
      id: 'vehicle-b-ab307',
      country: 'DE',
      plate: 'B-AB 307',
      region: 'Berlin',
      nickname: '',
      isDefault: true,
    ),
    const SmartVehicle(
      id: 'vehicle-b-kn100',
      country: 'DE',
      plate: 'B-KN 100',
      region: 'Berlin',
      nickname: '',
      isEv: true,
    ),
  ];
  List<SmartParkingSession> _sessions = [];
  List<SmartPaymentMethod> _paymentMethods = [
    const SmartPaymentMethod(
      id: 'wallet-private',
      rail: PaymentRail.wallet,
      label: 'Wallet',
      isDefault: true,
      scope: PaymentScope.both,
    ),
    const SmartPaymentMethod(
      id: 'card-demo',
      rail: PaymentRail.card,
      label: 'Visa •••• 4242',
      isDefault: false,
      scope: PaymentScope.private,
    ),
    const SmartPaymentMethod(
      id: 'business-invoice',
      rail: PaymentRail.directDebit,
      label: 'Business direct debit',
      isDefault: false,
      scope: PaymentScope.business,
    ),
  ];
  SmartParkingAccount _account;
  final Map<String, SmartParkingSession> _idempotentResponses = {};

  @override
  Future<SmartParkingSnapshot> load() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return SmartParkingSnapshot(
      zones: List.unmodifiable(_zones),
      vehicles: List.unmodifiable(_vehicles),
      sessions: List.unmodifiable(_sessions),
      paymentMethods: List.unmodifiable(_paymentMethods),
      account: _account,
    );
  }

  @override
  Future<SmartVehicle> saveVehicle(SmartVehicle vehicle) async {
    final normalizedPlate = _normalizePlate(vehicle.plate);
    if (normalizedPlate.length < 4 ||
        vehicle.country.trim().length != 2 ||
        vehicle.region.trim().isEmpty) {
      throw const FormatException('Vehicle details are invalid.');
    }
    final duplicate = _vehicles.any(
      (item) =>
          item.id != vehicle.id &&
          _normalizePlate(item.plate) == normalizedPlate,
    );
    if (duplicate) throw StateError('Vehicle plate already exists.');

    final saved = vehicle.copyWith(plate: vehicle.plate.trim().toUpperCase());
    final index = _vehicles.indexWhere((item) => item.id == saved.id);
    if (index == -1) {
      _vehicles.add(saved);
    } else {
      _vehicles[index] = saved;
    }
    return saved;
  }

  @override
  Future<void> removeVehicle(String id) async {
    if (_vehicles.length == 1) {
      throw StateError('At least one vehicle must remain.');
    }
    _vehicles.removeWhere((vehicle) => vehicle.id == id);
    if (!_vehicles.any((vehicle) => vehicle.isDefault)) {
      await setDefaultVehicle(_vehicles.first.id);
    }
  }

  @override
  Future<void> setDefaultVehicle(String id) async {
    final updated = _vehicles
        .map((vehicle) => vehicle.copyWith(isDefault: vehicle.id == id))
        .toList(growable: false);
    _vehicles
      ..clear()
      ..addAll(updated);
  }

  @override
  Future<SmartParkingStartResult> startSession({
    required String idempotencyKey,
    required String zoneId,
    required String vehicleId,
    required ParkingProfileType profileType,
    required int durationMinutes,
  }) async {
    final existing = _idempotentResponses[idempotencyKey];
    if (existing != null) return SmartParkingStartResult.session(existing);
    final zone = _zones.firstWhere((item) => item.id == zoneId);
    _vehicles.firstWhere((item) => item.id == vehicleId);
    if (durationMinutes <= 0 ||
        durationMinutes > zone.tariffRules.maxDurationMinutes) {
      throw StateError('Duration exceeds tariff maximum.');
    }

    final now = DateTime.now();
    final billableMinutes = (durationMinutes - zone.tariffRules.freeMinutes)
        .clamp(0, durationMinutes);
    final fare = zone.tariffRules.holidayFree
        ? 0.0
        : zone.tariffRules.hourlyRate * billableMinutes / 60;
    final session = SmartParkingSession(
      id: 'demo-session-${now.microsecondsSinceEpoch}',
      zoneId: zoneId,
      vehicleId: vehicleId,
      profileType: profileType,
      startAt: now,
      endAt: now.add(Duration(minutes: durationMinutes)),
      status: ParkingSessionStatus.active,
      pricing: SmartPricingBreakdown(
        fare: fare,
        serviceFee: fare == 0 ? 0 : 0.25,
        currencyCode: zone.tariffRules.currencyCode,
      ),
    );
    _sessions.insert(0, session);
    _idempotentResponses[idempotencyKey] = session;
    return SmartParkingStartResult.session(session);
  }

  @override
  Future<SmartParkingSession> extendSession({
    required String idempotencyKey,
    required String sessionId,
    required int additionalMinutes,
  }) async {
    final existing = _idempotentResponses[idempotencyKey];
    if (existing != null) return existing;
    final index = _sessions.indexWhere((item) => item.id == sessionId);
    if (index == -1) throw StateError('Session not found.');
    final session = _sessions[index];
    final zone = _zones.firstWhere((item) => item.id == session.zoneId);
    final totalMinutes =
        session.endAt.difference(session.startAt).inMinutes + additionalMinutes;
    if (session.status != ParkingSessionStatus.active ||
        additionalMinutes <= 0 ||
        totalMinutes > zone.tariffRules.maxDurationMinutes) {
      throw StateError('Session cannot be extended by that duration.');
    }
    final addedFare = zone.tariffRules.hourlyRate * additionalMinutes / 60;
    final updated = session.copyWith(
      endAt: session.endAt.add(Duration(minutes: additionalMinutes)),
      pricing: SmartPricingBreakdown(
        fare: session.pricing.fare + addedFare,
        serviceFee: session.pricing.serviceFee + 0.25,
        currencyCode: session.pricing.currencyCode,
      ),
    );
    _sessions[index] = updated;
    _idempotentResponses[idempotencyKey] = updated;
    return updated;
  }

  @override
  Future<SmartParkingSession> stopSession({
    required String idempotencyKey,
    required String sessionId,
  }) async {
    final existing = _idempotentResponses[idempotencyKey];
    if (existing != null) return existing;
    final index = _sessions.indexWhere((item) => item.id == sessionId);
    if (index == -1) throw StateError('Session not found.');
    final updated = _sessions[index].copyWith(
      status: ParkingSessionStatus.stopped,
      endAt: DateTime.now(),
    );
    _sessions[index] = updated;
    _idempotentResponses[idempotencyKey] = updated;
    return updated;
  }

  @override
  Future<void> saveSessionNote(String sessionId, String note) async {
    final index = _sessions.indexWhere((item) => item.id == sessionId);
    if (index == -1) throw StateError('Session not found.');
    _sessions[index] = _sessions[index].copyWith(note: note.trim());
  }

  @override
  Future<void> setDefaultPaymentMethod(String id) async {
    if (!_paymentMethods.any((method) => method.id == id)) {
      throw StateError('Payment method not found.');
    }
    _paymentMethods = _paymentMethods
        .map((method) => method.copyWith(isDefault: method.id == id))
        .toList(growable: false);
  }

  @override
  Future<SmartPaymentMethod> addPaymentMethod({
    required PaymentRail rail,
    required PaymentScope scope,
  }) async {
    final existing = _paymentMethods.where(
      (method) => method.rail == rail && method.scope == scope,
    );
    if (existing.isNotEmpty) return existing.first;
    final method = SmartPaymentMethod(
      id: 'demo-${rail.name}-${scope.name}',
      rail: rail,
      label: switch (rail) {
        PaymentRail.wallet => 'Wallet',
        PaymentRail.pesapal => 'PesaPal',
        PaymentRail.card => 'Credit / debit card •••• 4242',
        PaymentRail.applePay => 'Apple Pay',
        PaymentRail.klarna => 'Klarna',
        PaymentRail.directDebit => 'Direct debit',
        PaymentRail.paypal => 'PayPal',
      },
      isDefault: false,
      scope: scope,
    );
    _paymentMethods = [..._paymentMethods, method];
    return method;
  }

  @override
  Future<void> saveAccount(SmartParkingAccount account) async {
    if (account.name.trim().isEmpty || !account.email.contains('@')) {
      throw const FormatException('Profile name and email are required.');
    }
    _account = account;
  }

  @override
  Future<void> sendReceipt(String sessionId, {String locale = 'en'}) async {
    if (!_sessions.any((session) => session.id == sessionId)) {
      throw StateError('Session not found.');
    }
  }

  String _normalizePlate(String plate) =>
      plate.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
}
