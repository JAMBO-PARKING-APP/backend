# 🌍 Jambo Park i18n Guide

This document explains the internationalization (i18n) system implemented in the Jambo Park mobile applications.

## 🛠️ Architecture

Both the **User App** and the **Officer App** use a custom `AppLocalizations` class and a `SettingsProvider` to manage multi-language support.

### Supported Languages
- 🇬🇧 English (`en`)
- 🇹🇿 Swahili (`sw`)
- 🇫🇷 French (`fr`)
- 🇪🇸 Spanish (`es`)
- 🇩🇪 German (`de`)
- 🇸🇦 Arabic (`ar`)

## 🚀 How to Add New Strings

1.  **Open `lib/core/localizations.dart`** in the respective app.
2.  **Add a getter** to `AppLocalizations`. For user-facing screens, provide
    English text in the base class so new UI has a fallback:
    ```dart
    String get myNewKey => 'My new label';
    ```
3.  **Override the getter** in each language that needs a translation, including
    `_GermanLocalizations` when the label is used by the German UI.
    - `_SpanishLocalizations`

## 🎨 Usage in UI

Always use the `AppLocalizations.of(context)` helper to access strings.

```dart
Text(AppLocalizations.of(context).appTitle)
```

## ⚙️ System Language Detection

By default, the `SettingsProvider` initializes with `null` for the locale, which tells Flutter to follow the device's system language.

If the system language is not supported, it falls back to **English**.

## 🔄 Switching Languages

Use the `SettingsProvider` to manually change the app language:

```dart
Provider.of<SettingsProvider>(context, listen: false).setLocale('sw');
```

To revert to system language:
```dart
Provider.of<SettingsProvider>(context, listen: false).setLocale('system');
```

Parking amounts use the currency supplied for the parking zone by the backend.
The selected language controls number and date formatting; it does not change
the currency or the user's wallet balance currency.
