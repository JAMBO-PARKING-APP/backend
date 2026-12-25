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
      case 'de':
        return _GermanLocalizations();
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
  String get mapAvailableParking => 'Available parking';
  String get mapMatchingZones => 'Matching parking zones';
  String get mapSearchResults => 'Search results';
  String get mapNearbyHint => 'Find parking close to your current location.';
  String get mapDistanceHint => 'Turn on location to see distances to parking.';
  String get mapShowAllZones => 'Show all zones';
  String get mapListView => 'List view';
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
  String get chooseVehiclePrompt => 'Which vehicle are you parking?';
  String get vehicleCheckHint =>
      'Choose the plate that will be checked at this location.';
  String get chooseParkingTime => 'Choose parking time';
  String get reviewParking => 'Review parking';
  String get readyToPark => 'Ready to park?';
  String get reviewParkingHint =>
      'Check your vehicle, end time and payment before starting.';
  String get endsAround => 'Ends around';
  String get walletPayment => 'Payment · Wallet';
  String get balanceCheckedOnStart =>
      'Balance will be checked when parking starts';
  String get manageVehicles => 'Add or manage vehicles';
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
  String get chooseLanguage => 'Choose your language';
  String get languageCanChange =>
      'You can change this later from your profile.';
  String get smartParking => 'Smart parking';
  String get smartParkingTab => 'Smart';
  String get standardParking => 'Standard parking';
  String get demoWorkspace => 'Smart parking';
  String get demoNotice => 'This option is currently unavailable';
  String get mapDiscovery => 'Discover parking';
  String get streetParking => 'Street';
  String get garages => 'Garages';
  String get charging => 'Charging';
  String get chargingOverlay => 'EV charging';
  String get searchNearby => 'Search zones, garages, or operators';
  String get nearbyZones => 'Nearby parking';
  String get recentSessions => 'Recent sessions';
  String get showMore => 'Show more';
  String get showLess => 'Show less';
  String get dismiss => 'Dismiss';
  String get locationLocked => 'Zone detected';
  String get locationUncertain => 'Location accuracy is limited';
  String get locationDisclaimer => 'Confirm the zone code before you start.';
  String get zoomInToSeeZones => 'Zoom in to see parking zones';
  String get showNearbyZones => 'Show nearby zones';
  String get noMatchingZones => 'No matching parking found';
  String get zoneInformation => 'Zone information';
  String get operator => 'Operator';
  String get tariff => 'Tariff';
  String get maxDuration => 'Maximum duration';
  String get selectVehicle => 'Select vehicle';
  String get addVehicle => 'Add vehicle';
  String get editVehicle => 'Edit vehicle';
  String get vehicleCountry => 'Country';
  String get licensePlate => 'License plate';
  String get district => 'District / region';
  String get nickname => 'Nickname (optional)';
  String get setDefaultVehicle => 'Set as default';
  String get expressPay => 'Express pay';
  String get expressPayHelp =>
      'Allow operator camera recognition to start or stop parking.';
  String get rentalVehicle => 'Temporary / rental vehicle';
  String get rentalVehicleHelp => 'Mark a short-term or rental vehicle.';
  String get evMode => 'Electric vehicle';
  String get evModeHelp => 'Prioritize compatible charging locations.';
  String get vehicleRequiredFields =>
      'Enter a valid plate and region to continue.';
  String get vehicleAlreadyExists => 'This plate is already saved.';
  String get saveVehicle => 'Save vehicle';
  String get durationDialTitle => 'Choose duration';
  String get dragToAdjust => 'Drag the dial or use the controls';
  String get continueParking => 'Continue';
  String get reviewAndStart => 'Review and start';
  String get billingProfile => 'Billing profile';
  String get privateProfile => 'Private';
  String get businessProfile => 'Business';
  String get paymentRail => 'Payment method';
  String get demoWallet => 'Wallet';
  String get sessionStarted => 'Parking session started';
  String get sessionStopped => 'Parking session stopped';
  String get activity => 'Activity';
  String get receipt => 'Receipt overview';
  String get parkingWindow => 'Parking window';
  String get serviceFee => 'Service fee';
  String get baseFare => 'Parking fare';
  String get sessionNote => 'Session note';
  String get saveNote => 'Save note';
  String get emailReceipt => 'Email receipt';
  String get receiptQueued => 'Receipt email queued (demo).';
  String get receiptSent => 'Receipt sent to your email.';
  String sessionEndsAt(String time) => 'Ends at $time';
  String get account => 'Account';
  String get payments => 'Payments';
  String get vehicles => 'Vehicles';
  String get notifications => 'Notifications';
  String get subscriptions => 'Subscriptions';
  String get permits => 'Permits';
  String get inbox => 'Inbox';
  String get helpAndSupport => 'Help & support';
  String get profileDetails => 'Profile details';
  String get name => 'Name';
  String get email => 'Email';
  String get address => 'Address';
  String get emailUnverified => 'Email not verified';
  String get verifyEmail => 'Verify email';
  String get credits => 'Credits';
  String get promotions => 'Promotions';
  String get legalAndVignettes => 'Legal & vignettes';
  String get deleteAccount => 'Delete account';
  String get deleteAccountConfirm => 'Delete account permanently?';
  String get deleteAccountSecondConfirm => 'This cannot be undone. Continue?';
  String get confirm => 'Confirm';
  String get back => 'Back';
  String get close => 'Close';
  String get ok => 'OK';
  String get noVehicles => 'No vehicles saved yet.';
  String get vehicleLoadFailed =>
      'Could not load your vehicles. Please try again.';
  String get searchFailed => 'Search failed. Please try again.';
  String get operationFailed =>
      'That action could not be completed. Please try again.';
  String get tariffLimitReached =>
      'The selected duration exceeds this tariff limit.';
  String get activeSession => 'Active session';
  String get startSession => 'Start session';
  String get stopSession => 'Stop session';
  String get garage => 'Garage';
  String get evOperator => 'EV operator';
  String get requestSupport => 'Contact support';
  String get removeVehicle => 'Remove vehicle';
  String get saveChanges => 'Save changes';
  String get supported => 'Supported';
  String get notSupported => 'Not supported';
  String get freeMinutes => 'free';
  String get minuteAbbrev => 'min';
  String get hourAbbrev => 'h';
  String get fiveMinutes => '5 min';
  String get creditOrDebitCard => 'Credit / debit card';
  String get applePay => 'Apple Pay';
  String get klarna => 'Klarna';
  String get directDebit => 'Direct debit';
  String get paypal => 'PayPal';
  String get locationPermissionUnavailable =>
      'Location is unavailable. Enable location access to recenter the map.';
  String get locationServicesDisabled =>
      'Turn on Location Services in your device settings to continue.';
  String get locationFixUnavailable =>
      'Could not get a reliable location fix. Move outdoors and try again.';
  String get locationPermissionDenied =>
      'Location permission was denied. You can search for a zone instead.';
  String get reduceDuration => 'Reduce by 5 minutes';
  String get increaseDuration => 'Add 5 minutes';
  String get vehicleMinimumRequired => 'Keep at least one vehicle saved.';
  String get noVehicleSelected => 'Select a vehicle before continuing.';
  String get savedSuccessfully => 'Changes saved.';
  String get endsAt => 'Ends at';
  String get extendSession => 'Extend by 15 minutes';
  String get demoProfile => 'Demo driver';
  String get removeVehicleConfirm => 'Remove this vehicle?';

  String get welcomeBack => 'Welcome back';
  String get loginSubtitle =>
      'Find parking, manage your sessions and keep every trip moving.';
  String get countriesUnavailable => 'Countries are unavailable.';
  String get retry => 'Retry';
  String get countryCallingCode => 'Country / calling code';
  String get phoneNumber => 'Phone number';
  String get phoneNumberHint => '7XXXXXXXX';
  String get validPhoneNumber => 'Enter a valid phone number';
  String get passwordLabel => 'Password';
  String get passwordRequired => 'Enter your password';
  String get signIn => 'Sign in';
  String get newHere => 'New here?';
  String get createAccount => 'Create account';
  String get loadCountryBeforeLogin => 'Load a country before signing in.';
  String get loginFailed => 'Login failed';
  String get createYourAccount => 'Create your account';
  String get accountCreateSubtitle =>
      'A few details are all you need to get started.';
  String get parkSmarter => 'PARK SMARTER';
  String get tripStartsHere => 'Your next trip starts here';
  String get appLanguage => 'App language';
  String get firstName => 'First name';
  String get lastName => 'Last name';
  String get requiredField => 'Required';
  String get noCountriesWithPhoneCodes =>
      'No countries with phone codes are available.';
  String get retryLoadingCountries => 'Retry loading countries';
  String get localNumberHint => 'Local number without country code';
  String get optionalEmail => 'Email (optional)';
  String get validEmail => 'Enter a valid email address';
  String get minimumPasswordLength => 'Minimum 6 characters';
  String get confirmPassword => 'Confirm password';
  String get passwordsDoNotMatch => 'Passwords do not match';
  String get alreadyHaveAccount => 'Already have an account? Sign in';
  String get loadCountryBeforeRegister =>
      'Load a country before creating an account.';
  String get registrationFailed => 'Registration failed';
  String get userFallback => 'User';
  String get savedVehicles => 'Saved vehicles';
  String get phoneStatus => 'Phone status';
  String get verified => 'Verified';
  String get notVerified => 'Not verified';
  String get accountDetails => 'Account details';
  String get role => 'Role';
  String get driverRole => 'Driver';
  String get activeCountryRegion => 'Active country / region';
  String get appRegionUpdated => 'App region updated securely.';
  String get phoneVerified => 'Phone verified';
  String get yes => 'Yes';
  String get no => 'No';
  String get myVehicles => 'My vehicles';
  String get addShort => 'Add';
  String get addVehicleDescription =>
      'Save your vehicle details for faster parking.';
  String get make => 'Make';
  String get model => 'Model';
  String get color => 'Color';
  String get enterLicensePlate => 'Enter a license plate';
  String get enterVehicleMake => 'Enter the vehicle make';
  String get enterVehicleModel => 'Enter the vehicle model';
  String get enterVehicleColor => 'Enter the vehicle color';
  String get saving => 'Saving...';
  String get vehicleAdded => 'Vehicle added';
  String get vehicleSaved => 'Vehicle saved.';
  String get couldNotAddVehicle => 'Could not add vehicle';
  String get reviewDetailsAndRetry =>
      'Please review the details and try again.';
  String get removeVehicleTitle => 'Remove vehicle?';
  String get vehicleWillBeRemoved =>
      'This vehicle will be removed from your saved vehicles.';
  String get keepVehicle => 'Keep vehicle';
  String get vehicleRemoved => 'Vehicle removed.';
  String get vehicleRemoveFailed =>
      'Could not remove this vehicle. Please try again.';
  String get errorPrefix => 'Error';
  String get deleteAccountTitle => 'Delete account';
  String get deleteAccountWarning =>
      'Are you sure you want to permanently delete your account? This action cannot be undone.';
  String get deletePermanently => 'Delete permanently';
  String get accountDeleted => 'Account deleted';
  String get accountDeletedMessage => 'Your account has been deleted.';
  String get deleteFailed => 'Delete failed';
  String get deleteAccountFailure => 'Failed to delete account.';
  String get takePhoto => 'Take a photo';
  String get chooseFromLibrary => 'Choose from library';
  String get cameraAccessUnavailable =>
      'Camera access is unavailable. Choose a photo from your library or enable camera access in Settings.';
  String get photoUnavailable => 'Photo unavailable';
  String get photoSourceUnavailable =>
      'Unable to access the selected photo source. You can choose another option or review permissions in Settings.';
  String get success => 'Success';
  String get failed => 'Failed';
  String get error => 'Error';
  String get uploadFailed => 'Upload failed.';
  String get profilePictureUpdated => 'Profile picture updated.';
  String get errorUploadingImage => 'Error uploading image.';
  String get appVersion => 'App version';
  String get parkingTimeLabel => 'PARKING TIME';
  String get tapToEditDuration => 'SET EXACT TIME';
  String get setParkingTime => 'Set parking time';
  String get minutes => 'Minutes';
  String durationRange(int minimum, int maximum) =>
      'Choose between $minimum and $maximum minutes';
  String invalidDurationRange(int minimum, int maximum) =>
      'Enter a value from $minimum to $maximum.';
  String get apply => 'Apply';
  String get noHelpArticles => 'No help articles are available.';
  String get helpArticleFallback => 'Help';
  String get helpLoadFailed =>
      'Could not load help articles. Please try again.';
  String get rewardsTitle => 'Rewards';
  String get loyaltyBalance => 'Loyalty balance';
  String get points => 'pts';
  String tierValue(String tier) => 'Tier: $tier';
  String lifetimePointsValue(int points) => 'Lifetime points: $points';
  String get pointsHistory => 'Points history';
  String get noRewardActivity => 'No reward activity yet.';
  String get rewardsActivity => 'Rewards activity';
  String get markAllRead => 'Mark all read';
  String get noNotifications => 'No notifications yet.';
  String get notificationLoadFailed =>
      'Could not load notifications. Please try again.';
  String get topUpWallet => 'Top up wallet';
  String get defaultLabel => 'Default';
  String get noTransactions => 'No transactions yet.';
  String get defaultPaymentUpdated => 'Default payment method updated.';
  String get paymentMethodUpdateFailed =>
      'Could not update payment method. Please try again.';
  String removePaymentMethodPrompt(String method) =>
      'Remove $method from your saved methods?';
  String get paymentMethodRemoved => 'Payment method removed.';
  String get paymentMethodRemoveFailed =>
      'Could not remove payment method. Please try again.';
  String get invoiceMissingDownloadReference =>
      'This invoice has no download reference.';
  String get invoiceDownloadFailed =>
      'Could not download the invoice. Please try again.';
  String get amount => 'Amount';
  String get enterAmount => 'Enter amount';
  String get continueLabel => 'Continue';
  String get securePayment => 'Secure payment';
  String get reloadPaymentPage => 'Reload payment page';
  String get paymentPageUnavailable => 'Unable to load the payment page.';
  String get getLatestVersion => 'Get the latest version';
  String get autoAssign => 'Auto-assign';
  String get priceUnavailableRetry => 'Price unavailable · Retry';
  String get spacesAssignedAutomatically =>
      'Spaces at this location are assigned automatically.';
  String get tryAgain => 'Try again';
  String get parkingPassCopied => 'Parking pass ID copied.';
  String get copyPassId => 'Copy pass ID';
  String get endParkingSessionTitle => 'End parking session?';
  String get keepActive => 'Keep active';
  String get endSession => 'End session';
  String get extendParking => 'Extend parking';
  String get notNow => 'Not now';
  String extendByMinutes(int minutes) => 'Extend by $minutes min';
  String get selectedSpace => 'Selected space';
  String get space => 'Space';
  String greeting(String name) => 'Hi, $name';
  String noZonesMatch(String query) => 'No parking zones match "$query".';
  String get more => 'More';
  String get viewParkingDetails => 'View parking details';
  String get cancelReservation => 'Cancel reservation';
  String get createReservation => 'Create a reservation';
  String get done => 'Done';
  String get clearSearch => 'Clear search';
  String get searchParking => 'Search parking';
  String get couldNotLoadParkingZones => 'Could not load parking zones';
  String get noParkingZonesFound => 'No parking zones found';
  String get parkingSessionStarted => 'Parking session started.';
  String get couldNotStartSession => 'Could not start your session.';
  String get parkingStarted => 'Parking started.';
  String get couldNotStartParking => 'Could not start parking.';
  String get availableBalance => 'Available';
  String get reservationWaitMessage =>
      'We will notify you when it is confirmed.';
  String get couldNotCreateReservation => 'Could not create your reservation.';
  String get locationSettings => 'Location settings';
  String get appSettings => 'App settings';
  String upcomingCount(int count) => '$count upcoming';
  String totalCount(int count) => '$count total';
  String get viewPass => 'View pass';
  String get viewDetails => 'View details';
  String get parkingLabel => 'Parking';
  String serviceFeeRate(int percent) => 'Service fee ($percent%)';
  String get vehicleRequiredToStart =>
      'Add a vehicle to your profile before starting parking.';
  String get vehicleRequiredToReserve =>
      'Add a vehicle to your profile before reserving parking.';
  String get sessionsTab => 'Sessions';
  String get reserveTab => 'Reserve';
  String get availableBalanceLabel => 'Available balance';
  String get paidLabel => 'Paid';
  String get pendingLabel => 'Pending';
  String get violationsDue => 'Violations due';
  String get transactions => 'Transactions';
  String get spacesAvailable => 'Spaces available';
  String get vehicleLabel => 'Vehicle';
  String get parkingZoneLabel => 'Parking zone';
  String get parkingSlotLabel => 'Parking slot';
  String get endingSession => 'Ending session...';
  String get sessionExtensionFailed => 'Could not extend session.';
  String get sessionExtended => 'Parking session extended.';
  String get paymentInitiated => 'Payment initiated';
  String get paymentFailed => 'Payment failed';
  String get topUpInitiated => 'Wallet top-up initiated.';
  String get topUpFailed => 'Could not start the wallet top-up.';
  String get paymentDetailsLoadFailed =>
      'Unable to load payment details. Please try again.';
  String get updateRequired => 'Update required';
  String get unsupportedVersionMessage =>
      'This version is no longer supported or the service is temporarily under maintenance. Update the app or try again later.';
  String statusLabel(String status) => switch (status.toLowerCase()) {
    'paid' || 'completed' || 'success' => 'Paid',
    'pending' || 'initiated' => 'Pending',
    'failed' => 'Failed',
    'refunded' => 'Refunded',
    _ => status,
  };
  String get aboutThisLocation => 'About this location';
  String get zoneLoadFailed => 'Could not load this parking zone.';
  String get parkingIsActiveTitle => 'YOUR PARKING IS ACTIVE';
  String get parkingSessionLabel => 'PARKING SESSION';
  String get parkingPassLabel => 'PARKING PASS';
  String get perHour => 'per hour';
  String get zonePinsRequireLocation =>
      'Zone map pins appear when a location is available.';
  String get mapLocationsUnavailable =>
      'Map locations are not available for these zones yet.';
  String get parkingActiveStatus => 'PARKING ACTIVE';
  String get passLabel => 'PASS';
  String get chooseFutureStartTime => 'Choose a future start time.';
  String durationDialHint(int maximum) =>
      'Drag to adjust or use the 5-minute controls. Tap “Set exact time” to enter up to $maximum minutes.';
  String get chooseParkingSpace => 'Choose a space';
  String get optionalLabel => 'Optional';
  String get chooseParkingSpaceHint =>
      'Pick an available space or let the attendant assign one.';
  String get slotReserved => 'Reserved';
  String get slotUnavailable => 'Unavailable';
  String get regularSlot => 'Standard';
  String get disabledSlot => 'Accessible';
  String get electricSlot => 'Electric';
  String get compactSlot => 'Compact';
  String get motorcycleSlot => 'Motorcycle';
  String slotTypeLabel(String type) => switch (type.toLowerCase()) {
    'disabled' => disabledSlot,
    'electric' => electricSlot,
    'compact' => compactSlot,
    'motorcycle' => motorcycleSlot,
    _ => regularSlot,
  };
  String get spaceAvailabilityRechecked =>
      'Space availability is checked again when you start parking.';
  String get currentHourlyRate => 'Current hourly rate';
  String get dynamicRateTooltip => 'Price may change based on demand or time.';
  String get sessionEndConfirmationBody =>
      'Your parking session will stop and this QR pass will no longer be active.';
  String get sessionCannotExtendReserved =>
      'This space is reserved next, so the session cannot be extended.';
  String get maximumParkingDurationReached =>
      'The maximum parking duration for this zone has been reached.';
  String get extendingParking => 'Extending parking...';
  String currentSessionEnds(String time) => 'Your current session ends $time.';
  String estimatedAdditionalCost(String amount) =>
      'Estimated additional cost: $amount';
  String get currentRateUnavailable =>
      'Current rate is unavailable. Refresh the session before extending.';
  String get rateMayChange => 'Price may change based on demand or time.';
  String parkingSpacesValue(int available, int total) => '$available of $total';
  String hoursValue(num hours) => hours == 1 ? '1 hour' : '$hours hours';
  String get distanceUnavailable => 'Distance unavailable';
  String freeSpaces(int count) => '$count free';
  String totalSpaces(int count) => '$count total spaces';
  String get rateAtCheckout => 'Rate at checkout';
  String get reservationPaidConfirmed => 'Reservation paid and confirmed.';
  String get couldNotConfirmReservationPayment =>
      'Could not confirm reservation payment.';
  String get reservationCancelled => 'Reservation cancelled.';
  String get couldNotCancelReservation => 'Could not cancel reservation.';
  String get yourParkingPlans => 'YOUR PARKING PLANS';
  String get reserveAheadArriveWithEase => 'Reserve ahead.\nArrive with ease.';
  String get pullToRetry => 'Pull down to retry, or check back later.';
  String get emptyReservationTitle => 'Your next spot, reserved.';
  String get emptyReservationMessage =>
      'Choose a zone, vehicle and arrival time. Your upcoming plans will show here.';
  String get timeRemainingLabel => 'Time remaining';
  String endedAt(String time) => 'Ended $time';
  String get sessionEnded => 'Session ended.';
  String get couldNotEndSession => 'Could not end session.';
  String availableBalanceValue(String amount) => 'Available: $amount';
  String durationHoursMinutes(int hours, int minutes) =>
      '$hours $hourAbbrev $minutes $minuteAbbrev';
  String walletCurrencyMismatch(String wallet, String zone) =>
      'Your wallet shows $wallet, while this zone charges in $zone. The server will validate the final charge.';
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
  String get mapAvailableParking => 'Verfügbare Parkplätze';
  @override
  String get mapMatchingZones => 'Passende Parkzonen';
  @override
  String get mapSearchResults => 'Suchergebnisse';
  @override
  String get mapNearbyHint => 'Finden Sie Parkplätze in Ihrer Nähe.';
  @override
  String get mapDistanceHint =>
      'Aktivieren Sie den Standort, um Entfernungen zu sehen.';
  @override
  String get mapShowAllZones => 'Alle Zonen anzeigen';
  @override
  String get mapListView => 'Listenansicht';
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
  String get chooseVehiclePrompt => 'Mit welchem Fahrzeug parken Sie?';
  @override
  String get vehicleCheckHint =>
      'Wählen Sie das Kennzeichen für die Kontrolle an diesem Standort.';
  @override
  String get chooseParkingTime => 'Parkdauer wählen';
  @override
  String get reviewParking => 'Parken prüfen';
  @override
  String get readyToPark => 'Bereit zum Parken?';
  @override
  String get reviewParkingHint =>
      'Prüfen Sie Fahrzeug, Endzeit und Zahlung vor dem Start.';
  @override
  String get endsAround => 'Endet gegen';
  @override
  String get walletPayment => 'Zahlung · Wallet';
  @override
  String get balanceCheckedOnStart => 'Guthaben wird beim Starten geprüft';
  @override
  String get manageVehicles => 'Fahrzeuge hinzufügen oder verwalten';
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
  @override
  String get chooseLanguage => 'Sprache auswählen';
  @override
  String get languageCanChange =>
      'Sie können die Sprache später in Ihrem Profil ändern.';
  @override
  String get smartParking => 'Intelligentes Parken';
  @override
  String get smartParkingTab => 'Smart';
  @override
  String get standardParking => 'Normales Parken';
  @override
  String get demoWorkspace => 'Smart Parking';
  @override
  String get demoNotice => 'Diese Option ist derzeit nicht verfügbar';
  @override
  String get mapDiscovery => 'Parkplätze entdecken';
  @override
  String get streetParking => 'Straße';
  @override
  String get garages => 'Parkhäuser';
  @override
  String get charging => 'Laden';
  @override
  String get chargingOverlay => 'E-Ladestationen';
  @override
  String get searchNearby => 'Zonen, Parkhäuser oder Betreiber suchen';
  @override
  String get nearbyZones => 'Parkplätze in der Nähe';
  @override
  String get recentSessions => 'Letzte Sitzungen';
  @override
  String get showMore => 'Mehr anzeigen';
  @override
  String get showLess => 'Weniger anzeigen';
  @override
  String get dismiss => 'Ausblenden';
  @override
  String get locationLocked => 'Zone erkannt';
  @override
  String get locationUncertain => 'Standortgenauigkeit ist eingeschränkt';
  @override
  String get locationDisclaimer => 'Bitte Zonencode vor dem Start prüfen.';
  @override
  String get zoomInToSeeZones => 'Zum Anzeigen der Parkzonen näher heranzoomen';
  @override
  String get showNearbyZones => 'Parkzonen in der Nähe anzeigen';
  @override
  String get noMatchingZones => 'Keine passenden Parkplätze gefunden';
  @override
  String get zoneInformation => 'Zoneninformationen';
  @override
  String get operator => 'Betreiber';
  @override
  String get tariff => 'Tarif';
  @override
  String get maxDuration => 'Maximale Parkdauer';
  @override
  String get selectVehicle => 'Fahrzeug auswählen';
  @override
  String get addVehicle => 'Fahrzeug hinzufügen';
  @override
  String get editVehicle => 'Fahrzeug bearbeiten';
  @override
  String get vehicleCountry => 'Land';
  @override
  String get licensePlate => 'Kennzeichen';
  @override
  String get district => 'Bezirk / Region';
  @override
  String get nickname => 'Spitzname (optional)';
  @override
  String get setDefaultVehicle => 'Als Standard festlegen';
  @override
  String get expressPay => 'Express Pay';
  @override
  String get expressPayHelp =>
      'Ermöglicht dem Betreiber, Parkvorgänge per Kamera zu starten oder zu beenden.';
  @override
  String get rentalVehicle => 'Miet- / temporäres Fahrzeug';
  @override
  String get rentalVehicleHelp => 'Kurzzeit- oder Mietfahrzeug kennzeichnen.';
  @override
  String get evMode => 'Elektrofahrzeug';
  @override
  String get evModeHelp => 'Kompatible Ladestandorte bevorzugt anzeigen.';
  @override
  String get vehicleRequiredFields =>
      'Gültiges Kennzeichen und Region eingeben.';
  @override
  String get vehicleAlreadyExists =>
      'Dieses Kennzeichen ist bereits gespeichert.';
  @override
  String get saveVehicle => 'Fahrzeug speichern';
  @override
  String get durationDialTitle => 'Parkdauer wählen';
  @override
  String get dragToAdjust =>
      'Ziehen Sie das Zifferblatt oder nutzen Sie die Tasten';
  @override
  String get continueParking => 'Weiter';
  @override
  String get reviewAndStart => 'Prüfen und starten';
  @override
  String get billingProfile => 'Abrechnungsprofil';
  @override
  String get privateProfile => 'Privat';
  @override
  String get businessProfile => 'Geschäftlich';
  @override
  String get paymentRail => 'Zahlungsmethode';
  @override
  String get demoWallet => 'Wallet';
  @override
  String get sessionStarted => 'Parksitzung gestartet';
  @override
  String get sessionStopped => 'Parksitzung beendet';
  @override
  String get activity => 'Aktivität';
  @override
  String get receipt => 'Quittungsübersicht';
  @override
  String get parkingWindow => 'Parkzeitraum';
  @override
  String get serviceFee => 'Servicegebühr';
  @override
  String get baseFare => 'Parkgebühr';
  @override
  String get sessionNote => 'Sitzungsnotiz';
  @override
  String get saveNote => 'Notiz speichern';
  @override
  String get emailReceipt => 'Quittung per E-Mail';
  @override
  String get receiptQueued => 'Quittungs-E-Mail vorgemerkt (Demo).';
  @override
  String get receiptSent => 'Quittung wurde an Ihre E-Mail-Adresse gesendet.';
  @override
  String sessionEndsAt(String time) => 'Endet um $time';
  @override
  String get account => 'Konto';
  @override
  String get payments => 'Zahlungen';
  @override
  String get vehicles => 'Fahrzeuge';
  @override
  String get notifications => 'Benachrichtigungen';
  @override
  String get subscriptions => 'Abonnements';
  @override
  String get permits => 'Genehmigungen';
  @override
  String get inbox => 'Posteingang';
  @override
  String get helpAndSupport => 'Hilfe und Support';
  @override
  String get profileDetails => 'Profildaten';
  @override
  String get name => 'Name';
  @override
  String get email => 'E-Mail';
  @override
  String get address => 'Adresse';
  @override
  String get phone => 'Telefon';
  @override
  String get emailUnverified => 'E-Mail nicht bestätigt';
  @override
  String get verifyEmail => 'E-Mail bestätigen';
  @override
  String get credits => 'Guthaben';
  @override
  String get promotions => 'Aktionen';
  @override
  String get legalAndVignettes => 'Rechtliches und Vignetten';
  @override
  String get deleteAccount => 'Konto löschen';
  @override
  String get deleteAccountConfirm => 'Konto dauerhaft löschen?';
  @override
  String get deleteAccountSecondConfirm =>
      'Dieser Schritt kann nicht rückgängig gemacht werden. Fortfahren?';
  @override
  String get confirm => 'Bestätigen';
  @override
  String get back => 'Zurück';
  @override
  String get close => 'Schließen';
  @override
  String get ok => 'OK';
  @override
  String get noVehicles => 'Noch keine Fahrzeuge gespeichert.';
  @override
  String get vehicleLoadFailed =>
      'Fahrzeuge konnten nicht geladen werden. Bitte versuchen Sie es erneut.';
  @override
  String get searchFailed => 'Suche fehlgeschlagen. Bitte erneut versuchen.';
  @override
  String get operationFailed =>
      'Die Aktion konnte nicht abgeschlossen werden. Bitte versuchen Sie es erneut.';
  @override
  String get tariffLimitReached =>
      'Die gewählte Dauer überschreitet das Tariflimit.';
  @override
  String get activeSession => 'Aktive Sitzung';
  @override
  String get startSession => 'Sitzung starten';
  @override
  String get stopSession => 'Sitzung beenden';
  @override
  String get garage => 'Parkhaus';
  @override
  String get evOperator => 'Ladeanbieter';
  @override
  String get requestSupport => 'Support kontaktieren';
  @override
  String get removeVehicle => 'Fahrzeug entfernen';
  @override
  String get saveChanges => 'Änderungen speichern';
  @override
  String get supported => 'Unterstützt';
  @override
  String get notSupported => 'Nicht unterstützt';
  @override
  String get freeMinutes => 'gratis';
  @override
  String get minuteAbbrev => 'Min.';
  @override
  String get hourAbbrev => 'Std.';
  @override
  String get fiveMinutes => '5 Min.';
  @override
  String get creditOrDebitCard => 'Kredit- / Debitkarte';
  @override
  String get applePay => 'Apple Pay';
  @override
  String get klarna => 'Klarna';
  @override
  String get directDebit => 'Lastschrift';
  @override
  String get paypal => 'PayPal';
  @override
  String get locationPermissionUnavailable =>
      'Standort nicht verfügbar. Aktivieren Sie den Standortzugriff.';
  @override
  String get locationServicesDisabled =>
      'Aktivieren Sie die Ortungsdienste in den Geräteeinstellungen.';
  @override
  String get locationFixUnavailable =>
      'Kein zuverlässiger Standort gefunden. Gehen Sie nach draußen und versuchen Sie es erneut.';
  @override
  String get locationPermissionDenied =>
      'Standortzugriff verweigert. Sie können stattdessen nach einer Zone suchen.';
  @override
  String get reduceDuration => 'Um 5 Minuten verkürzen';
  @override
  String get increaseDuration => 'Um 5 Minuten verlängern';
  @override
  String get vehicleMinimumRequired =>
      'Mindestens ein Fahrzeug muss gespeichert bleiben.';
  @override
  String get noVehicleSelected => 'Bitte zuerst ein Fahrzeug auswählen.';
  @override
  String get savedSuccessfully => 'Änderungen gespeichert.';
  @override
  String get endsAt => 'Endet um';
  @override
  String get extendSession => 'Um 15 Minuten verlängern';
  @override
  String get demoProfile => 'Demo-Profil';
  @override
  String get welcomeBack => 'Willkommen zurück';
  @override
  String get loginSubtitle =>
      'Parkplätze finden, Sitzungen verwalten und jede Fahrt einfach planen.';
  @override
  String get countriesUnavailable => 'Länder sind nicht verfügbar.';
  @override
  String get retry => 'Erneut versuchen';
  @override
  String get countryCallingCode => 'Land / Vorwahl';
  @override
  String get phoneNumber => 'Telefonnummer';
  @override
  String get phoneNumberHint => '7XXXXXXXX';
  @override
  String get validPhoneNumber => 'Geben Sie eine gültige Telefonnummer ein';
  @override
  String get passwordLabel => 'Passwort';
  @override
  String get passwordRequired => 'Geben Sie Ihr Passwort ein';
  @override
  String get signIn => 'Anmelden';
  @override
  String get newHere => 'Noch kein Konto?';
  @override
  String get createAccount => 'Konto erstellen';
  @override
  String get loadCountryBeforeLogin => 'Laden Sie vor der Anmeldung ein Land.';
  @override
  String get loginFailed => 'Anmeldung fehlgeschlagen';
  @override
  String get createYourAccount => 'Konto erstellen';
  @override
  String get accountCreateSubtitle =>
      'Für den Start benötigen Sie nur wenige Angaben.';
  @override
  String get parkSmarter => 'CLEVERER PARKEN';
  @override
  String get tripStartsHere => 'Ihre nächste Fahrt beginnt hier';
  @override
  String get appLanguage => 'App-Sprache';
  @override
  String get firstName => 'Vorname';
  @override
  String get lastName => 'Nachname';
  @override
  String get requiredField => 'Pflichtfeld';
  @override
  String get noCountriesWithPhoneCodes => 'Keine Länder mit Vorwahl verfügbar.';
  @override
  String get retryLoadingCountries => 'Länder erneut laden';
  @override
  String get localNumberHint => 'Nummer ohne Ländervorwahl';
  @override
  String get optionalEmail => 'E-Mail (optional)';
  @override
  String get validEmail => 'Geben Sie eine gültige E-Mail-Adresse ein';
  @override
  String get minimumPasswordLength => 'Mindestens 6 Zeichen';
  @override
  String get confirmPassword => 'Passwort bestätigen';
  @override
  String get passwordsDoNotMatch => 'Die Passwörter stimmen nicht überein';
  @override
  String get alreadyHaveAccount => 'Sie haben bereits ein Konto? Anmelden';
  @override
  String get loadCountryBeforeRegister =>
      'Laden Sie vor der Registrierung ein Land.';
  @override
  String get registrationFailed => 'Registrierung fehlgeschlagen';
  @override
  String get userFallback => 'Nutzer';
  @override
  String get savedVehicles => 'Gespeicherte Fahrzeuge';
  @override
  String get phoneStatus => 'Telefonstatus';
  @override
  String get verified => 'Verifiziert';
  @override
  String get notVerified => 'Nicht verifiziert';
  @override
  String get accountDetails => 'Kontodaten';
  @override
  String get role => 'Rolle';
  @override
  String get driverRole => 'Fahrer';
  @override
  String get activeCountryRegion => 'Aktives Land / Region';
  @override
  String get appRegionUpdated => 'App-Region sicher aktualisiert.';
  @override
  String get phoneVerified => 'Telefon verifiziert';
  @override
  String get yes => 'Ja';
  @override
  String get no => 'Nein';
  @override
  String get myVehicles => 'Meine Fahrzeuge';
  @override
  String get addShort => 'Hinzufügen';
  @override
  String get addVehicleDescription =>
      'Speichern Sie Ihre Fahrzeugdaten für schnelleres Parken.';
  @override
  String get make => 'Marke';
  @override
  String get model => 'Modell';
  @override
  String get color => 'Farbe';
  @override
  String get enterLicensePlate => 'Geben Sie ein Kennzeichen ein';
  @override
  String get enterVehicleMake => 'Geben Sie die Fahrzeugmarke ein';
  @override
  String get enterVehicleModel => 'Geben Sie das Fahrzeugmodell ein';
  @override
  String get enterVehicleColor => 'Geben Sie die Fahrzeugfarbe ein';
  @override
  String get saving => 'Wird gespeichert...';
  @override
  String get vehicleAdded => 'Fahrzeug hinzugefügt';
  @override
  String get vehicleSaved => 'Fahrzeug gespeichert.';
  @override
  String get couldNotAddVehicle => 'Fahrzeug konnte nicht hinzugefügt werden';
  @override
  String get reviewDetailsAndRetry =>
      'Prüfen Sie die Angaben und versuchen Sie es erneut.';
  @override
  String get removeVehicleTitle => 'Fahrzeug entfernen?';
  @override
  String get vehicleWillBeRemoved =>
      'Dieses Fahrzeug wird aus Ihren gespeicherten Fahrzeugen entfernt.';
  @override
  String get keepVehicle => 'Fahrzeug behalten';
  @override
  String get vehicleRemoved => 'Fahrzeug entfernt.';
  @override
  String get vehicleRemoveFailed =>
      'Fahrzeug konnte nicht entfernt werden. Bitte versuchen Sie es erneut.';
  @override
  String get errorPrefix => 'Fehler';
  @override
  String get deleteAccountTitle => 'Konto löschen';
  @override
  String get deleteAccountWarning =>
      'Möchten Sie Ihr Konto wirklich dauerhaft löschen? Dieser Schritt kann nicht rückgängig gemacht werden.';
  @override
  String get deletePermanently => 'Dauerhaft löschen';
  @override
  String get accountDeleted => 'Konto gelöscht';
  @override
  String get accountDeletedMessage => 'Ihr Konto wurde gelöscht.';
  @override
  String get deleteFailed => 'Löschen fehlgeschlagen';
  @override
  String get deleteAccountFailure => 'Konto konnte nicht gelöscht werden.';
  @override
  String get takePhoto => 'Foto aufnehmen';
  @override
  String get chooseFromLibrary => 'Aus Mediathek auswählen';
  @override
  String get cameraAccessUnavailable =>
      'Kamerazugriff nicht verfügbar. Wählen Sie ein Foto aus der Mediathek oder erlauben Sie den Kamerazugriff in den Einstellungen.';
  @override
  String get photoUnavailable => 'Foto nicht verfügbar';
  @override
  String get photoSourceUnavailable =>
      'Die ausgewählte Fotoquelle ist nicht verfügbar. Wählen Sie eine andere Option oder prüfen Sie die Berechtigungen in den Einstellungen.';
  @override
  String get success => 'Erfolgreich';
  @override
  String get failed => 'Fehlgeschlagen';
  @override
  String get error => 'Fehler';
  @override
  String get uploadFailed => 'Upload fehlgeschlagen.';
  @override
  String get profilePictureUpdated => 'Profilbild aktualisiert.';
  @override
  String get errorUploadingImage => 'Fehler beim Hochladen des Bildes.';
  @override
  String get appVersion => 'App-Version';
  @override
  String get parkingTimeLabel => 'PARKDAUER';
  @override
  String get tapToEditDuration => 'GENAUE ZEIT EINGEBEN';
  @override
  String get setParkingTime => 'Parkdauer festlegen';
  @override
  String get minutes => 'Minuten';
  @override
  String durationRange(int minimum, int maximum) =>
      'Wählen Sie zwischen $minimum und $maximum Minuten';
  @override
  String invalidDurationRange(int minimum, int maximum) =>
      'Geben Sie einen Wert zwischen $minimum und $maximum ein.';
  @override
  String get apply => 'Übernehmen';
  @override
  String get noHelpArticles => 'Keine Hilfeartikel verfügbar.';
  @override
  String get helpArticleFallback => 'Hilfe';
  @override
  String get helpLoadFailed =>
      'Hilfeartikel konnten nicht geladen werden. Bitte erneut versuchen.';
  @override
  String get rewardsTitle => 'Prämien';
  @override
  String get loyaltyBalance => 'Treueguthaben';
  @override
  String get points => 'Punkte';
  @override
  String tierValue(String tier) => 'Stufe: $tier';
  @override
  String lifetimePointsValue(int points) => 'Punkte insgesamt: $points';
  @override
  String get pointsHistory => 'Punkteverlauf';
  @override
  String get noRewardActivity => 'Noch keine Prämienaktivität.';
  @override
  String get rewardsActivity => 'Prämienaktivität';
  @override
  String get markAllRead => 'Alle als gelesen markieren';
  @override
  String get noNotifications => 'Noch keine Benachrichtigungen.';
  @override
  String get notificationLoadFailed =>
      'Benachrichtigungen konnten nicht geladen werden. Bitte versuchen Sie es erneut.';
  @override
  String get topUpWallet => 'Wallet aufladen';
  @override
  String get defaultLabel => 'Standard';
  @override
  String get noTransactions => 'Noch keine Transaktionen.';
  @override
  String get defaultPaymentUpdated => 'Standardzahlungsmethode aktualisiert.';
  @override
  String get paymentMethodUpdateFailed =>
      'Zahlungsmethode konnte nicht aktualisiert werden. Bitte versuchen Sie es erneut.';
  @override
  String removePaymentMethodPrompt(String method) =>
      '$method aus den gespeicherten Zahlungsmethoden entfernen?';
  @override
  String get paymentMethodRemoved => 'Zahlungsmethode entfernt.';
  @override
  String get paymentMethodRemoveFailed =>
      'Zahlungsmethode konnte nicht entfernt werden. Bitte versuchen Sie es erneut.';
  @override
  String get invoiceMissingDownloadReference =>
      'Für diese Rechnung ist kein Download verfügbar.';
  @override
  String get invoiceDownloadFailed =>
      'Rechnung konnte nicht heruntergeladen werden. Bitte versuchen Sie es erneut.';
  @override
  String get amount => 'Betrag';
  @override
  String get enterAmount => 'Betrag eingeben';
  @override
  String get continueLabel => 'Weiter';
  @override
  String get securePayment => 'Sichere Zahlung';
  @override
  String get reloadPaymentPage => 'Zahlungsseite neu laden';
  @override
  String get paymentPageUnavailable =>
      'Zahlungsseite kann nicht geladen werden.';
  @override
  String get getLatestVersion => 'Neueste Version laden';
  @override
  String get autoAssign => 'Automatisch zuweisen';
  @override
  String get priceUnavailableRetry =>
      'Preis nicht verfügbar · Erneut versuchen';
  @override
  String get spacesAssignedAutomatically =>
      'Parkplätze an diesem Standort werden automatisch zugewiesen.';
  @override
  String get tryAgain => 'Erneut versuchen';
  @override
  String get parkingPassCopied => 'Parkschein-ID kopiert.';
  @override
  String get copyPassId => 'Parkschein-ID kopieren';
  @override
  String get endParkingSessionTitle => 'Parksitzung beenden?';
  @override
  String get keepActive => 'Aktiv lassen';
  @override
  String get endSession => 'Sitzung beenden';
  @override
  String get extendParking => 'Parken verlängern';
  @override
  String get notNow => 'Nicht jetzt';
  @override
  String extendByMinutes(int minutes) => 'Um $minutes Min. verlängern';
  @override
  String get selectedSpace => 'Ausgewählter Parkplatz';
  @override
  String get space => 'Parkplatz';
  @override
  String greeting(String name) => 'Hallo, $name';
  @override
  String noZonesMatch(String query) => 'Keine Parkzonen entsprechen „$query“.';
  @override
  String get more => 'Mehr';
  @override
  String get viewParkingDetails => 'Parkdetails anzeigen';
  @override
  String get cancelReservation => 'Reservierung stornieren';
  @override
  String get createReservation => 'Reservierung erstellen';
  @override
  String get done => 'Fertig';
  @override
  String get clearSearch => 'Suche löschen';
  @override
  String get searchParking => 'Parkplatz suchen';
  @override
  String get couldNotLoadParkingZones =>
      'Parkzonen konnten nicht geladen werden';
  @override
  String get noParkingZonesFound => 'Keine Parkzonen gefunden';
  @override
  String get parkingSessionStarted => 'Parksitzung gestartet.';
  @override
  String get couldNotStartSession => 'Sitzung konnte nicht gestartet werden.';
  @override
  String get parkingStarted => 'Parken gestartet.';
  @override
  String get couldNotStartParking => 'Parken konnte nicht gestartet werden.';
  @override
  String get availableBalance => 'Verfügbar';
  @override
  String get reservationWaitMessage =>
      'Wir benachrichtigen Sie, sobald die Reservierung bestätigt ist.';
  @override
  String get couldNotCreateReservation =>
      'Reservierung konnte nicht erstellt werden.';
  @override
  String get locationSettings => 'Standorteinstellungen';
  @override
  String get appSettings => 'App-Einstellungen';
  @override
  String upcomingCount(int count) => '$count anstehend';
  @override
  String totalCount(int count) => '$count gesamt';
  @override
  String get viewPass => 'Parkschein anzeigen';
  @override
  String get viewDetails => 'Details anzeigen';
  @override
  String get parkingLabel => 'Parken';
  @override
  String serviceFeeRate(int percent) => 'Servicegebühr ($percent %)';
  @override
  String get vehicleRequiredToStart =>
      'Fügen Sie ein Fahrzeug hinzu, bevor Sie den Parkvorgang starten.';
  @override
  String get vehicleRequiredToReserve =>
      'Fügen Sie ein Fahrzeug hinzu, bevor Sie einen Parkplatz reservieren.';
  @override
  String get sessionsTab => 'Sitzungen';
  @override
  String get reserveTab => 'Reservieren';
  @override
  String get availableBalanceLabel => 'Verfügbares Guthaben';
  @override
  String get paidLabel => 'Bezahlt';
  @override
  String get pendingLabel => 'Ausstehend';
  @override
  String get violationsDue => 'Offene Verstöße';
  @override
  String get transactions => 'Transaktionen';
  @override
  String get spacesAvailable => 'Freie Parkplätze';
  @override
  String get vehicleLabel => 'Fahrzeug';
  @override
  String get parkingZoneLabel => 'Parkzone';
  @override
  String get parkingSlotLabel => 'Parkplatz';
  @override
  String get endingSession => 'Sitzung wird beendet...';
  @override
  String get sessionExtensionFailed =>
      'Parksitzung konnte nicht verlängert werden.';
  @override
  String get sessionExtended => 'Parksitzung verlängert.';
  @override
  String get paymentInitiated => 'Zahlung gestartet';
  @override
  String get paymentFailed => 'Zahlung fehlgeschlagen';
  @override
  String get topUpInitiated => 'Wallet-Aufladung gestartet.';
  @override
  String get topUpFailed => 'Wallet-Aufladung konnte nicht gestartet werden.';
  @override
  String get paymentDetailsLoadFailed =>
      'Zahlungsdetails konnten nicht geladen werden. Bitte erneut versuchen.';
  @override
  String get updateRequired => 'Update erforderlich';
  @override
  String get unsupportedVersionMessage =>
      'Diese Version wird nicht mehr unterstützt oder der Dienst wird gewartet. Aktualisieren Sie die App oder versuchen Sie es später erneut.';
  @override
  String statusLabel(String status) => switch (status.toLowerCase()) {
    'paid' || 'completed' || 'success' => 'Bezahlt',
    'pending' || 'initiated' => 'Ausstehend',
    'failed' => 'Fehlgeschlagen',
    'refunded' => 'Erstattet',
    _ => status,
  };
  @override
  String get aboutThisLocation => 'Über diesen Standort';
  @override
  String get zoneLoadFailed => 'Diese Parkzone konnte nicht geladen werden.';
  @override
  String get parkingIsActiveTitle => 'IHR PARKVORGANG LÄUFT';
  @override
  String get parkingSessionLabel => 'PARKSITZUNG';
  @override
  String get parkingPassLabel => 'PARKSCHEIN';
  @override
  String get perHour => 'pro Stunde';
  @override
  String get zonePinsRequireLocation =>
      'Zonenmarkierungen erscheinen, sobald ein Standort verfügbar ist.';
  @override
  String get mapLocationsUnavailable =>
      'Für diese Zonen sind noch keine Kartenstandorte verfügbar.';
  @override
  String get parkingActiveStatus => 'PARKVORGANG LÄUFT';
  @override
  String get passLabel => 'PARKSCHEIN';
  @override
  String get chooseFutureStartTime => 'Wählen Sie eine zukünftige Startzeit.';
  @override
  String durationDialHint(int maximum) =>
      'Ziehen Sie das Zifferblatt oder nutzen Sie die 5-Minuten-Tasten. Tippen Sie auf „Genaue Zeit eingeben“ für bis zu $maximum Minuten.';
  @override
  String get chooseParkingSpace => 'Parkplatz auswählen';
  @override
  String get optionalLabel => 'Optional';
  @override
  String get chooseParkingSpaceHint =>
      'Wählen Sie einen freien Parkplatz oder lassen Sie einen zuweisen.';
  @override
  String get slotReserved => 'Reserviert';
  @override
  String get slotUnavailable => 'Nicht verfügbar';
  @override
  String get regularSlot => 'Standard';
  @override
  String get disabledSlot => 'Barrierefrei';
  @override
  String get electricSlot => 'Elektro';
  @override
  String get compactSlot => 'Kompakt';
  @override
  String get motorcycleSlot => 'Motorrad';
  @override
  String get spaceAvailabilityRechecked =>
      'Die Verfügbarkeit wird beim Parkstart erneut geprüft.';
  @override
  String get currentHourlyRate => 'Aktueller Stundentarif';
  @override
  String get dynamicRateTooltip =>
      'Der Preis kann je nach Nachfrage oder Uhrzeit variieren.';
  @override
  String get sessionEndConfirmationBody =>
      'Die Parksitzung wird beendet und dieser QR-Parkschein ist danach nicht mehr gültig.';
  @override
  String get sessionCannotExtendReserved =>
      'Der Parkplatz ist als Nächstes reserviert. Die Sitzung kann nicht verlängert werden.';
  @override
  String get maximumParkingDurationReached =>
      'Die maximale Parkdauer für diese Zone ist erreicht.';
  @override
  String get extendingParking => 'Parkzeit wird verlängert...';
  @override
  String currentSessionEnds(String time) =>
      'Ihre aktuelle Sitzung endet um $time.';
  @override
  String estimatedAdditionalCost(String amount) =>
      'Geschätzte Zusatzkosten: $amount';
  @override
  String get currentRateUnavailable =>
      'Aktueller Tarif nicht verfügbar. Aktualisieren Sie die Sitzung vor der Verlängerung.';
  @override
  String get rateMayChange =>
      'Der Preis kann je nach Nachfrage oder Uhrzeit variieren.';
  @override
  String parkingSpacesValue(int available, int total) =>
      '$available von $total';
  @override
  String hoursValue(num hours) => hours == 1 ? '1 Stunde' : '$hours Stunden';
  @override
  String get distanceUnavailable => 'Entfernung nicht verfügbar';
  @override
  String freeSpaces(int count) => '$count frei';
  @override
  String totalSpaces(int count) => '$count Parkplätze insgesamt';
  @override
  String get rateAtCheckout => 'Preis an der Kasse';
  @override
  String get reservationPaidConfirmed => 'Reservierung bezahlt und bestätigt.';
  @override
  String get couldNotConfirmReservationPayment =>
      'Reservierungszahlung konnte nicht bestätigt werden.';
  @override
  String get reservationCancelled => 'Reservierung storniert.';
  @override
  String get couldNotCancelReservation =>
      'Reservierung konnte nicht storniert werden.';
  @override
  String get yourParkingPlans => 'IHRE PARKPLÄNE';
  @override
  String get reserveAheadArriveWithEase =>
      'Im Voraus reservieren.\nEntspannt ankommen.';
  @override
  String get pullToRetry =>
      'Zum erneuten Laden nach unten ziehen oder später wiederkommen.';
  @override
  String get emptyReservationTitle => 'Der nächste Parkplatz ist reserviert.';
  @override
  String get emptyReservationMessage =>
      'Wählen Sie Zone, Fahrzeug und Ankunftszeit. Ihre Reservierungen erscheinen hier.';
  @override
  String get timeRemainingLabel => 'Verbleibende Zeit';
  @override
  String endedAt(String time) => 'Beendet $time';
  @override
  String get sessionEnded => 'Sitzung beendet.';
  @override
  String get couldNotEndSession => 'Sitzung konnte nicht beendet werden.';
  @override
  String availableBalanceValue(String amount) => 'Verfügbar: $amount';
  @override
  String durationHoursMinutes(int hours, int minutes) =>
      '$hours $hourAbbrev $minutes $minuteAbbrev';
  @override
  String walletCurrencyMismatch(String wallet, String zone) =>
      'Ihre Wallet ist in $wallet, diese Zone berechnet jedoch in $zone. Der Server prüft den endgültigen Betrag.';
  @override
  String get removeVehicleConfirm => 'Dieses Fahrzeug entfernen?';
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();
  @override
  bool isSupported(Locale locale) => ['en', 'de'].contains(locale.languageCode);
  @override
  Future<AppLocalizations> load(Locale locale) => AppLocalizations.load(locale);
  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
