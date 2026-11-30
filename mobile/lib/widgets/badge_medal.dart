import 'package:flutter/material.dart';

/// Médaille de récompense : écusson en dégradé selon la rareté,
/// liseré clair, reflet et icône Material selon le type de badge.
/// Remplace l'affichage des emoji enregistrés en base.
class BadgeMedal extends StatelessWidget {
  final String? type;
  final String? rarity;
  final double size;

  const BadgeMedal({super.key, this.type, this.rarity, this.size = 56});

  static List<Color> rarityColors(String? rarity) {
    switch (rarity) {
      case 'uncommon':
        return const [Color(0xFF4ADE80), Color(0xFF15803D)];
      case 'rare':
        return const [Color(0xFF60A5FA), Color(0xFF1D4ED8)];
      case 'epic':
        return const [Color(0xFFC084FC), Color(0xFF6D28D9)];
      case 'legendary':
        return const [Color(0xFFFCD34D), Color(0xFFD97706)];
      default:
        return const [Color(0xFFCBD5E1), Color(0xFF64748B)];
    }
  }

  static IconData iconFor(String? type) {
    switch (type) {
      case 'training':
        return Icons.fitness_center_rounded;
      case 'match':
        return Icons.sports_soccer_rounded;
      case 'achievement':
        return Icons.star_rounded;
      case 'participation':
        return Icons.handshake_rounded;
      case 'excellence':
        return Icons.workspace_premium_rounded;
      case 'tournament':
        return Icons.emoji_events_rounded;
      case 'milestone':
        return Icons.flag_rounded;
      case 'special':
        return Icons.auto_awesome_rounded;
      default:
        return Icons.military_tech_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = rarityColors(rarity);
    return SizedBox(
      width: size,
      height: size * 1.12,
      child: CustomPaint(
        painter: _ShieldPainter(c),
        child: Padding(
          padding: EdgeInsets.only(bottom: size * 0.12),
          child: Center(
            child: Icon(
              iconFor(type),
              size: size * 0.46,
              color: Colors.white,
              shadows: [Shadow(color: c.last.withOpacity(0.7), blurRadius: 4, offset: const Offset(0, 1.5))],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  final List<Color> colors;
  _ShieldPainter(this.colors);

  Path _shield(Size s, double inset) {
    final w = s.width, h = s.height, i = inset;
    return Path()
      ..moveTo(w / 2, i)
      ..cubicTo(w * 0.68, h * 0.08 + i, w * 0.86, h * 0.1 + i, w - i, h * 0.12 + i)
      ..lineTo(w - i, h * 0.48)
      ..cubicTo(w - i, h * 0.74, w * 0.72, h * 0.9 - i, w / 2, h - i)
      ..cubicTo(w * 0.28, h * 0.9 - i, i, h * 0.74, i, h * 0.48)
      ..lineTo(i, h * 0.12 + i)
      ..cubicTo(w * 0.14, h * 0.1 + i, w * 0.32, h * 0.08 + i, w / 2, i)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _shield(size, 0);
    canvas.drawShadow(outer, colors.last, 4, false);
    // Liseré
    canvas.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white, colors.first.withOpacity(0.9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );
    // Corps
    final inner = _shield(size, size.width * 0.07);
    canvas.drawPath(
      inner,
      Paint()
        ..shader = LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );
    // Reflet
    canvas.save();
    canvas.clipPath(inner);
    canvas.drawOval(
      Rect.fromLTWH(-size.width * 0.2, -size.height * 0.45, size.width * 1.1, size.height * 0.8),
      Paint()..color = Colors.white.withOpacity(0.18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShieldPainter old) => old.colors != colors;
}
