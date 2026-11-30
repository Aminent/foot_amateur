import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Composants communs aux pages Statistiques (coach et joueur).

const statsInk = Color(0xFF0F172A);
const statsMuted = Color(0xFF64748B);
const statsBg = Color(0xFFF4F6FA);

/// Nombre qui défile de 0 à [value].
class CountUp extends StatelessWidget {
  final num value;
  final TextStyle style;
  final Duration duration;
  final String suffix;
  const CountUp(this.value, {super.key, required this.style, this.duration = const Duration(milliseconds: 1100), this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    final isInt = value == value.roundToDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutExpo,
      builder: (_, v, __) => Text(
        '${isInt ? v.round() : v.toStringAsFixed(1)}$suffix',
        style: style.copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
      ),
    );
  }
}

class StatKpi {
  final String label;
  final num value;
  final IconData icon;
  final Color color;
  final String suffix;
  const StatKpi(this.label, this.value, this.icon, this.color, {this.suffix = ''});
}

/// Carte d'en-tête sombre : badge, sous-titre et grille de KPI animés.
class StatsHero extends StatelessWidget {
  final IconData badgeIcon;
  final String badge;
  final String? trailing;
  final List<StatKpi> kpis;
  const StatsHero({super.key, required this.badgeIcon, required this.badge, this.trailing, required this.kpis});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withOpacity(0.3), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(
          right: -40,
          top: -40,
          child: Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(0.05)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(badgeIcon, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(badge, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ]),
              ),
              const Spacer(),
              if (trailing != null)
                Text(trailing!, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 18),
            LayoutBuilder(builder: (context, c) {
              final w = (c.maxWidth - 10) / 2;
              return Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < kpis.length; i++)
                  _StaggerIn(
                    index: i,
                    child: Container(
                      width: w,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.08)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(color: kpis[i].color.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                            child: Icon(kpis[i].icon, size: 15, color: kpis[i].color),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(kpis[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        CountUp(kpis[i].value,
                            suffix: kpis[i].suffix,
                            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
              ]);
            }),
          ]),
        ),
      ]),
    );
  }
}

/// Apparition décalée (fondu + glissement) selon l'index.
class _StaggerIn extends StatelessWidget {
  final int index;
  final Widget child;
  const _StaggerIn({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 90),
      curve: Curves.easeOutCubic,
      builder: (_, t, c) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: c)),
      child: child,
    );
  }
}

class StatsSectionTitle extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color color;
  final Widget? trailing;
  const StatsSectionTitle(this.title, {super.key, this.icon, this.color = statsInk, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 24, 2, 12),
        child: Row(children: [
          if (icon != null) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: statsInk))),
          if (trailing != null) trailing!,
        ]),
      );
}

class StatBarItem {
  final String label;
  final num value;
  final IconData icon;
  const StatBarItem(this.label, this.value, this.icon);
}

/// Carte blanche avec une ligne par stat et une barre animée relative au maximum du groupe.
class StatBarsCard extends StatelessWidget {
  final List<StatBarItem> items;
  final Color color;
  const StatBarsCard({super.key, required this.items, required this.color});

  @override
  Widget build(BuildContext context) {
    final maxV = items.fold<num>(0, (a, b) => b.value > a ? b.value : a);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(11)),
                child: Icon(items[i].icon, size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(items[i].label,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: statsInk)),
                    ),
                    CountUp(items[i].value,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: statsInk)),
                  ]),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Stack(children: [
                      Container(height: 6, color: color.withOpacity(0.10)),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: maxV == 0 ? 0 : items[i].value / maxV),
                        duration: Duration(milliseconds: 800 + i * 120),
                        curve: Curves.easeOutCubic,
                        builder: (_, f, __) => FractionallySizedBox(
                          widthFactor: f.clamp(0.0, 1.0),
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [color.withOpacity(0.7), color]),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
          if (i < items.length - 1) const Divider(height: 1, indent: 48),
        ],
      ]),
    );
  }
}

/// Radar sombre qui se déploie depuis le centre.
class AnimatedRadar extends StatelessWidget {
  final Map<String, double> skills; // valeurs 0..100
  final Color color;
  final double height;
  const AnimatedRadar({super.key, required this.skills, this.color = const Color(0xFF60A5FA), this.height = 290});

  @override
  Widget build(BuildContext context) {
    final overall = skills.isEmpty ? 0.0 : skills.values.fold(0.0, (a, b) => a + b) / skills.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(color: statsInk, borderRadius: BorderRadius.circular(22)),
      child: Column(children: [
        Row(children: [
          const Expanded(
            child: Text('Profil joueur', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          Text('Note globale ', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
          CountUp(overall.round(), style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
        ]),
        SizedBox(
          height: height,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutBack,
            builder: (_, t, __) => CustomPaint(
              painter: _RadarPainter(skills, color, t),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ]),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final Map<String, double> skills;
  final Color color;
  final double t;
  _RadarPainter(this.skills, this.color, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final n = skills.length;
    if (n < 3) return;
    final center = Offset(size.width / 2, size.height / 2 + 4);
    final radius = math.min(size.width, size.height) / 2 - 34;
    final step = 2 * math.pi / n;
    Offset at(int i, double r) {
      final a = i * step - math.pi / 2;
      return Offset(center.dx + r * math.cos(a), center.dy + r * math.sin(a));
    }

    // Anneaux polygonaux
    final ring = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var k = 1; k <= 4; k++) {
      final p = Path()..addPolygon([for (var i = 0; i < n; i++) at(i, radius * k / 4)], true);
      canvas.drawPath(p, ring);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, at(i, radius), ring);
    }

    // Polygone des valeurs (croissance animée)
    final pts = [
      for (var i = 0; i < n; i++) at(i, radius * (skills.values.elementAt(i) / 100).clamp(0.0, 1.0) * t.clamp(0.0, 1.1)),
    ];
    final poly = Path()..addPolygon(pts, true);
    canvas.drawPath(
      poly,
      Paint()
        ..shader = RadialGradient(colors: [color.withOpacity(0.55), color.withOpacity(0.15)])
            .createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawPath(
      poly,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in pts) {
      canvas.drawCircle(p, 4, Paint()..color = statsInk);
      canvas.drawCircle(p, 2.8, Paint()..color = color);
    }

    // Libellés + valeur
    for (var i = 0; i < n; i++) {
      final lp = at(i, radius + 20);
      final tp = TextPainter(
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        text: TextSpan(children: [
          TextSpan(
              text: skills.keys.elementAt(i).replaceAll('\n', ' '),
              style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 9.5, fontWeight: FontWeight.w700)),
          TextSpan(
              text: '\n${skills.values.elementAt(i).round()}',
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
        ]),
      )..layout(maxWidth: 70);
      tp.paint(canvas, Offset(lp.dx - tp.width / 2, lp.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.t != t || old.skills != skills;
}

/// Sélecteur de stat en pastilles.
class StatChips extends StatelessWidget {
  final List<({String key, String label, Color color})> options;
  final String selected;
  final ValueChanged<String> onSelect;
  const StatChips({super.key, required this.options, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final o = options[i];
          final sel = o.key == selected;
          return GestureDetector(
            onTap: () => onSelect(o.key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel ? statsInk : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: sel ? statsInk : const Color(0xFFE2E8F0)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: o.color, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(o.label,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : statsInk)),
              ]),
            ),
          );
        },
      ),
    );
  }
}
