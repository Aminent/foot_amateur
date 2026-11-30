import 'package:flutter/material.dart';

/// Composants communs aux pages Entraînement (coach et joueur).

class TrainingStyle {
  final Color color;
  final Color deep;
  final IconData icon;
  final String label;
  const TrainingStyle(this.color, this.deep, this.icon, this.label);

  /// Accepte la valeur brute (technique…) ou le libellé (Technique…).
  static TrainingStyle of(dynamic type) {
    switch ((type ?? '').toString().toLowerCase()) {
      case 'technique':
        return const TrainingStyle(Color(0xFF1A73E8), Color(0xFF0B4FB3), Icons.sports_soccer_rounded, 'Technique');
      case 'tactique':
        return const TrainingStyle(Color(0xFF7C3AED), Color(0xFF5B21B6), Icons.schema_rounded, 'Tactique');
      case 'physique':
        return const TrainingStyle(Color(0xFFF97316), Color(0xFFC2410C), Icons.directions_run_rounded, 'Physique');
      case 'match':
        return const TrainingStyle(Color(0xFF16A34A), Color(0xFF166534), Icons.stadium_rounded, 'Match');
      default:
        return const TrainingStyle(Color(0xFF0EA5B7), Color(0xFF0E7490), Icons.fitness_center_rounded, 'Séance');
    }
  }
}

const _months = ['JANV', 'FÉVR', 'MARS', 'AVR', 'MAI', 'JUIN', 'JUIL', 'AOÛT', 'SEPT', 'OCT', 'NOV', 'DÉC'];
const _days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

/// Lit « dd/MM/yyyy » (+ « HH:mm ») ou une date ISO.
DateTime? trainingDate(Map<String, dynamic> s) {
  final raw = (s['rawDate'] ?? s['date'] ?? '').toString();
  final iso = DateTime.tryParse(raw);
  if (iso != null) return iso.toLocal();
  final p = raw.split('/');
  if (p.length != 3) return null;
  final d = int.tryParse(p[0]), m = int.tryParse(p[1]), y = int.tryParse(p[2]);
  if (d == null || m == null || y == null) return null;
  final t = (s['time'] ?? '').toString().split(':');
  final h = t.length == 2 ? int.tryParse(t[0]) ?? 0 : 0;
  final mi = t.length == 2 ? int.tryParse(t[1]) ?? 0 : 0;
  return DateTime(y, m, d, h, mi);
}

bool trainingIsDone(Map<String, dynamic> s) {
  final st = (s['statusRaw'] ?? s['status'] ?? '').toString().toLowerCase();
  return st == 'completed' || st.startsWith('termin');
}

bool trainingIsCancelled(Map<String, dynamic> s) {
  final st = (s['statusRaw'] ?? s['status'] ?? '').toString().toLowerCase();
  return st == 'cancelled' || st.startsWith('annul');
}

String relativeDay(DateTime d) {
  final today = DateTime.now();
  final a = DateTime(today.year, today.month, today.day);
  final b = DateTime(d.year, d.month, d.day);
  final diff = b.difference(a).inDays;
  if (diff == 0) return "Aujourd'hui";
  if (diff == 1) return 'Demain';
  if (diff == -1) return 'Hier';
  if (diff > 1 && diff < 7) return 'Dans $diff jours';
  if (diff < -1 && diff > -7) return 'Il y a ${-diff} jours';
  return '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1].toLowerCase()}';
}

/// Bandeau de la semaine en cours : un point par séance, jour sélectionnable.
class WeekStrip extends StatelessWidget {
  final List<Map<String, dynamic>> sessions;
  final DateTime? selected;
  final ValueChanged<DateTime?> onSelect;
  const WeekStrip({super.key, required this.sessions, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Row(
        children: List.generate(7, (i) {
          final day = monday.add(Duration(days: i));
          final daySessions = sessions.where((s) {
            final d = trainingDate(s);
            return d != null && d.year == day.year && d.month == day.month && d.day == day.day;
          }).toList();
          final isToday = day.day == now.day && day.month == now.month && day.year == now.year;
          final isSel = selected != null && selected!.day == day.day && selected!.month == day.month && selected!.year == day.year;
          return Expanded(
            child: GestureDetector(
              onTap: () => onSelect(isSel ? null : day),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSel ? const Color(0xFF0F172A) : isToday ? const Color(0xFFE8F0FE) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(children: [
                  Text(_days[i],
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isSel ? Colors.white70 : const Color(0xFF94A3B8))),
                  const SizedBox(height: 4),
                  Text('${day.day}',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: isSel ? Colors.white : isToday ? const Color(0xFF1A73E8) : const Color(0xFF0F172A))),
                  const SizedBox(height: 5),
                  SizedBox(
                    height: 6,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: daySessions.take(3).map((s) {
                        return Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(color: TrainingStyle.of(s['typeRaw'] ?? s['type']).color, shape: BoxShape.circle),
                        );
                      }).toList(),
                    ),
                  ),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Grande carte « Prochaine séance » en dégradé.
class NextSessionHero extends StatelessWidget {
  final Map<String, dynamic> session;
  final VoidCallback? onTap;
  final Widget? trailing;
  const NextSessionHero({super.key, required this.session, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final st = TrainingStyle.of(session['typeRaw'] ?? session['type']);
    final d = trainingDate(session);
    final loc = (session['location'] ?? '').toString();
    final dur = (session['duration'] ?? '').toString();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [st.color, st.deep], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: st.color.withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(
            right: -24,
            bottom: -30,
            child: Icon(st.icon, size: 150, color: Colors.white.withOpacity(0.10)),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                  child: const Text('PROCHAINE SÉANCE',
                      style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
                ),
                const Spacer(),
                if (d != null)
                  Text(relativeDay(d),
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 14),
              Text(session['title'] ?? 'Séance',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 4),
              Text(st.label, style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if ((session['time'] ?? '').toString().isNotEmpty) _pill(Icons.schedule_rounded, session['time'].toString()),
                if (dur.isNotEmpty && dur != 'null') _pill(Icons.timer_outlined, dur),
                if (loc.isNotEmpty) _pill(Icons.place_rounded, loc),
              ]),
              if (trailing != null) ...[const SizedBox(height: 14), trailing!],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

/// Carte de séance : bloc date coloré à gauche, infos à droite, pied optionnel.
class SessionCard extends StatelessWidget {
  final Map<String, dynamic> session;
  final VoidCallback? onTap;
  final Widget? footer;
  final Widget? trailing;
  const SessionCard({super.key, required this.session, this.onTap, this.footer, this.trailing});

  @override
  Widget build(BuildContext context) {
    final st = TrainingStyle.of(session['typeRaw'] ?? session['type']);
    final d = trainingDate(session);
    final done = trainingIsDone(session);
    final cancelled = trainingIsCancelled(session);
    final loc = (session['location'] ?? '').toString();
    final dur = (session['duration'] ?? '').toString();
    final time = (session['time'] ?? '').toString();
    final faded = done || cancelled;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Bloc date
                Container(
                  width: 58,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: faded ? const Color(0xFFF1F5F9) : st.color.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(children: [
                    Text(d != null ? _months[d.month - 1] : '—',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.6,
                            color: faded ? const Color(0xFF94A3B8) : st.color)),
                    Text(d != null ? '${d.day}' : '?',
                        style: TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w900, height: 1.1,
                            color: faded ? const Color(0xFF64748B) : st.deep)),
                    Text(d != null ? _days[d.weekday - 1] : '',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF94A3B8))),
                  ]),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(st.icon, size: 15, color: st.color),
                      const SizedBox(width: 5),
                      Text(st.label.toUpperCase(),
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: st.color)),
                      const Spacer(),
                      _status(done, cancelled),
                    ]),
                    const SizedBox(height: 6),
                    Text(session['title'] ?? 'Séance',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                          decoration: cancelled ? TextDecoration.lineThrough : null,
                        )),
                    const SizedBox(height: 6),
                    Wrap(spacing: 12, runSpacing: 4, children: [
                      if (time.isNotEmpty) _meta(Icons.schedule_rounded, time),
                      if (dur.isNotEmpty && dur != 'null') _meta(Icons.timer_outlined, dur),
                      if (loc.isNotEmpty) _meta(Icons.place_outlined, loc),
                    ]),
                  ]),
                ),
                if (trailing != null) trailing!,
              ]),
              if (footer != null) ...[
                const SizedBox(height: 12),
                footer!,
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: const Color(0xFF94A3B8)),
        const SizedBox(width: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Text(text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
        ),
      ]);

  Widget _status(bool done, bool cancelled) {
    if (!done && !cancelled) return const SizedBox.shrink();
    final c = done ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(done ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 14, color: c),
      const SizedBox(width: 3),
      Text(done ? 'Terminée' : 'Annulée', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c)),
    ]);
  }
}

/// Titre de section simple.
class TrainingSectionTitle extends StatelessWidget {
  final String text;
  final int? count;
  const TrainingSectionTitle(this.text, {super.key, this.count});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Row(children: [
          Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(10)),
              child: Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
            ),
          ],
        ]),
      );
}
