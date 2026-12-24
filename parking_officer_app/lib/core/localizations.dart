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
  String get activityLogs => 'Activity logs';
  String get scans => 'Scans';
  String get activity => 'Activity';
  String get noScans => 'No scans recorded yet';
  String get noActionsLogged => 'No activity recorded yet';
  String get logsLoadFailed => 'Could not load logs';
  String get noAdditionalDetails => 'No additional details';
  String get retry => 'Retry';
  String get parkingSpaces => 'Parking spaces';
  String get activeSessions => 'Active Sessions';
  String get noActiveSessionsInZone => 'No active sessions in this zone';
  String get reserved => 'Reserved';
  String get unavailable => 'Unavailable';
  String parkingSlotType(String type) => switch (type.toLowerCase()) {
    'electric' => 'EV charging',
    'disabled' => 'Accessible',
    _ => 'Standard',
  };
  String get scanQr => 'SCAN QR';
  String get searchPlate => 'SEARCH PLATE';
  String get createGuestSession => 'CREATE SESSION (NON-APP USER)';
  String get searchVehiclePlate => 'Search Vehicle Plate';
  String get enterVehiclePlate => 'Enter vehicle plate';
  String slotState(String status) => switch (status.toLowerCase()) {
    'available' => available,
    'occupied' => occupied,
    'reserved' => reserved,
    'disabled' => unavailable,
    _ => status,
  };
  String slotOccupancy(int available, int occupied) =>
      '$available available · $occupied occupied';
}

class _EnglishLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'Space Officer';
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
  @override
  String get parkingSpaces => 'Parking spaces';
  @override
  String get activeSessions => 'Active Sessions';
  @override
  String get noActiveSessionsInZone => 'No active sessions in this zone';
  @override
  String get scanQr => 'SCAN QR';
  @override
  String get searchPlate => 'SEARCH PLATE';
  @override
  String get createGuestSession => 'CREATE SESSION (NON-APP USER)';
  @override
  String get searchVehiclePlate => 'Search Vehicle Plate';
  @override
  String get enterVehiclePlate => 'Enter vehicle plate';
  @override
  String slotState(String status) => switch (status.toLowerCase()) {
    'available' => available,
    'occupied' => occupied,
    'reserved' => 'Reserved',
    'disabled' => 'Unavailable',
    _ => status,
  };
  @override
  String slotOccupancy(int available, int occupied) =>
      '$available available · $occupied occupied';
}

class _SwahiliLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'Space Officer';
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
  String get appTitle => 'Space Officer';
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
  String get appTitle => 'Space Officer';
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
  String get appTitle => 'Space Officer';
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
  String get activityLogs => 'Aktivitätsprotokolle';
  @override
  String get scans => 'Scans';
  @override
  String get activity => 'Aktivität';
  @override
  String get noScans => 'Noch keine Scans erfasst';
  @override
  String get noActionsLogged => 'Noch keine Aktivitäten erfasst';
  @override
  String get logsLoadFailed => 'Protokolle konnten nicht geladen werden';
  @override
  String get noAdditionalDetails => 'Keine weiteren Details';
  @override
  String get retry => 'Erneut versuchen';
  @override
  String get parkingSpaces => 'Parkplätze';
  @override
  String get activeSessions => 'Aktive Sitzungen';
  @override
  String get noActiveSessionsInZone => 'Keine aktiven Sitzungen in dieser Zone';
  @override
  String get reserved => 'Reserviert';
  @override
  String get unavailable => 'Nicht verfügbar';
  @override
  String parkingSlotType(String type) => switch (type.toLowerCase()) {
    'electric' => 'E-Laden',
    'disabled' => 'Barrierefrei',
    _ => 'Standard',
  };
  @override
  String get scanQr => 'QR-CODE SCANNEN';
  @override
  String get searchPlate => 'KENNZEICHEN SUCHEN';
  @override
  String get createGuestSession => 'SITZUNG OHNE APP ERSTELLEN';
  @override
  String get searchVehiclePlate => 'Kennzeichen suchen';
  @override
  String get enterVehiclePlate => 'Kennzeichen eingeben';
  @override
  String slotState(String status) => switch (status.toLowerCase()) {
    'available' => available,
    'occupied' => occupied,
    'reserved' => reserved,
    'disabled' => unavailable,
    _ => status,
  };
  @override
  String slotOccupancy(int available, int occupied) =>
      '$available verfügbar · $occupied belegt';
}

// Arabic Localizations
class _ArabicLocalizations extends AppLocalizations {
  @override
  String get appTitle => 'Space Officer';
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
