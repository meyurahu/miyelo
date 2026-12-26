import 'package:flutter/material.dart';

class LivingScoreBadge extends StatelessWidget {
  final int score;
  final bool isCompleted;
  final bool compact; // Avatar köşesi veya küçük satırlar için

  const LivingScoreBadge({
    super.key,
    required this.score,
    this.isCompleted = true,
    this.compact = false,
  });

  Color get _badgeColor {
    if (!isCompleted) return Colors.grey;
    if (score >= 85) return const Color(0xFF2E7D32); // Altın/Yeşil güven
    if (score >= 65) return const Color(0xFF7E57C2); // Lavanta/Mor iyi yuva
    return const Color(0xFFD81B60); // Pembe geliştirilebilir
  }

  String get _tierLabel {
    if (!isCompleted) return 'Test Bekleniyor';
    if (score >= 85) return 'Altın Yuva';
    if (score >= 65) return 'Hazır Yuva';
    return 'Başlangıç';
  }

  IconData get _icon {
    if (!isCompleted) return Icons.shield_outlined;
    if (score >= 85) return Icons.verified_rounded;
    if (score >= 65) return Icons.shield_rounded;
    return Icons.pets_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final color = _badgeColor;

    // Küçük rozet (örn: profil fotosu köşesi, Pati Akışı, arama listesi)
    if (compact) {
      if (!isCompleted) return const SizedBox.shrink();
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.4), width: 0.9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 12, color: color),
            const SizedBox(width: 3),
            Text(
              '$score',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      );
    }

    // Tam rozet (profil ekranı ve başvuru kartları için)
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            isCompleted ? '$_tierLabel • $score/100' : _tierLabel,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}