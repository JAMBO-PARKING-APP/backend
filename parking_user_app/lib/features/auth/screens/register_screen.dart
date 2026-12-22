import 'package:flutter/material.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/features/common/models/country_model.dart';
import 'package:parking_user_app/features/auth/providers/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:parking_user_app/features/parking/providers/country_provider.dart';
import 'package:parking_user_app/core/settings_provider.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _countryCode = 'UG';
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCountries();
    });
  }

  Future<void> _loadCountries() async {
    final countryProvider = context.read<CountryProvider>();
    await countryProvider.loadCountries();
    if (!mounted) return;

    final countries = _countriesWithDialCodes(countryProvider.countries);
    if (countries.isNotEmpty &&
        !countries.any((country) => country.code == _countryCode)) {
      setState(() {
        _countryCode = countries.any((country) => country.code == 'UG')
            ? 'UG'
            : countries.first.code;
      });
    }
  }

  List<Country> _countriesWithDialCodes(List<Country> countries) => countries
      .where((country) => country.phoneCode.trim().isNotEmpty)
      .toList();

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.primaryDark, AppTheme.primaryColor],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: Colors.white,
                            child: Icon(
                              Icons.local_parking_rounded,
                              color: AppTheme.primaryColor,
                              size: 28,
                            ),
                          ),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PARK SMARTER',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Your next trip starts here',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Create your account',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'A few details are all you need to get started.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 18),
                            Consumer<SettingsProvider>(
                              builder: (context, settings, _) {
                                return DropdownButtonFormField<String>(
                                  initialValue:
                                      settings.currentLocale.languageCode,
                                  decoration: const InputDecoration(
                                    labelText: 'App language',
                                    prefixIcon: Icon(Icons.translate_rounded),
                                  ),
                                  items: settings.supportedLocales
                                      .map(
                                        (locale) => DropdownMenuItem(
                                          value: locale.languageCode,
                                          child: Text(
                                            SettingsProvider
                                                    .languageNames[locale
                                                    .languageCode] ??
                                                locale.languageCode,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (languageCode) {
                                    if (languageCode != null) {
                                      settings.setLanguage(
                                        Locale(languageCode),
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                            const SizedBox(height: 22),
                            TextFormField(
                              controller: _firstName,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.givenName],
                              decoration: const InputDecoration(
                                labelText: 'First name',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _lastName,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.familyName],
                              decoration: const InputDecoration(
                                labelText: 'Last name',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            Consumer<CountryProvider>(
                              builder: (context, countryProv, _) {
                                if (countryProv.isLoading &&
                                    countryProv.countries.isEmpty) {
                                  return const SizedBox(
                                    height: 50,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                final countries = _countriesWithDialCodes(
                                  countryProv.countries,
                                );
                                if (countries.isEmpty) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        countryProv.errorMessage ??
                                            'No countries with phone codes are available.',
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: countryProv.isLoading
                                            ? null
                                            : _loadCountries,
                                        child: const Text(
                                          'Retry loading countries',
                                        ),
                                      ),
                                    ],
                                  );
                                }
                                final selectedCode =
                                    countries.any(
                                      (country) => country.code == _countryCode,
                                    )
                                    ? _countryCode
                                    : countries.first.code;
                                return DropdownButtonFormField<String>(
                                  initialValue: selectedCode,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Country / calling code',
                                    prefixIcon: Icon(Icons.public_rounded),
                                  ),
                                  items: countries.map((c) {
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
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Phone number',
                                hintText: 'Local number without country code',
                                prefixIcon: Icon(Icons.phone_rounded),
                              ),
                              validator: (value) {
                                final digits =
                                    value?.replaceAll(RegExp(r'\D'), '') ?? '';
                                return digits.length < 6
                                    ? 'Enter a valid phone number'
                                    : null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Email (optional)',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: (value) {
                                final email = value?.trim() ?? '';
                                if (email.isNotEmpty && !email.contains('@')) {
                                  return 'Enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _password,
                              obscureText: _obscurePassword,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (value) =>
                                  value == null || value.length < 6
                                  ? 'Minimum 6 characters'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _confirm,
                              obscureText: _obscureConfirm,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                labelText: 'Confirm password',
                                prefixIcon: const Icon(
                                  Icons.lock_reset_rounded,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (value) => value != _password.text
                                  ? 'Passwords do not match'
                                  : null,
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed:
                                    auth.status == AuthStatus.authenticating
                                    ? null
                                    : _submit,
                                child: auth.status == AuthStatus.authenticating
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('Create account'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text(
                                'Already have an account? Sign in',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final countries = _countriesWithDialCodes(
      context.read<CountryProvider>().countries,
    );
    if (countries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Load a country before creating an account.'),
        ),
      );
      return;
    }
    final selectedCountry = countries.firstWhere(
      (country) => country.code == _countryCode,
      orElse: () => countries.first,
    );
    final enteredPhone = _phone.text.trim();
    final phoneDigits = enteredPhone.replaceAll(RegExp(r'\D'), '');
    final phoneNumber = enteredPhone.startsWith('+')
        ? '+$phoneDigits'
        : '${selectedCountry.phoneCode}'
              '${selectedCountry.code == 'UG' && phoneDigits.startsWith('0') ? phoneDigits.substring(1) : phoneDigits}';

    final success = await context.read<AuthProvider>().register(
      phoneNumber: phoneNumber,
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      email: _email.text.trim(),
      password: _password.text,
      passwordConfirm: _confirm.text,
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.read<AuthProvider>().errorMessage ?? 'Registration failed',
          ),
        ),
      );
    }
  }
}
