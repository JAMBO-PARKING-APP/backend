// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parking_user_app/core/widgets/duration_knob.dart';
import 'package:parking_user_app/core/providers/connectivity_provider.dart';
import 'package:parking_user_app/core/settings_provider.dart';
import 'package:parking_user_app/main.dart';
import 'package:parking_user_app/features/parking/models/zone_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('language setting accepts and persists non-French locales', () async {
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
    settings.dispose();
  });

  testWidgets('duration knob accepts a validated manual time', (
    WidgetTester tester,
  ) async {
    int? changedMinutes;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DurationKnob(
            minutes: 60,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('TAP TO EDIT'));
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
      MaterialApp(
        home: Scaffold(
          body: DurationKnob(
            minutes: 60,
            maxMinutes: 180,
            onChanged: (value) => changedMinutes = value,
          ),
        ),
      ),
    );

    final dial = tester.getRect(find.byType(DurationKnob));
    await tester.tapAt(dial.center + const Offset(96, 0));

    expect(changedMinutes, 150);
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
    expect(publicPaidZone.isReservable, isFalse);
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
