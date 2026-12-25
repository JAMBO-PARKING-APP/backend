// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parking_user_app/core/widgets/duration_knob.dart';
import 'package:parking_user_app/core/providers/connectivity_provider.dart';
import 'package:parking_user_app/core/settings_provider.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/main.dart';
import 'package:parking_user_app/features/parking/models/parking_session_model.dart';
import 'package:parking_user_app/features/parking/models/zone_model.dart';
import 'package:parking_user_app/features/smart_parking/models/smart_parking_models.dart';
import 'package:parking_user_app/features/smart_parking/providers/smart_parking_controller.dart';
import 'package:parking_user_app/features/smart_parking/services/smart_parking_repository.dart';
import 'package:parking_user_app/features/smart_parking/screens/smart_parking_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _localizedApp(Widget home, {Locale locale = const Locale('en')}) =>
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('de')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  test('language setting accepts only English and German', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await Future<void>.delayed(Duration.zero);

    await settings.setLanguage(const Locale('de'));

    expect(settings.currentLocale.languageCode, 'de');
    expect(settings.hasSelectedLanguage, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getString('selected_language'),
      'de',
    );
    await expectLater(
      settings.setLanguage(const Locale('fr')),
      throwsArgumentError,
    );
    expect(SettingsProvider.languageNames.keys, containsAll(['en', 'de']));
    settings.dispose();
  });

  test('localization delegate supports only English and German', () {
    expect(AppLocalizations.delegate.isSupported(const Locale('en')), isTrue);
    expect(AppLocalizations.delegate.isSupported(const Locale('de')), isTrue);
    expect(AppLocalizations.delegate.isSupported(const Locale('fr')), isFalse);
  });

  test('authentication and duration copy is localized in German', () async {
    final l10n = await AppLocalizations.load(const Locale('de'));

    expect(l10n.welcomeBack, 'Willkommen zurück');
    expect(l10n.countryCallingCode, 'Land / Vorwahl');
    expect(l10n.passwordLabel, 'Passwort');
    expect(l10n.createAccount, 'Konto erstellen');
    expect(l10n.setParkingTime, 'Parkdauer festlegen');
    expect(l10n.invalidDurationRange(15, 180), contains('zwischen 15 und 180'));
  });

  test(
    'demo parking commands are idempotent and enforce tariff caps',
    () async {
      final repository = DemoSmartParkingRepository();
      final snapshot = await repository.load();
      final zone = snapshot.zones.first;
      final vehicle = snapshot.vehicles.first;
      final started = await repository.startSession(
        idempotencyKey: 'request-start-1',
        zoneId: zone.id,
        vehicleId: vehicle.id,
        profileType: ParkingProfileType.private,
        durationMinutes: 60,
      );
      final retried = await repository.startSession(
        idempotencyKey: 'request-start-1',
        zoneId: zone.id,
        vehicleId: vehicle.id,
        profileType: ParkingProfileType.private,
        durationMinutes: 60,
      );

      final startedSession = started.session!;
      expect(retried.session!.id, startedSession.id);
      expect((await repository.load()).sessions, hasLength(2));
      final extended = await repository.extendSession(
        idempotencyKey: 'request-extend-1',
        sessionId: startedSession.id,
        additionalMinutes: 15,
      );
      final extendedRetry = await repository.extendSession(
        idempotencyKey: 'request-extend-1',
        sessionId: startedSession.id,
        additionalMinutes: 15,
      );
      expect(extendedRetry.endAt, extended.endAt);
      expect(extendedRetry.pricing.total, extended.pricing.total);
      final stopped = await repository.stopSession(
        idempotencyKey: 'request-stop-1',
        sessionId: startedSession.id,
      );
      final stopRetry = await repository.stopSession(
        idempotencyKey: 'request-stop-1',
        sessionId: startedSession.id,
      );
      expect(stopRetry.status, stopped.status);
      expect(stopRetry.status, ParkingSessionStatus.stopped);
      await expectLater(
        repository.startSession(
          idempotencyKey: 'request-start-too-long',
          zoneId: zone.id,
          vehicleId: vehicle.id,
          profileType: ParkingProfileType.private,
          durationMinutes: zone.tariffRules.maxDurationMinutes + 1,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'smart parking controller routes through one overlay at a time',
    () async {
      final controller = SmartParkingController(DemoSmartParkingRepository());
      await controller.load();

      controller.open(SmartParkingOverlay.drawer);
      controller.setQuery('garage');
      expect(controller.overlay, SmartParkingOverlay.search);
      expect(controller.visibleZones, hasLength(1));

      controller.selectZone(controller.visibleZones.single);
      expect(controller.overlay, SmartParkingOverlay.zoneInfo);
      controller.open(SmartParkingOverlay.vehicles);
      controller.selectVehicle(controller.vehicles.last.id);
      expect(controller.overlay, SmartParkingOverlay.duration);
      controller.dispose();
    },
  );

  test('active smart parking opens directly to the live session', () async {
    final repository = DemoSmartParkingRepository();
    final snapshot = await repository.load();
    final started = await repository.startSession(
      idempotencyKey: 'active-session-on-load',
      zoneId: snapshot.zones.first.id,
      vehicleId: snapshot.vehicles.first.id,
      profileType: ParkingProfileType.private,
      durationMinutes: 60,
    );
    final controller = SmartParkingController(repository);

    await controller.load();

    expect(controller.selectedSessionId, started.session!.id);
    expect(controller.overlay, SmartParkingOverlay.receipt);
    controller.dispose();
  });

  testWidgets('smart parking drawer opens a localized activity overlay', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _localizedApp(
        SmartParkingScreen(repository: DemoSmartParkingRepository()),
        locale: const Locale('de'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Interaktive Demo'), findsNothing);
    await tester.tap(find.byTooltip('Konto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktivität'));
    await tester.pumpAndSettle();

    expect(find.text('Aktivität'), findsOneWidget);
    expect(find.text('Friedrichstraße'), findsOneWidget);
  });

  testWidgets('duration knob accepts a validated manual time', (
    WidgetTester tester,
  ) async {
    int? changedMinutes;
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: DurationKnob(
            minutes: 60,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('SET EXACT TIME'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a value from 1 to 180.'), findsOneWidget);
    expect(changedMinutes, isNull);

    await tester.enterText(find.byType(TextField), '75');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(changedMinutes, 75);
  });

  testWidgets('one tap on the dial changes parking duration', (
    WidgetTester tester,
  ) async {
    int? changedMinutes;
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: DurationKnob(
            minutes: 60,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    final dial = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SizedBox && widget.width == 224 && widget.height == 224,
      ),
    );
    await tester.tapAt(dial.center + const Offset(96, 0));

    expect(changedMinutes, 150);
  });

  testWidgets('dragging the dial continuously adjusts duration', (
    WidgetTester tester,
  ) async {
    int? changedMinutes;
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: DurationKnob(
            minutes: 60,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    final dial = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SizedBox && widget.width == 224 && widget.height == 224,
      ),
    );
    await tester.dragFrom(
      dial.center + const Offset(96, 0),
      const Offset(-96, -96),
    );

    expect(changedMinutes, 91);
  });

  testWidgets('duration steppers adjust in five-minute increments', (
    WidgetTester tester,
  ) async {
    int? changedMinutes;
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: DurationKnob(
            minutes: 60,
            minMinutes: 15,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Add 5 minutes'));

    expect(changedMinutes, 65);

    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: DurationKnob(
            minutes: 15,
            minMinutes: 15,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );
    final reduceButton = find.ancestor(
      of: find.byIcon(Icons.remove_rounded),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(reduceButton).onPressed, isNull);
  });

  testWidgets('parking duration dial rejects times under fifteen minutes', (
    WidgetTester tester,
  ) async {
    int? changedMinutes;
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: DurationKnob(
            minutes: 15,
            minMinutes: 15,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('SET EXACT TIME'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '10');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a value from 15 to 180.'), findsOneWidget);
    expect(changedMinutes, isNull);
  });

  test('zone payload preserves its local currency and reservation rules', () {
    final hotel = Zone.fromJson({
      'id': 'hotel-zone',
      'name': 'Berlin Hotel',
      'zone_type': 'private',
      'supports_reservations': true,
      'latitude': 52.52,
      'longitude': 13.405,
      'radius_meters': 250,
      'currency': 'EUR',
      'currency_symbol': '€',
      'description': 'Garage below the hotel.',
      'slots': [
        {
          'id': 'slot-1',
          'slot_code': 'A-01',
          'status': 'available',
          'slot_type': 'electric',
        },
      ],
    });
    final publicPaidZone = Zone.fromJson({
      'id': 'paid-zone',
      'name': 'Berlin Street Parking',
      'zone_type': 'company',
      'supports_reservations': true,
      'latitude': 52.52,
      'longitude': 13.405,
      'currency': 'EUR',
      'currency_symbol': '€',
    });

    expect(hotel.isReservable, isTrue);
    expect(hotel.radiusMeters, 250);
    expect(hotel.currencyCode, 'EUR');
    expect(hotel.currencySymbol, '€');
    expect(hotel.description, 'Garage below the hotel.');
    expect(hotel.slots.single.code, 'A-01');
    expect(hotel.slots.single.isAvailable, isTrue);
    expect(publicPaidZone.isReservable, isTrue);
  });

  test('parking session payload exposes rate and extension limit', () {
    final session = ParkingSession.fromJson({
      'id': 'session-1',
      'vehicle_plate': 'ABC123',
      'start_time': '2026-12-22T10:00:00Z',
      'planned_end_time': '2026-12-22T11:00:00Z',
      'duration_minutes': 60,
      'estimated_cost': '7.50',
      'status': 'active',
      'can_extend': true,
      'hourly_rate': '7.50',
      'max_duration_hours': 4,
      'currency': 'EUR',
      'currency_symbol': '€',
      'qr_code_data': 'SPACEPARK:session-1',
    });

    expect(session.hourlyRate, 7.5);
    expect(session.maxDurationHours, 4);
    expect(session.canExtend, isTrue);
    expect(session.currencyCode, 'EUR');
    expect(session.qrCodeData, 'SPACEPARK:session-1');
  });

  testWidgets('user app root can be built', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ],
        child: const SpaceUserApp(),
      ),
    );
    await tester.pump();
    expect(find.byType(SpaceUserApp), findsOneWidget);
  });
}
