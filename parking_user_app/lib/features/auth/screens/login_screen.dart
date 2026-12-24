import 'package:flutter/material.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/core/settings_provider.dart';
import 'package:parking_user_app/features/auth/providers/auth_provider.dart';
import 'package:parking_user_app/features/auth/screens/register_screen.dart';
import 'package:provider/provider.dart';
import 'package:parking_user_app/features/parking/providers/country_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  String _countryCode = 'UG';
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CountryProvider>().loadCountries();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppTheme.backgroundColor,
              AppTheme.backgroundColor,
              AppTheme.backgroundColor,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: AppTheme.borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryDark.withValues(alpha: 0.12),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: _LoginLanguagePicker(l10n: l10n),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Image.asset(
                            'assets/images/logo.png',
                            width: 220,
                            height: 68,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.local_parking_rounded,
                                  color: AppTheme.primaryColor,
                                  size: 56,
                                ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          l10n.welcomeBack,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.loginSubtitle,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(height: 1.5),
                        ),
                        const SizedBox(height: 24),
                        Consumer<CountryProvider>(
                          builder: (context, countryProv, _) {
                            if (countryProv.countries.isEmpty &&
                                (countryProv.isLoading ||
                                    countryProv.errorMessage == null)) {
                              return const SizedBox(
                                height: 50,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }
                            if (countryProv.countries.isEmpty) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.countriesUnavailable,
                                    style: const TextStyle(
                                      color: AppTheme.errorColor,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: countryProv.loadCountries,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text(l10n.retry),
                                  ),
                                ],
                              );
                            }
                            if (!countryProv.countries.any(
                              (c) => c.code == _countryCode,
                            )) {
                              final uganda = countryProv.countries.where(
                                (country) => country.code == 'UG',
                              );
                              _countryCode = uganda.isNotEmpty
                                  ? uganda.first.code
                                  : countryProv.countries.first.code;
                            }
                            return DropdownButtonFormField<String>(
                              initialValue: _countryCode,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: l10n.countryCallingCode,
                                prefixIcon: const Icon(Icons.public_rounded),
                              ),
                              items: countryProv.countries.map((c) {
                                return DropdownMenuItem(
                                  value: c.code,
                                  child: Text(
                                    '${c.flag} ${c.name} (${c.phoneCode})',
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _countryCode = value);
                                }
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          decoration: InputDecoration(
                            labelText: l10n.phoneNumber,
                            hintText: l10n.phoneNumberHint,
                            prefixIcon: const Icon(Icons.phone_rounded),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().length < 9) {
                              return l10n.validPhoneNumber;
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: l10n.passwordLabel,
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                          ),
                          validator: (value) {
                            if (value == null || value.length < 6) {
                              return l10n.passwordRequired;
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(54),
                            ),
                            onPressed: auth.status == AuthStatus.authenticating
                                ? null
                                : _submit,
                            child: auth.status == AuthStatus.authenticating
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(l10n.signIn),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if ((auth.errorMessage ?? '').isNotEmpty)
                          Text(
                            l10n.loginFailed,
                            style: const TextStyle(color: AppTheme.errorColor),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(child: Text(l10n.newHere)),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const RegisterScreen(),
                                  ),
                                );
                              },
                              child: Text(l10n.createAccount),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    final countries = context.read<CountryProvider>().countries;
    if (countries.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.loadCountryBeforeLogin)));
      return;
    }
    final selectedCountry = countries.firstWhere(
      (country) => country.code == _countryCode,
      orElse: () => countries.first,
    );
    final phone = '${selectedCountry.phoneCode}${_phoneController.text.trim()}';
    final success = await context.read<AuthProvider>().login(
      phone,
      _passwordController.text,
    );
    if (!success && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.loginFailed)));
    }
  }
}

class _LoginLanguagePicker extends StatelessWidget {
  const _LoginLanguagePicker({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) => Consumer<SettingsProvider>(
    builder: (context, settings, _) => PopupMenuButton<String>(
      tooltip: l10n.chooseLanguage,
      onSelected: (code) => settings.setLanguage(Locale(code)),
      itemBuilder: (context) => settings.supportedLocales
          .map(
            (locale) => PopupMenuItem(
              value: locale.languageCode,
              child: Row(
                children: [
                  if (settings.currentLocale.languageCode ==
                      locale.languageCode)
                    const Icon(Icons.check_rounded, size: 18)
                  else
                    const SizedBox(width: 18),
                  const SizedBox(width: 8),
                  Text(
                    SettingsProvider.languageNames[locale.languageCode] ??
                        locale.languageCode,
                  ),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.language_rounded,
              size: 18,
              color: AppTheme.primaryColor,
            ),
            const SizedBox(width: 6),
            Text(
              settings.currentLocale.languageCode.toUpperCase(),
              style: const TextStyle(
                color: AppTheme.primaryDark,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ],
        ),
      ),
    ),
  );
}
