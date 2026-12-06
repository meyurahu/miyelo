import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();

  static const _countryCodes = [
    {'code': '+90', 'label': '🇹🇷 +90'},
    {'code': '+994', 'label': '🇦🇿 +994'},
    {'code': '+49', 'label': '🇩🇪 +49'},
    {'code': '+44', 'label': '🇬🇧 +44'},
    {'code': '+1', 'label': '🇺🇸 +1'},
    {'code': '+31', 'label': '🇳🇱 +31'},
    {'code': '+33', 'label': '🇫🇷 +33'},
  ];

  static const _cityDistricts = {
    'İstanbul': [
      'Kadıköy',
      'Üsküdar',
      'Beşiktaş',
      'Beyoğlu',
      'Ataşehir',
      'Maltepe',
      'Kartal',
      'Pendik',
      'Sancaktepe',
      'Ümraniye',
      'Şişli',
      'Bakırköy',
    ],
    'Ankara': [
      'Çankaya',
      'Yenimahalle',
      'Keçiören',
      'Etimesgut',
      'Mamak',
      'Gölbaşı',
    ],
    'İzmir': [
      'Karşıyaka',
      'Bornova',
      'Konak',
      'Buca',
      'Alsancak',
      'Urla',
    ],
    'Bursa': [
      'Nilüfer',
      'Osmangazi',
      'Yıldırım',
      'Mudanya',
    ],
    'Trabzon': [
      'Ortahisar',
      'Akçaabat',
      'Yomra',
      'Of',
    ],
    'Kocaeli': [
      'İzmit',
      'Gebze',
      'Darıca',
      'Kartepe',
    ],
    'Balıkesir': [
      'Altıeylül',
      'Karesi',
      'Bandırma',
      'Edremit',
      'Marmara',
    ],
  };

  static const _homeTypes = [
    'Daire',
    'Site İçi Daire',
    'Dubleks / Çatı Katı',
    'Müstakil Ev',
    'Bahçeli Ev',
    'Rezidans',
    'Öğrenci / Paylaşımlı Ev',
  ];

  String _selectedCountryCode = '+90';
  String _selectedCity = 'İstanbul';
  String _selectedDistrict = 'Kadıköy';
  String _selectedRole = 'both';
  String _selectedHomeType = 'Daire';

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _showForgotPasswordDialog() async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Şifremi Unuttum'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'E-posta adresini gir; şifreni yenileyebilmen için sıfırlama bağlantısı/kodu gönderelim.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: resetEmailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-posta Adresi',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(110, 42),
              ),
              child: const Text('Gönder'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final targetEmail = resetEmailController.text.trim();
    if (targetEmail.isEmpty || !targetEmail.contains('@')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen geçerli bir e-posta adresi girin.')),
      );
      return;
    }

    try {
      await _authService.sendPasswordResetEmail(targetEmail);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$targetEmail adresine şifre sıfırlama maili gönderildi. Gelen kutunu ve spam klasörünü kontrol et.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mail gönderilemedi: $e')),
      );
    }
  }

  Future<void> _submit() async {
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isLogin) {
        await _authService.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
      } else {
        await _authService.signUp(
          fullName: _fullNameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          countryCode: _selectedCountryCode,
          phone: _phoneController.text,
          city: _selectedCity,
          district: _selectedDistrict,
          role: _selectedRole,
          homeType: _selectedHomeType,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'İşlem sırasında bir hata oluştu: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final districts = _cityDistricts[_selectedCity] ?? const <String>[];

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 104,
                      height: 104,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Miyelo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isLogin
                      ? 'Sıcak bir yuva arayan patilerle buluş'
                      : 'Yeni bir dost sahiplen veya yuva bulmasına yardım et',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppTheme.deepPlum.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 20),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('Giriş Yap'),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Kayıt Ol'),
                    ),
                  ],
                  selected: {_isLogin},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _isLogin = selection.first;
                      _errorMessage = null;
                    });
                  },
                ),
                const SizedBox(height: 20),
                if (!_isLogin) ...[
                  TextFormField(
                    controller: _fullNameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Ad Soyad',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (value) {
                      if (_isLogin) return null;
                      if (value == null || value.trim().isEmpty) {
                        return 'Lütfen adınızı ve soyadınızı girin';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 124,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedCountryCode,
                          decoration: const InputDecoration(
                            labelText: 'Kod',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 14,
                            ),
                          ),
                          items: _countryCodes
                              .map(
                                (item) => DropdownMenuItem<String>(
                                  value: item['code'],
                                  child: Text(item['label']!),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedCountryCode = value);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Telefon Numarası',
                            hintText: '5XX XXX XX XX',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                          validator: (value) {
                            if (_isLogin) return null;
                            if (value == null || value.trim().length < 7) {
                              return 'Geçerli bir telefon numarası girin';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedCity,
                          decoration: const InputDecoration(
                            labelText: 'Şehir',
                            prefixIcon: Icon(Icons.location_city_outlined),
                          ),
                          items: _cityDistricts.keys
                              .map(
                                (city) => DropdownMenuItem<String>(
                                  value: city,
                                  child: Text(city),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() {
                                _selectedCity = value;
                                _selectedDistrict =
                                    _cityDistricts[value]!.first;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: districts.contains(_selectedDistrict)
                              ? _selectedDistrict
                              : districts.first,
                          decoration: const InputDecoration(
                            labelText: 'İlçe',
                            prefixIcon: Icon(Icons.place_outlined),
                          ),
                          items: districts
                              .map(
                                (district) => DropdownMenuItem<String>(
                                  value: district,
                                  child: Text(district),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedDistrict = value);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedRole,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kullanım Amacı',
                      prefixIcon: Icon(Icons.pets_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'both',
                        child: Text('Hem Sahiplenmek Hem Sahiplendirmek'),
                      ),
                      DropdownMenuItem(
                        value: 'adopter',
                        child: Text('Sadece Kedi Sahiplenmek İstiyorum'),
                      ),
                      DropdownMenuItem(
                        value: 'owner_or_shelter',
                        child: Text('İlan / Bakım / Barınak'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedRole = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedHomeType,
                    decoration: const InputDecoration(
                      labelText: 'Ev Tipi',
                      prefixIcon: Icon(Icons.home_outlined),
                    ),
                    items: _homeTypes
                        .map(
                          (type) => DropdownMenuItem<String>(
                            value: type,
                            child: Text(type),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedHomeType = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'E-posta Adresi',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (value) {
                    if (value == null || !value.contains('@')) {
                      return 'Geçerli bir e-posta adresi girin';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Şifre',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.length < 6) {
                      return 'Şifre en az 6 karakter olmalı';
                    }
                    return null;
                  },
                ),
                if (_isLogin)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isLoading ? null : _showForgotPasswordDialog,
                      child: const Text('Şifremi Unuttum'),
                    ),
                  ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isLogin ? 'Giriş Yap' : 'Hesap Oluştur'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}