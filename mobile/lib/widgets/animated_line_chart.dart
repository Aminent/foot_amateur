import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Graphique en courbe animé (port Flutter du composant « ChartLine ») :
/// carte sombre, compteur qui défile, courbe lissée tracée de gauche à droite,
/// remplissage en pointillés révélé progressivement, grille en tirets,
/// dernier point qui rebondit puis pulse, repère + info-bulle au toucher.
class AnimatedLineChart extends StatefulWidget {
  final String title;
  final String? description;
  final List<String> labels;
  final List<double> values;
  final Color color;
  final double height;

  /// « sum » ou « last » : chiffre affiché en titre.
  final bool headlineIsSum;

  /// Si vrai, une baisse est positive (ex. buts encaissés).
  final bool lowerIsBetter;
  final String Function(int index)? tooltipTitle;
  final String Function(int index)? tooltipBody;
  final Color Function(int index)? labelColor;

  const AnimatedLineChart({
    super.key,
    required this.title,
    this.description,
    required this.labels,
    required this.values,
    this.color = const Color(0xFF60A5FA),
    this.height = 170,
    this.headlineIsSum = true,
    this.lowerIsBetter = false,
    this.tooltipTitle,
    this.tooltipBody,
    this.labelColor,
  });

  @override
  State<AnimatedLineChart> createState() => _AnimatedLineChartState();
}

class _AnimatedLineChartState extends State<AnimatedLineChart> with TickerProviderStateMixin {
  // Thème « dark » du composant d'origine.
  static const _bg = Color(0xFF0F172A);
  static const _fg = Color(0xFFF1F5F9);
  static const _muted = Color(0xFF94A3B8);
  static const _grid = Color(0xFF334155);

  static const _duration = 1.2; // secondes, comme le composant
  late final AnimationController _reveal; // tracé + remplissage + compteur
  late final AnimationController _pulse; // halo du dernier point
  int? _active;

  @override
  void initState() {
    super.initState();
    // Durée totale = tracé (1.2 s) + rebond du dernier point.
    _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..forward();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
    _reveal.addStatusListener((s) {
      if (s == AnimationStatus.completed) _pulse.repeat();
    });
  }

  @override
  void didUpdateWidget(covariant AnimatedLineChart old) {
    super.didUpdateWidget(old);
    if (old.values.toString() != widget.values.toString()) {
      _pulse.stop();
      _reveal.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    _pulse.dispose();
    super.dispose();
  }

  double get _headline {
    if (widget.values.isEmpty) return 0;
    return widget.headlineIsSum ? widget.values.fold(0.0, (a, b) => a + b) : widget.values.last;
  }

  /// Évolution : moyenne de la 2e moitié vs 1re moitié (plus parlant que 1er/dernier sur de petits entiers).
  double? get _delta {
    final v = widget.values;
    if (v.length < 2) return null;
    final h = v.length ~/ 2;
    final a = v.sublist(0, h).fold(0.0, (x, y) => x + y) / h;
    final b = v.sublist(v.length - h).fold(0.0, (x, y) => x + y) / h;
    if (a == 0) return b == 0 ? 0 : null;
    return (b - a) / a.abs() * 100;
  }

  @override
  Widget build(BuildContext context) {
    final delta = _delta;
    final good = delta == null ? null : (widget.lowerIsBetter ? delta <= 0 : delta >= 0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: _bg.withOpacity(0.25), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // En-tête : icône, titre, description
        Row(children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: widget.color.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.show_chart_rounded, size: 16, color: widget.color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.title,
                style: const TextStyle(color: _fg, fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          if (widget.description != null)
            Text(widget.description!, style: const TextStyle(color: _muted, fontSize: 11.5)),
        ]),
        const SizedBox(height: 10),
        // Chiffre clé (compteur animé) + pastille d'évolution
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          AnimatedBuilder(
            animation: _reveal,
            builder: (_, __) {
              // ease [0.16, 1, 0.3, 1] sur 1.2 s
              final t = Curves.easeOutExpo.transform((_reveal.value * 1.9 / _duration).clamp(0.0, 1.0));
              final v = _headline * t;
              final txt = _headline == _headline.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
              return Text(txt,
                  style: const TextStyle(
                      color: _fg, fontSize: 30, fontWeight: FontWeight.w800, fontFeatures: [ui.FontFeature.tabularFigures()]));
            },
          ),
          const SizedBox(width: 10),
          if (delta != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (good! ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(delta >= 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    size: 12, color: good ? const Color(0xFF4ADE80) : const Color(0xFFF87171)),
                const SizedBox(width: 2),
                Text('${delta.abs().toStringAsFixed(0)}%',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: good ? const Color(0xFF4ADE80) : const Color(0xFFF87171))),
              ]),
            ),
        ]),
        const SizedBox(height: 14),
        // Zone graphique
        SizedBox(
          height: widget.height + 26,
          child: LayoutBuilder(builder: (context, c) {
            final geo = _Geometry(widget.values, c.maxWidth, widget.height);
            void track(Offset p) {
              final n = widget.values.length;
              if (n == 0) return;
              final i = n <= 1 ? 0 : (((p.dx - geo.padL) / geo.plotW) * (n - 1)).round().clamp(0, n - 1);
              if (i != _active) setState(() => _active = i);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => track(d.localPosition),
              onHorizontalDragStart: (d) => track(d.localPosition),
              onHorizontalDragUpdate: (d) => track(d.localPosition),
              onHorizontalDragEnd: (_) => setState(() => _active = null),
              onTapUp: (_) => Future.delayed(const Duration(seconds: 2), () {
                if (mounted) setState(() => _active = null);
              }),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_reveal, _pulse]),
                    builder: (_, __) => CustomPaint(
                      painter: _LinePainter(
                        geo: geo,
                        labels: widget.labels,
                        color: widget.color,
                        progress: _reveal.value * 1.9, // secondes écoulées
                        pulse: _pulse.isAnimating ? _pulse.value : null,
                        active: _active,
                        labelColor: widget.labelColor,
                      ),
                    ),
                  ),
                ),
                if (_active != null) _tooltip(geo, c.maxWidth),
              ]),
            );
          }),
        ),
      ]),
    );
  }

  Widget _tooltip(_Geometry geo, double width) {
    final i = _active!;
    final x = geo.xAt(i);
    final y = geo.yAt(widget.values[i]);
    const w = 150.0;
    final left = (x + 12 + w > width) ? x - 12 - w : x + 12;
    final top = (y - 30).clamp(0.0, widget.height - 60);
    return Positioned(
      left: left.clamp(0.0, width - w),
      top: top,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: 1,
          duration: const Duration(milliseconds: 150),
          child: Container(
            width: w,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _grid),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(widget.tooltipTitle?.call(i) ?? widget.labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(widget.tooltipBody?.call(i) ?? _fmt(widget.values[i]),
                      style: const TextStyle(color: _fg, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

String _fmt(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

class _Geometry {
  final List<double> values;
  final double width;
  final double height;
  late final List<double> ticks;
  late final double lo, hi, padL;
  static const padT = 10.0, padR = 12.0;

  _Geometry(this.values, this.width, this.height) {
    final maxV = values.isEmpty ? 1.0 : values.reduce(math.max);
    ticks = _niceTicks(0, math.max(maxV, 1), 4);
    lo = ticks.first;
    hi = math.max(ticks.last, lo + 1e-9);
    final longest = ticks.map((t) => _fmt(t).length).reduce(math.max);
    padL = longest * 6.4 + 14;
  }

  double get plotW => math.max(width - padL - padR, 1);
  double xAt(int i) => values.length <= 1 ? padL + plotW / 2 : padL + (i / (values.length - 1)) * plotW;
  double yAt(double v) => padT + (1 - (v - lo) / (hi - lo)) * (height - padT);
  double get baseY => yAt(lo);
  List<Offset> get points => [for (var i = 0; i < values.length; i++) Offset(xAt(i), yAt(values[i]))];

  static List<double> _niceTicks(double min, double max, int count) {
    final span = max - min;
    final raw = span / math.max(count, 1);
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final norm = raw / mag;
    final step = (norm <= 1 ? 1 : norm <= 2 ? 2 : norm <= 5 ? 5 : 10) * mag;
    final s = math.max(step, 1.0); // pas entier : on compte des buts/passes
    final top = (max / s).ceil() * s;
    return [for (double v = 0; v <= top + 1e-9; v += s) v];
  }
}

class _LinePainter extends CustomPainter {
  final _Geometry geo;
  final List<String> labels;
  final Color color;
  final double progress; // secondes écoulées depuis le début
  final double? pulse;
  final int? active;
  final Color Function(int)? labelColor;

  _LinePainter({
    required this.geo,
    required this.labels,
    required this.color,
    required this.progress,
    required this.pulse,
    required this.active,
    this.labelColor,
  });

  static const _duration = 1.2;
  static const _muted = Color(0xFF94A3B8);
  static const _grid = Color(0xFF334155);
  static const _bg = Color(0xFF0F172A);

  // ease [0.65, 0, 0.35, 1] ≈ easeInOutCubic
  double _ease(double t) => Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
  double _phase(double start, double dur) => _ease((progress - start) / dur);

  Path _smooth(List<Offset> pts) {
    final p = Path();
    if (pts.isEmpty) return p;
    p.moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) return p;
    // Courbe monotone (Catmull-Rom → Bézier), comme curve="smooth".
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i > 0 ? pts[i - 1] : pts[i];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      var c1 = p1 + (p2 - p0) / 6;
      var c2 = p2 - (p3 - p1) / 6;
      // évite que la courbe passe sous la ligne de base
      c1 = Offset(c1.dx, math.min(c1.dy, geo.baseY));
      c2 = Offset(c2.dx, math.min(c2.dy, geo.baseY));
      p.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return p;
  }

  void _text(Canvas c, String s, Offset at, Color col, {TextAlign align = TextAlign.center, double opacity = 1, FontWeight w = FontWeight.w500}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: col.withOpacity(opacity), fontSize: 11, fontWeight: w)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.center ? at.dx - tp.width / 2 : align == TextAlign.right ? at.dx - tp.width : at.dx;
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pts = geo.points;
    final n = pts.length;
    if (n == 0) return;

    // Grille en tirets + axe Y (fondu 0.5 s)
    final gridA = _phase(0, 0.5);
    final yLabA = _phase(0.1, 0.5);
    final dash = Paint()
      ..color = _grid.withOpacity(gridA)
      ..strokeWidth = 1;
    for (final v in geo.ticks) {
      final y = geo.yAt(v);
      for (double x = geo.padL; x < size.width - _Geometry.padR + 4; x += 7) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), dash);
      }
      _text(canvas, _fmt(v), Offset(geo.padL - 10, y), _muted, align: TextAlign.right, opacity: yLabA);
    }

    // Étiquettes X (apparition échelonnée)
    final every = math.max(1, (n * 26 / geo.plotW).ceil());
    for (var i = 0; i < n; i += every) {
      final a = _phase((i / math.max(n - 1, 1)) * _duration * 0.6, 0.4);
      final col = active == i ? const Color(0xFFF1F5F9) : (labelColor?.call(i) ?? _muted);
      _text(canvas, labels[i], Offset(pts[i].dx, geo.height + 13), col, opacity: a, w: FontWeight.w700);
    }

    final line = _smooth(pts);

    // Remplissage en pointillés révélé de gauche à droite (clip animé)
    final revealW = (size.width + 20) * _phase(0, _duration * 1.1);
    final area = Path.from(line)
      ..lineTo(pts.last.dx, geo.baseY)
      ..lineTo(pts.first.dx, geo.baseY)
      ..close();
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, -20, revealW, size.height + 40));
    canvas.clipPath(area);
    final dot = Paint()..color = color.withOpacity(0.55 * _phase(0, 0.4));
    for (double y = _Geometry.padT; y <= geo.baseY; y += 5) {
      for (double x = geo.padL - 5; x <= size.width; x += 5) {
        canvas.drawCircle(Offset(x + 1.25, y + 1.25), 1.1, dot);
        canvas.drawCircle(Offset(x + 3.75, y + 3.75), 1.1, dot);
      }
    }
    canvas.restore();

    // Tracé de la courbe (pathLength 0 → 1)
    final drawT = _phase(0, _duration);
    if (drawT > 0) {
      final stroke = Paint()
        ..color = color.withOpacity(_phase(0, 0.25))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final m in line.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * drawT), stroke);
      }
    }

    // Repère vertical au toucher
    if (active != null) {
      final x = pts[active!].dx;
      final cross = Paint()
        ..color = const Color(0xFFF1F5F9).withOpacity(0.25)
        ..strokeWidth = 1;
      for (double y = _Geometry.padT - 4; y < geo.height; y += 6) {
        canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 3, geo.height)), cross);
      }
    }

    // Dernier point : rebond (ressort) puis halo qui pulse
    final last = pts.last;
    final st = (progress - _duration * 0.95) / 0.6;
    if (st > 0) {
      final scale = Curves.elasticOut.transform(st.clamp(0.0, 1.0));
      if (pulse != null) {
        canvas.drawCircle(last, 7 * (1 + 1.4 * pulse!),
            Paint()..color = color.withOpacity(0.35 * (1 - pulse!)));
      }
      canvas.drawCircle(last, 7.5 * scale, Paint()..color = _bg);
      canvas.drawCircle(last, 4.5 * scale, Paint()..color = color);
    }

    // Point actif
    if (active != null) {
      final p = pts[active!];
      canvas.drawCircle(p, 6.5, Paint()..color = _bg);
      canvas.drawCircle(p, 5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.progress != progress || old.pulse != pulse || old.active != active || old.geo.width != geo.width;
}
