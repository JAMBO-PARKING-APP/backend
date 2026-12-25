import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:parking_user_app/features/smart_parking/models/smart_parking_models.dart';
import 'package:parking_user_app/features/smart_parking/services/smart_parking_repository.dart';

enum SmartParkingOverlay {
  none,
  drawer,
  search,
  zoneInfo,
  vehicles,
  vehicleForm,
  duration,
  review,
  activity,
  receipt,
  account,
  payments,
}

enum SmartParkingFilter { all, street, garage, charging }

class SmartParkingController extends ChangeNotifier {
  SmartParkingController(this.repository);

  final SmartParkingRepository repository;
  final _uuid = const Uuid();
  List<ParkingZone> zones = const [];
  List<SmartVehicle> vehicles = const [];
  List<SmartParkingSession> sessions = const [];
  List<SmartPaymentMethod> paymentMethods = const [];
  SmartParkingAccount? account;
  ParkingZone? selectedZone;
  String? selectedVehicleId;
  String? selectedSessionId;
  int durationMinutes = 60;
  ParkingProfileType profileType = ParkingProfileType.private;
  SmartParkingFilter filter = SmartParkingFilter.all;
  SmartParkingOverlay overlay = SmartParkingOverlay.none;
  String query = '';
  bool evOnly = false;
  bool recentSessionsDismissed = false;
  bool recentSessionsExpanded = false;
  bool isLoading = true;
  bool isSaving = false;
  String? errorMessage;
  String? pendingPaymentUrl;
  String? _startCommandKey;
  final Map<String, String> _commandKeys = {};

  List<ParkingZone> get visibleZones {
    final normalizedQuery = query.trim().toLowerCase();
    return zones
        .where((zone) {
          final matchesType = switch (filter) {
            SmartParkingFilter.all => true,
            SmartParkingFilter.street => zone.type == 'street',
            SmartParkingFilter.garage => zone.type == 'garage',
            SmartParkingFilter.charging => zone.type == 'charging',
          };
          final matchesEv = !evOnly || zone.supportsEv;
          final matchesQuery =
              normalizedQuery.isEmpty ||
              '${zone.name} ${zone.code} ${zone.operator} ${zone.type}'
                  .toLowerCase()
                  .contains(normalizedQuery);
          return matchesType && matchesEv && matchesQuery;
        })
        .toList(growable: false);
  }

  SmartVehicle? get selectedVehicle {
    for (final vehicle in vehicles) {
      if (vehicle.id == selectedVehicleId) return vehicle;
    }
    return vehicles.cast<SmartVehicle?>().firstOrNull;
  }

  SmartParkingSession? get selectedSession {
    for (final session in sessions) {
      if (session.id == selectedSessionId) return session;
    }
    return null;
  }

  SmartPaymentMethod? get defaultPaymentMethod {
    final available = paymentMethods.where((method) {
      return method.scope == PaymentScope.both ||
          (profileType == ParkingProfileType.private &&
              method.scope == PaymentScope.private) ||
          (profileType == ParkingProfileType.business &&
              method.scope == PaymentScope.business);
    });
    final scoped = available.where((method) {
      return profileType == ParkingProfileType.private
          ? method.scope == PaymentScope.private
          : method.scope == PaymentScope.business;
    });
    for (final method in scoped) {
      if (method.isDefault) return method;
    }
    for (final method in available) {
      if (method.isDefault) return method;
    }
    if (scoped.isNotEmpty) return scoped.first;
    return available.firstOrNull;
  }

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final snapshot = await repository.load();
      zones = snapshot.zones;
      vehicles = snapshot.vehicles;
      sessions = snapshot.sessions;
      final activeSession = sessions
          .where(
            (session) =>
                session.status == ParkingSessionStatus.active &&
                session.endAt.isAfter(DateTime.now()),
          )
          .firstOrNull;
      if (selectedSessionId == null && activeSession != null) {
        selectedSessionId = activeSession.id;
        overlay = SmartParkingOverlay.receipt;
      }
      paymentMethods = snapshot.paymentMethods;
      account = snapshot.account;
      profileType = snapshot.account.preferredProfile;
      selectedVehicleId ??=
          vehicles.where((vehicle) => vehicle.isDefault).firstOrNull?.id ??
          vehicles.firstOrNull?.id;
      selectedZone ??= zones.firstOrNull;
    } catch (error) {
      debugPrint('Failed to load smart parking data: $error');
      errorMessage = error.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void open(SmartParkingOverlay next) {
    overlay = next;
    errorMessage = null;
    notifyListeners();
  }

  void closeOverlay() => open(SmartParkingOverlay.none);

  void selectZone(ParkingZone zone) {
    _startCommandKey = null;
    selectedZone = zone;
    durationMinutes = durationMinutes
        .clamp(15, zone.tariffRules.maxDurationMinutes)
        .toInt();
    overlay = SmartParkingOverlay.zoneInfo;
    notifyListeners();
  }

  void selectVehicle(String id) {
    _startCommandKey = null;
    selectedVehicleId = id;
    overlay = SmartParkingOverlay.duration;
    notifyListeners();
  }

  void setDuration(int minutes) {
    final limit = selectedZone?.tariffRules.maxDurationMinutes ?? 1440;
    durationMinutes = minutes.clamp(15, limit).toInt();
    _startCommandKey = null;
    notifyListeners();
  }

  void setFilter(SmartParkingFilter value) {
    filter = value;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value;
    overlay = SmartParkingOverlay.search;
    notifyListeners();
  }

  void toggleEv() {
    evOnly = !evOnly;
    if (evOnly) {
      filter = SmartParkingFilter.charging;
    } else if (filter == SmartParkingFilter.charging) {
      filter = SmartParkingFilter.all;
    }
    notifyListeners();
  }

  void dismissRecentSessions() {
    recentSessionsDismissed = true;
    notifyListeners();
  }

  void toggleRecentSessions() {
    recentSessionsExpanded = !recentSessionsExpanded;
    notifyListeners();
  }

  void setProfile(ParkingProfileType value) {
    profileType = value;
    _startCommandKey = null;
    notifyListeners();
  }

  Future<bool> saveVehicle(SmartVehicle vehicle) async {
    return _perform(() async {
      final saved = await repository.saveVehicle(vehicle);
      final index = vehicles.indexWhere((item) => item.id == saved.id);
      vehicles = index == -1
          ? [...vehicles, saved]
          : [
              for (var i = 0; i < vehicles.length; i++)
                if (i == index) saved else vehicles[i],
            ];
      if (vehicles.length == 1 || saved.isDefault) {
        await repository.setDefaultVehicle(saved.id);
        vehicles = [
          for (final item in vehicles)
            item.copyWith(isDefault: item.id == saved.id),
        ];
      }
      selectedVehicleId = saved.id;
      overlay = SmartParkingOverlay.vehicles;
    });
  }

  Future<bool> setDefaultVehicle(String id) => _perform(() async {
    await repository.setDefaultVehicle(id);
    vehicles = [
      for (final vehicle in vehicles)
        vehicle.copyWith(isDefault: vehicle.id == id),
    ];
  });

  Future<bool> removeVehicle(String id) async => _perform(() async {
    await repository.removeVehicle(id);
    vehicles = vehicles.where((item) => item.id != id).toList();
    if (selectedVehicleId == id) {
      selectedVehicleId =
          vehicles.where((item) => item.isDefault).firstOrNull?.id ??
          vehicles.firstOrNull?.id;
    }
  });

  Future<bool> startSession() async {
    pendingPaymentUrl = null;
    final zone = selectedZone;
    final vehicle = selectedVehicle;
    if (zone == null || vehicle == null) {
      errorMessage = 'vehicle';
      notifyListeners();
      return false;
    }
    final max = zone.tariffRules.maxDurationMinutes;
    if (durationMinutes > max) {
      errorMessage = 'Duration exceeds the tariff maximum.';
      notifyListeners();
      return false;
    }
    return _perform(() async {
      final result = await repository.startSession(
        idempotencyKey: _startCommandKey ??= _uuid.v4(),
        zoneId: zone.id,
        vehicleId: vehicle.id,
        profileType: profileType,
        durationMinutes: durationMinutes,
      );
      if (result.paymentUrl != null) {
        pendingPaymentUrl = result.paymentUrl;
        _startCommandKey = null;
        return;
      }
      final session = result.session;
      if (session == null) {
        throw StateError('The parking start response was empty.');
      }
      sessions = [session, ...sessions];
      selectedSessionId = session.id;
      _startCommandKey = null;
      overlay = SmartParkingOverlay.receipt;
    });
  }

  Future<bool> stopSession(String sessionId) async => _perform(() async {
    final session = await repository.stopSession(
      idempotencyKey: _keyFor('stop:$sessionId'),
      sessionId: sessionId,
    );
    _replaceSession(session);
    _commandKeys.remove('stop:$sessionId');
  });

  Future<bool> extendSession(String sessionId, int minutes) async =>
      _perform(() async {
        final session = await repository.extendSession(
          idempotencyKey: _keyFor('extend:$sessionId:$minutes'),
          sessionId: sessionId,
          additionalMinutes: minutes,
        );
        _replaceSession(session);
        _commandKeys.remove('extend:$sessionId:$minutes');
      });

  Future<bool> saveNote(String sessionId, String note) async => _perform(
    () => repository.saveSessionNote(sessionId, note).then((_) {
      final index = sessions.indexWhere((item) => item.id == sessionId);
      if (index != -1) {
        sessions[index] = sessions[index].copyWith(note: note.trim());
      }
    }),
  );

  Future<bool> setDefaultPayment(String id) async => _perform(() async {
    await repository.setDefaultPaymentMethod(id);
    paymentMethods = [
      for (final method in paymentMethods)
        method.copyWith(isDefault: method.id == id),
    ];
    final selected = paymentMethods
        .where((method) => method.id == id)
        .firstOrNull;
    if (selected != null && account != null) {
      account = account!.copyWith(preferredPaymentRail: selected.rail);
    }
  });

  Future<bool> addPaymentMethod({
    required PaymentRail rail,
    required PaymentScope scope,
  }) async => _perform(() async {
    final method = await repository.addPaymentMethod(rail: rail, scope: scope);
    if (!paymentMethods.any((item) => item.id == method.id)) {
      paymentMethods = [...paymentMethods, method];
    }
  });

  Future<bool> saveAccount(SmartParkingAccount value) async =>
      _perform(() async {
        await repository.saveAccount(value);
        account = value;
        profileType = value.preferredProfile;
      });

  String? takePendingPaymentUrl() {
    final value = pendingPaymentUrl;
    pendingPaymentUrl = null;
    return value;
  }

  Future<bool> emailReceipt(String sessionId, {String locale = 'en'}) async =>
      _perform(() => repository.sendReceipt(sessionId, locale: locale));

  void setSelectedSession(String id) {
    selectedSessionId = id;
    overlay = SmartParkingOverlay.receipt;
    notifyListeners();
  }

  void _replaceSession(SmartParkingSession updated) {
    sessions = [
      for (final item in sessions)
        if (item.id == updated.id) updated else item,
    ];
  }

  String _keyFor(String action) => _commandKeys.putIfAbsent(action, _uuid.v4);

  Future<bool> _perform(Future<void> Function() action) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (error) {
      debugPrint('Smart parking operation failed: $error');
      errorMessage = error.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
