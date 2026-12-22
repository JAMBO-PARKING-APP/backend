import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

abstract class AppLocalizations {
  const AppLocalizations();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(
      _getLocalization(locale.languageCode),
    );
  }

  static AppLocalizations _getLocalization(String languageCode) {
    switch (languageCode) {
      case 'sw':
        return _SwahiliLocalizations();
      case 'fr':
        return _FrenchLocalizations();
      case 'es':
        return _SpanishLocalizations();
      case 'de':
        return _GermanLocalizations();
      case 'ar':
        return _ArabicLocalizations();
      case 'en':
      default:
        return _EnglishLocalizations();
    }
  }

  String get appTitle;
  String get zones;
  String get scan;
  String get search;
  String get chat;
  String get history;
  String get profile;
  String get logout;
  String get zoneMonitor;
  String get dailyScans;
  String get dailyViolations;
  String get online;
  String get offline;
  String get activeZones;
  String get refresh;
  String get noActiveZones;
  String get officerStatus;
  String get goOnline;
  String get goOffline;
  String get zoneCode;
  String get full;
  String get occupied;
  String get available;
  String get total;
  String get quickActions;
  String get owner;
  String get phone;
  String get noActiveSession;

  String get explore => 'Explore';
  String get walletTab => 'Wallet';
  String get sessionsTitle => 'My parking sessions';
  String get noSessions => 'No sessions yet';
  String get sessionsEmptyMessage =>
      'Your active and completed parking sessions will appear here.';
  String get findParking => 'Find parking';
  String get searchZonesHint => 'Search a zone or city';
  String get myLocation => 'My location';
  String get locating => 'Locating';
  String get map => 'Map';
  String get list => 'List';
  String get parkingZones => 'Parking zones';
  String get nearestParking => 'Nearest parking';
  String get noParkingZones => 'No parking zones found';
  String get reservationsTitle => 'Reservations';
  String get reserveParking => 'Reserve parking';
  String get reservationUnavailable =>
      'Reservations are available at participating hotels, private lots, and event zones.';
  String get reservationConfirmed => 'Reservation confirmed';
  String get reservationPending => 'Reservation request received';
  String get reservationConfirmationSent =>
      'A confirmation was sent to your notifications.';
  String get chooseZone => 'Zone';
  String get chooseVehicle => 'Vehicle';
  String get parkingDuration => 'Parking duration';
  String get estimatedTotal => 'Estimated total';
  String get cancel => 'Cancel';
  String get create => 'Create';
  String get pay => 'Pay';
  String get start => 'Start';
  String get walletPayments => 'Wallet & payments';
  String get savedPaymentMethods => 'Saved payment methods';
  String get noSavedPaymentMethods => 'No saved payment methods yet.';
  String get setAsDefault => 'Set as default';
  String get removePaymentMethod => 'Remove payment method';
  String get recentTransactions => 'Recent transactions';
  String get invoices => 'Invoices';
  String get noInvoices => 'No invoices available yet.';
  String get downloadInvoice => 'Download invoice';
  String get saveInvoiceHint =>
      'Choose Save to Files or another destination to keep this invoice.';
  String get parkingPass => 'Parking pass';
  String get parkingAmount => 'Parking amount';
  String get started => 'Started';
  String get timeRemaining => 'Time remaining';
  String get ended => 'Ended';
  String get showPassToOfficer => 'Show this QR code to the parking officer';
  String get inactivePass => 'This pass is no longer active';
}

class _EnglishLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'SPACE';
  @override
  String get zones => 'Zones';
  @override
  String get scan => 'Scan';
  @override
  String get search => 'Search';
  @override
  String get chat => 'Chat';
  @override
  String get history => 'History';
  @override
  String get profile => 'Profile';
  @override
  String get logout => 'Logout';
  @override
  String get zoneMonitor => 'Zone Monitor';
  @override
  String get dailyScans => 'Daily Scans';
  @override
  String get dailyViolations => 'Violations';
  @override
  String get online => 'ONLINE';
  @override
  String get offline => 'OFFLINE';
  @override
  String get activeZones => 'Active Zones';
  @override
  String get refresh => 'Refresh';
  @override
  String get noActiveZones => 'No active zones found.';
  @override
  String get officerStatus => 'Officer Status';
  @override
  String get goOnline => 'Go Online';
  @override
  String get goOffline => 'Go Offline';
  @override
  String get zoneCode => 'Zone Code';
  @override
  String get full => 'Full';
  @override
  String get occupied => 'Occupied';
  @override
  String get available => 'Available';
  @override
  String get total => 'Total';
  @override
  String get quickActions => 'Quick Actions';
  @override
  String get owner => 'Owner';
  @override
  String get phone => 'Phone';
  @override
  String get noActiveSession => 'No Active Session';
}

class _SwahiliLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'SPACE';
  @override
  String get zones => 'Maeneo';
  @override
  String get scan => 'Skena';
  @override
  String get search => 'Tafuta';
  @override
  String get chat => 'Mazungumzo';
  @override
  String get history => 'Historia';
  @override
  String get profile => 'Wasifu';
  @override
  String get logout => 'Toka';
  @override
  String get zoneMonitor => 'Ufuatiliaji wa Maeneo';
  @override
  String get dailyScans => 'Skena za Leo';
  @override
  String get dailyViolations => 'Ukiukaji';
  @override
  String get online => 'UKO MTANDAONI';
  @override
  String get offline => 'HAUKO MTANDAONI';
  @override
  String get activeZones => 'Maeneo Yanayotumika';
  @override
  String get refresh => 'Refresh';
  @override
  String get noActiveZones => 'Hakuna maeneo yanayotumika.';
  @override
  String get officerStatus => 'Hali ya Ofisa';
  @override
  String get goOnline => 'Ingia Mtandaoni';
  @override
  String get goOffline => 'Toka Mtandaoni';
  @override
  String get zoneCode => 'Nambari ya Eneo';
  @override
  String get full => 'Imejaa';
  @override
  String get occupied => 'Imetumika';
  @override
  String get available => 'Inapatikana';
  @override
  String get total => 'Jumla';
  @override
  String get quickActions => 'Hatua za Haraka';
  @override
  String get owner => 'Mmiliki';
  @override
  String get phone => 'Simu';
  @override
  String get noActiveSession => 'Hakuna Kipindi Amilifu';
}

class _FrenchLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'SPACE';
  @override
  String get zones => 'Zones';
  @override
  String get scan => 'Scanner';
  @override
  String get search => 'Recherche';
  @override
  String get chat => 'Chat';
  @override
  String get history => 'Histoire';
  @override
  String get profile => 'Profil';
  @override
  String get logout => 'Déconnexion';
  @override
  String get zoneMonitor => 'Moniteur de Zone';
  @override
  String get dailyScans => 'Scans Quotidiens';
  @override
  String get dailyViolations => 'Violations';
  @override
  String get online => 'EN LIGNE';
  @override
  String get offline => 'HORS LIGNE';
  @override
  String get activeZones => 'Zones Actives';
  @override
  String get refresh => 'Rafraîchir';
  @override
  String get noActiveZones => 'Aucune zone active trouvée.';
  @override
  String get officerStatus => 'Statut de l\'officier';
  @override
  String get goOnline => 'Aller en ligne';
  @override
  String get goOffline => 'Aller hors ligne';
  @override
  String get zoneCode => 'Code de zone';
  @override
  String get full => 'Plein';
  @override
  String get occupied => 'Occupé';
  @override
  String get available => 'Disponible';
  @override
  String get total => 'Total';
  @override
  String get quickActions => 'Actions Rapides';
  @override
  String get owner => 'Propriétaire';
  @override
  String get phone => 'Téléphone';
  @override
  String get noActiveSession => 'Aucune Session Active';
}

class _SpanishLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'SPACE';
  @override
  String get zones => 'Zonas';
  @override
  String get scan => 'Escanear';
  @override
  String get search => 'Buscar';
  @override
  String get chat => 'Chat';
  @override
  String get history => 'Historia';
  @override
  String get profile => 'Perfil';
  @override
  String get logout => 'Cerrar Sesión';
  @override
  String get zoneMonitor => 'Monitor de Zona';
  @override
  String get dailyScans => 'Escaneos Diarios';
  @override
  String get dailyViolations => 'Violaciones';
  @override
  String get online => 'EN LÍNEA';
  @override
  String get offline => 'FUERA DE LÍNEA';
  @override
  String get activeZones => 'Zonas Activas';
  @override
  String get refresh => 'Refrescar';
  @override
  String get noActiveZones => 'No se encontraron zonas activas.';
  @override
  String get officerStatus => 'Estado del Oficial';
  @override
  String get goOnline => 'Ponerse en línea';
  @override
  String get goOffline => 'Salir de línea';
  @override
  String get zoneCode => 'Código de zona';
  @override
  String get full => 'Lleno';
  @override
  String get occupied => 'Ocupado';
  @override
  String get available => 'Disponible';
  @override
  String get total => 'Total';
  @override
  String get quickActions => 'Acciones Rápidas';
  @override
  String get owner => 'Dueño';
  @override
  String get phone => 'Teléfono';
  @override
  String get noActiveSession => 'Sin Sesión Activa';
}

// German Localizations
class _GermanLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'SPACE';
  @override
  String get zones => 'Zonen';
  @override
  String get scan => 'Scannen';
  @override
  String get search => 'Suchen';
  @override
  String get chat => 'Chat';
  @override
  String get history => 'Verlauf';
  @override
  String get profile => 'Profil';
  @override
  String get logout => 'Abmelden';
  @override
  String get zoneMonitor => 'Zonen-Monitor';
  @override
  String get dailyScans => 'Tägliche Scans';
  @override
  String get dailyViolations => 'Verstöße';
  @override
  String get online => 'ONLINE';
  @override
  String get offline => 'OFFLINE';
  @override
  String get activeZones => 'Aktive Zonen';
  @override
  String get refresh => 'Aktualisieren';
  @override
  String get noActiveZones => 'Keine aktiven Zonen gefunden.';
  @override
  String get officerStatus => 'Offiziersstatus';
  @override
  String get goOnline => 'Online gehen';
  @override
  String get goOffline => 'Offline gehen';
  @override
  String get zoneCode => 'Zonencode';
  @override
  String get full => 'Voll';
  @override
  String get occupied => 'Besetzt';
  @override
  String get available => 'Verfügbar';
  @override
  String get total => 'Gesamt';
  @override
  String get quickActions => 'Schnellaktionen';
  @override
  String get owner => 'Besitzer';
  @override
  String get phone => 'Telefon';
  @override
  String get noActiveSession => 'Keine aktive Sitzung';
  @override
  String get explore => 'Entdecken';
  @override
  String get walletTab => 'Wallet';
  @override
  String get sessionsTitle => 'Meine Parksitzungen';
  @override
  String get noSessions => 'Noch keine Sitzungen';
  @override
  String get sessionsEmptyMessage =>
      'Aktive und abgeschlossene Parksitzungen erscheinen hier.';
  @override
  String get findParking => 'Parkplatz finden';
  @override
  String get searchZonesHint => 'Zone oder Stadt suchen';
  @override
  String get myLocation => 'Mein Standort';
  @override
  String get locating => 'Standort wird gesucht';
  @override
  String get map => 'Karte';
  @override
  String get list => 'Liste';
  @override
  String get parkingZones => 'Parkzonen';
  @override
  String get nearestParking => 'Nächstgelegene Parkplätze';
  @override
  String get noParkingZones => 'Keine Parkzonen gefunden';
  @override
  String get reservationsTitle => 'Reservierungen';
  @override
  String get reserveParking => 'Parkplatz reservieren';
  @override
  String get reservationUnavailable =>
      'Reservierungen sind bei teilnehmenden Hotels, privaten Parkplätzen und Veranstaltungsorten möglich.';
  @override
  String get reservationConfirmed => 'Reservierung bestätigt';
  @override
  String get reservationPending => 'Reservierungsanfrage erhalten';
  @override
  String get reservationConfirmationSent =>
      'Eine Bestätigung wurde an Ihre Benachrichtigungen gesendet.';
  @override
  String get chooseZone => 'Zone';
  @override
  String get chooseVehicle => 'Fahrzeug';
  @override
  String get parkingDuration => 'Parkdauer';
  @override
  String get estimatedTotal => 'Geschätzter Gesamtbetrag';
  @override
  String get cancel => 'Abbrechen';
  @override
  String get create => 'Erstellen';
  @override
  String get pay => 'Bezahlen';
  @override
  String get start => 'Starten';
  @override
  String get walletPayments => 'Wallet und Zahlungen';
  @override
  String get savedPaymentMethods => 'Gespeicherte Zahlungsmethoden';
  @override
  String get noSavedPaymentMethods =>
      'Noch keine gespeicherten Zahlungsmethoden.';
  @override
  String get setAsDefault => 'Als Standard festlegen';
  @override
  String get removePaymentMethod => 'Zahlungsmethode entfernen';
  @override
  String get recentTransactions => 'Letzte Transaktionen';
  @override
  String get invoices => 'Rechnungen';
  @override
  String get noInvoices => 'Noch keine Rechnungen verfügbar.';
  @override
  String get downloadInvoice => 'Rechnung herunterladen';
  @override
  String get saveInvoiceHint =>
      'Wählen Sie „In Dateien sichern“ oder ein anderes Ziel, um die Rechnung zu speichern.';
  @override
  String get parkingPass => 'Parkschein';
  @override
  String get parkingAmount => 'Parkgebühr';
  @override
  String get started => 'Beginn';
  @override
  String get timeRemaining => 'Verbleibende Zeit';
  @override
  String get ended => 'Beendet';
  @override
  String get showPassToOfficer => 'Zeigen Sie diesen QR-Code dem Parkwächter';
  @override
  String get inactivePass => 'Dieser Parkschein ist nicht mehr gültig';
}

// Arabic Localizations
class _ArabicLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'SPACE';
  @override
  String get zones => 'المناطق';
  @override
  String get scan => 'مسح';
  @override
  String get search => 'بحث';
  @override
  String get chat => 'محادثة';
  @override
  String get history => 'السجل';
  @override
  String get profile => 'الملف الشخصي';
  @override
  String get logout => 'تسجيل الخروج';
  @override
  String get zoneMonitor => 'مراقب المنطقة';
  @override
  String get dailyScans => 'المسحات اليومية';
  @override
  String get dailyViolations => 'المخالفات';
  @override
  String get online => 'متصل';
  @override
  String get offline => 'غير متصل';
  @override
  String get activeZones => 'المناطق النشطة';
  @override
  String get refresh => 'تحديث';
  @override
  String get noActiveZones => 'لم يتم العثور على مناطق نشطة.';
  @override
  String get officerStatus => 'حالة الضابط';
  @override
  String get goOnline => 'اتصال';
  @override
  String get goOffline => 'قطع الاتصال';
  @override
  String get zoneCode => 'رمز المنطقة';
  @override
  String get full => 'ممتلئ';
  @override
  String get occupied => 'مشغول';
  @override
  String get available => 'متاح';
  @override
  String get total => 'الإجمالي';
  @override
  String get quickActions => 'إجراءات سريعة';
  @override
  String get owner => 'المالك';
  @override
  String get phone => 'الهاتف';
  @override
  String get noActiveSession => 'لا توجد جلسة نشطة';
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();
  @override
  bool isSupported(Locale locale) =>
      ['en', 'sw', 'fr', 'es', 'de', 'ar'].contains(locale.languageCode);
  @override
  Future<AppLocalizations> load(Locale locale) => AppLocalizations.load(locale);
  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
