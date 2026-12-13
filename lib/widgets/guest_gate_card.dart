import 'package:flutter/material.dart';

import '../screens/auth_screen.dart';
import '../theme/app_theme.dart';

class GuestGateCard extends StatelessWidget {
  final String screenTitle;
  final String cardTitle;
  final String description;
  final IconData icon;

  const GuestGateCard({
    super.key,
    required this.screenTitle,
    required this.cardTitle,
    required this.description,
    this.icon = Icons.pets_rounded,
  });

  void _openAuth(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
    navigator.push(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 32,
            ),
            decoration: BoxDecoration(
              color: AppTheme.pastelPink.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppTheme.pastelPink.withValues(alpha: 0.65),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.deepPlum.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    size: 38,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  cardTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppTheme.deepPlum.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => _openAuth(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.deepPlum,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Giriş Yap',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}