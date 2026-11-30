import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'dart:math' as math;

import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../services/coach_service.dart';
import '../services/api_client.dart';
import '../widgets/custom_widgets.dart';
import '../widgets/stats_design.dart';
import '../widgets/animated_line_chart.dart';

// ─── helpers ──────────────────────────────────────────────────────────────────
int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

// ─── Position detection ───────────────────────────────────────────────────────
enum _Pos { gardien, defenseur, milieu, attaquant, autre }

_Pos _detectPos(String? raw) {
  if (raw == null) return _Pos.autre;
  final p = raw.toLowerCase();
  if (p.contains('gard') || p == 'gk') return _Pos.gardien;
  if (p.contains('def') || p == 'cb' || p == 'lb' || p == 'rb') return _Pos.defenseur;
  if (p.contains('mil') || p == 'cm' || p == 'cdm' || p == 'cam') return _Pos.milieu;
  if (p.contains('att') || p.contains('avant') || p == 'st' || p == 'cf' || p == 'lw' || p == 'rw') return _Pos.attaquant;
  return _Pos.autre;
}

Color _posColor(_Pos pos) {
  switch (pos) {
    case _Pos.gardien:   return const Color(0xFF3B82F6);
    case _Pos.defenseur: return const Color(0xFF10B981);
    case _Pos.milieu:    return const Color(0xFF8B5CF6);
    case _Pos.attaquant: return const Color(0xFFEF4444);
    case _Pos.autre:     return const Color(0xFF64748B);
  }
}

String _posLabel(_Pos pos) {
  switch (pos) {
    case _Pos.gardien:   return 'Gardien';
    case _Pos.defenseur: return 'Défenseur';
    case _Pos.milieu:    return 'Milieu';
    case _Pos.attaquant: return 'Attaquant';
    case _Pos.autre:     return 'Joueur';
  }
}

IconData _posIcon(_Pos pos) {
  switch (pos) {
    case _Pos.gardien:   return Icons.back_hand_outlined;
    case _Pos.defenseur: return Icons.shield_outlined;
    case _Pos.milieu:    return Icons.compare_arrows;
    case _Pos.attaquant: return Icons.sports_soccer;
    case _Pos.autre:     return Icons.person_outline;
  }
}

// ─── Radar axes per position ──────────────────────────────────────────────────
Map<String, double> _radarValues(_Pos pos, Map<String, dynamic> stats) {
  switch (pos) {
    case _Pos.gardien:
      return {
        'ARRÊTS':    (_toInt(stats['saves']) * 8.0).clamp(0, 99),
        'CLEAN SH.': (_toInt(stats['cleanSheets']) * 20.0).clamp(0, 99),
        'PASSES':    (_toInt(stats['passes']) * 0.8).clamp(0, 99),
        'RÉFLEXES':  (_toInt(stats['saves']) * 6.0 + _toInt(stats['penaltiesSaved']) * 15.0).clamp(0, 99),
        'POSITION':  (_toInt(stats['saves']) * 4.0 + _toInt(stats['cleanSheets']) * 10.0).clamp(0, 99),
        'AÉRIEN':    (_toInt(stats['aerialDuelsWon']) * 8.0 + _toInt(stats['clearances']) * 5.0).clamp(0, 99),
      };
    case _Pos.defenseur:
      return {
        'TACLES':   (_toInt(stats['tackles']) * 8.0).clamp(0, 99),
        'INTERC.':  (_toInt(stats['interceptions']) * 8.0).clamp(0, 99),
        'DÉGAG.':   (_toInt(stats['clearances']) * 6.0).clamp(0, 99),
        'PASSES':   (_toInt(stats['passes']) * 0.5).clamp(0, 99),
        'DUELS':    (_toInt(stats['duelsWon']) * 5.0).clamp(0, 99),
        'AÉRIEN':   (_toInt(stats['aerialDuelsWon']) * 8.0).clamp(0, 99),
      };
    case _Pos.milieu:
      return {
        'PASSES':    (_toInt(stats['passes']) * 0.5).clamp(0, 99),
        'PASSES D.': (_toInt(stats['assists']) * 15.0 + _toInt(stats['keyPasses']) * 8.0).clamp(0, 99),
        'BUTS':      (_toInt(stats['goals']) * 20.0).clamp(0, 99),
        'TACLES':    (_toInt(stats['tackles']) * 8.0).clamp(0, 99),
        'DRIBBLES':  (_toInt(stats['dribbles']) * 10.0).clamp(0, 99),
        'PHYSIQUE':  (_toInt(stats['minutesPlayed']) / 10.0).clamp(0, 99),
      };
    case _Pos.attaquant:
    case _Pos.autre:
      return {
        'BUTS':      (_toInt(stats['goals']) * 20.0).clamp(0, 99),
        'PASSES D.': (_toInt(stats['assists']) * 15.0).clamp(0, 99),
        'TIRS':      (_toInt(stats['shots']) * 5.0 + _toInt(stats['shotsOnTarget']) * 8.0).clamp(0, 99),
        'DRIBBLES':  (_toInt(stats['dribbles']) * 10.0).clamp(0, 99),
        'VITESSE':   (_toInt(stats['dribbles']) * 8.0 + _toInt(stats['offsides']) * 3.0).clamp(0, 99),
        'PHYSIQUE':  (_toInt(stats['minutesPlayed']) / 10.0).clamp(0, 99),
      };
  }
}

// ─── KPI items per position ───────────────────────────────────────────────────
class _KpiDef {
  final String label;
  final String key;
  final IconData icon;
  const _KpiDef(this.label, this.key, this.icon);
}

List<_KpiDef> _kpisForPos(_Pos pos) {
  switch (pos) {
    case _Pos.gardien:
      return [
        _KpiDef('Arrêts',        'saves',          Icons.pan_tool),
        _KpiDef('Clean sheets',  'cleanSheets',    Icons.verified),
        _KpiDef('Buts enc.',     'goalsConceded',  Icons.sports_soccer),
        _KpiDef('Pén. arrêtés', 'penaltiesSaved', Icons.security),
      ];
    case _Pos.defenseur:
      return [
        _KpiDef('Tacles',        'tackles',       Icons.shield),
        _KpiDef('Interceptions', 'interceptions', Icons.pan_tool),
        _KpiDef('Dégagements',   'clearances',    Icons.arrow_upward),
        _KpiDef('Duels gagnés',  'duelsWon',      Icons.emoji_events),
      ];
    case _Pos.milieu:
      return [
        _KpiDef('Passes',       'passes',    Icons.swap_horiz),
        _KpiDef('Passes clés',  'keyPasses', Icons.star),
        _KpiDef('Passes déc.',  'assists',   Icons.assistant),
        _KpiDef('Buts',         'goals',     Icons.sports_soccer),
      ];
    case _Pos.attaquant:
    case _Pos.autre:
      return [
        _KpiDef('Buts',         'goals',         Icons.sports_soccer),
        _KpiDef('Passes déc.',  'assists',       Icons.assistant),
        _KpiDef('Tirs',         'shots',         Icons.gps_fixed),
        _KpiDef('Tirs cadrés',  'shotsOnTarget', Icons.my_location),
      ];
  }
}

// ─── Secondary stats per position ─────────────────────────────────────────────
List<_KpiDef> _secondaryForPos(_Pos pos) {
  switch (pos) {
    case _Pos.gardien:
      return [
        _KpiDef('Passes',       'passes',        Icons.swap_horiz),
        _KpiDef('Passes clés',  'keyPasses',     Icons.star),
        _KpiDef('Dégagements',  'clearances',    Icons.arrow_upward),
        _KpiDef('Duels aériens','aerialDuelsWon',Icons.flight),
      ];
    case _Pos.defenseur:
      return [
        _KpiDef('Passes',       'passes',        Icons.swap_horiz),
        _KpiDef('Buts',         'goals',         Icons.sports_soccer),
        _KpiDef('Duels aériens','aerialDuelsWon',Icons.flight),
        _KpiDef('Fautes',       'foulsCommitted',Icons.report_problem),
      ];
    case _Pos.milieu:
      return [
        _KpiDef('Tacles',       'tackles',       Icons.shield),
        _KpiDef('Interceptions','interceptions', Icons.pan_tool),
        _KpiDef('Dribbles',     'dribbles',      Icons.directions_run),
        _KpiDef('Fautes',       'foulsCommitted',Icons.report_problem),
      ];
    case _Pos.attaquant:
    case _Pos.autre:
      return [
        _KpiDef('Passes',       'passes',    Icons.swap_horiz),
        _KpiDef('Dribbles',     'dribbles',  Icons.directions_run),
        _KpiDef('Hors-jeu',     'offsides',  Icons.flag),
        _KpiDef('Fautes',       'foulsCommitted',Icons.report_problem),
      ];
  }
}

// ─── Chart stat options per position ─────────────────────────────────────────
List<Map<String, dynamic>> _chartStatsForPos(_Pos pos) {
  switch (pos) {
    case _Pos.gardien:
      return [
        {'name': 'Arrêts',       'key': 'saves',        'icon': Icons.pan_tool,    'color': const Color(0xFF3B82F6)},
        {'name': 'Clean sheets', 'key': 'cleanSheets',  'icon': Icons.verified,    'color': const Color(0xFF10B981)},
        {'name': 'Buts enc.',    'key': 'goalsConceded','icon': Icons.sports_soccer,'color': const Color(0xFFEF4444)},
        {'name': 'Cartons j.',   'key': 'yellowCards',  'icon': Icons.warning,     'color': const Color(0xFFF59E0B)},
      ];
    case _Pos.defenseur:
      return [
        {'name': 'Tacles',       'key': 'tackles',      'icon': Icons.shield,      'color': const Color(0xFF3B82F6)},
        {'name': 'Interceptions','key': 'interceptions','icon': Icons.pan_tool,    'color': const Color(0xFF10B981)},
        {'name': 'Buts',         'key': 'goals',        'icon': Icons.sports_soccer,'color': const Color(0xFF8B5CF6)},
        {'name': 'Cartons j.',   'key': 'yellowCards',  'icon': Icons.warning,     'color': const Color(0xFFF59E0B)},
      ];
    case _Pos.milieu:
      return [
        {'name': 'Passes',       'key': 'passes',       'icon': Icons.swap_horiz,  'color': const Color(0xFF3B82F6)},
        {'name': 'Passes déc.',  'key': 'assists',      'icon': Icons.assistant,   'color': const Color(0xFF10B981)},
        {'name': 'Buts',         'key': 'goals',        'icon': Icons.sports_soccer,'color': const Color(0xFF8B5CF6)},
        {'name': 'Cartons j.',   'key': 'yellowCards',  'icon': Icons.warning,     'color': const Color(0xFFF59E0B)},
      ];
    case _Pos.attaquant:
    case _Pos.autre:
      return [
        {'name': 'Buts',         'key': 'goals',        'icon': Icons.sports_soccer,'color': const Color(0xFF10B981)},
        {'name': 'Passes déc.',  'key': 'assists',      'icon': Icons.assistant,   'color': const Color(0xFF3B82F6)},
        {'name': 'Tirs',         'key': 'shots',        'icon': Icons.gps_fixed,   'color': const Color(0xFF8B5CF6)},
        {'name': 'Cartons j.',   'key': 'yellowCards',  'icon': Icons.warning,     'color': const Color(0xFFF59E0B)},
      ];
  }
}

// ─── Page widget ──────────────────────────────────────────────────────────────
class CoachStatsPage extends StatefulWidget {
  final AuthController auth;
  const CoachStatsPage({super.key, required this.auth});

  @override
  State<CoachStatsPage> createState() => _CoachStatsPageState();
}

class _CoachStatsPageState extends State<CoachStatsPage> {
  late CoachService _coachService;
  late Future<List<Map<String, dynamic>>> _future;


  @override
  void initState() {
    super.initState();
    _coachService = CoachService(ApiClient(token: widget.auth.token));
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final teamData = await _coachService.getMyTeam();
    final players  = (teamData['players'] as List<dynamic>? ?? []);
    final result   = <Map<String, dynamic>>[];
    for (final p in players) {
      final pm    = p as Map<String, dynamic>;
      final stats = await _coachService.getPlayerStats(pm['id']);
      result.add({
        'id':           pm['id'],
        'name':         pm['name'] ?? 'Joueur',
        'position':     pm['position'] ?? '',
        'jerseyNumber': pm['jerseyNumber'],
        'isCaptain':    pm['isCaptain'] == true,
        'stats':        stats,
      });
    }
    return result;
  }

  String _sort = 'goals';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: statsBg,
      appBar: AppBar(
        title: const Text('Statistiques de l\'équipe'),
        backgroundColor: statsInk,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => setState(() { _future = _load(); }),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF1A73E8)));
          }
          if (snap.hasError) {
            return AppErrorWidget(message: snap.error.toString(), onRetry: () => setState(() { _future = _load(); }));
          }
          final players = snap.data ?? [];
          if (players.isEmpty) {
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Lottie.asset('assets/empty_state.json', width: 150, height: 150),
              const SizedBox(height: 16),
              Text('Aucune statistique disponible',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
            ]));
          }

          int sum(String k) => players.fold(0, (a, p) => a + _toInt((p['stats'] as Map?)?[k]));
          final matches = players.fold<int>(0, (a, p) => math.max(a, _toInt((p['stats'] as Map?)?['matchesPlayed'])));

          final sorted = [...players]..sort((a, b) =>
              _toInt((b['stats'] as Map?)?[_sort]).compareTo(_toInt((a['stats'] as Map?)?[_sort])));

          return RefreshIndicator(
            onRefresh: () async => setState(() { _future = _load(); }),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                StatsHero(
                  badgeIcon: Icons.groups_rounded,
                  badge: '${players.length} joueurs',
                  trailing: '$matches matchs · ${sum('minutesPlayed')} min',
                  kpis: [
                    StatKpi('Buts', sum('goals'), Icons.sports_soccer, const Color(0xFF4ADE80)),
                    StatKpi('Passes déc.', sum('assists'), Icons.assistant_rounded, const Color(0xFF60A5FA)),
                    StatKpi('Cartons jaunes', sum('yellowCards'), Icons.style_rounded, const Color(0xFFFBBF24)),
                    StatKpi('Cartons rouges', sum('redCards'), Icons.style_rounded, const Color(0xFFF87171)),
                  ],
                ),
                const StatsSectionTitle('Meilleurs joueurs', icon: Icons.emoji_events_rounded, color: Color(0xFFF59E0B)),
                Row(children: [
                  Expanded(child: _Podium(title: 'Buteurs', statKey: 'goals', players: players, color: const Color(0xFF16A34A))),
                  const SizedBox(width: 10),
                  Expanded(child: _Podium(title: 'Passeurs', statKey: 'assists', players: players, color: const Color(0xFF1A73E8))),
                ]),
                StatsSectionTitle('Effectif', icon: Icons.format_list_numbered_rounded, color: const Color(0xFF7C3AED),
                    trailing: Text('Trier', style: TextStyle(color: Colors.grey[500], fontSize: 12))),
                StatChips(
                  options: const [
                    (key: 'goals', label: 'Buts', color: Color(0xFF16A34A)),
                    (key: 'assists', label: 'Passes D.', color: Color(0xFF1A73E8)),
                    (key: 'minutesPlayed', label: 'Minutes', color: Color(0xFF0EA5B7)),
                    (key: 'matchesPlayed', label: 'Matchs', color: Color(0xFF7C3AED)),
                    (key: 'yellowCards', label: 'Cartons', color: Color(0xFFF59E0B)),
                  ],
                  selected: _sort,
                  onSelect: (k) => setState(() => _sort = k),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
                  ),
                  child: Column(children: [
                    for (var i = 0; i < sorted.length; i++) ...[
                      _PlayerRow(
                        rank: i + 1,
                        player: sorted[i],
                        sortKey: _sort,
                        best: _toInt((sorted.first['stats'] as Map?)?[_sort]),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => _PlayerStatsDetailPage(player: sorted[i])),
                        ),
                      ),
                      if (i < sorted.length - 1) const Divider(height: 1, indent: 70, endIndent: 16),
                    ],
                  ]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── Podium (top 3) ──────────────────────────────────────────────────────────
class _Podium extends StatelessWidget {
  final String title;
  final String statKey;
  final List<Map<String, dynamic>> players;
  final Color color;
  const _Podium({required this.title, required this.statKey, required this.players, required this.color});

  @override
  Widget build(BuildContext context) {
    final top = [...players.where((p) => _toInt((p['stats'] as Map?)?[statKey]) > 0)]
      ..sort((a, b) => _toInt((b['stats'] as Map?)?[statKey]).compareTo(_toInt((a['stats'] as Map?)?[statKey])));
    const medals = [Color(0xFFF59E0B), Color(0xFF94A3B8), Color(0xFFB45309)];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 8),
        if (top.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text('Aucun pour l\'instant', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
          )
        else
          for (var i = 0; i < math.min(3, top.length); i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: medals[i], shape: BoxShape.circle),
                  child: Center(
                      child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text((top[i]['name'] as String).split(' ').last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: statsInk)),
                ),
                CountUp(_toInt((top[i]['stats'] as Map?)?[statKey]),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
              ]),
            ),
      ]),
    );
  }
}

// ─── Ligne joueur du classement ──────────────────────────────────────────────
class _PlayerRow extends StatelessWidget {
  final int rank;
  final Map<String, dynamic> player;
  final String sortKey;
  final int best;
  final VoidCallback onTap;
  const _PlayerRow({required this.rank, required this.player, required this.sortKey, required this.best, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final stats = player['stats'] as Map? ?? {};
    final pos = _detectPos(player['position'] as String?);
    final c = _posColor(pos);
    final v = _toInt(stats[sortKey]);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          SizedBox(
            width: 20,
            child: Text('$rank', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.grey[400])),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
            child: Center(
              child: Text(player['jerseyNumber']?.toString() ?? '–',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: c)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(player['name'] ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: statsInk)),
                ),
                if (player['isCaptain'] == true) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF59E0B)),
                ],
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('$sortKey-${player['id']}'),
                  tween: Tween(begin: 0, end: best == 0 ? 0 : v / best),
                  duration: Duration(milliseconds: 700 + rank * 60),
                  curve: Curves.easeOutCubic,
                  builder: (_, f, __) => Stack(children: [
                    Container(height: 5, color: c.withOpacity(0.10)),
                    FractionallySizedBox(widthFactor: f.clamp(0.0, 1.0), child: Container(height: 5, color: c)),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          CountUp(v, key: ValueKey('c$sortKey-${player['id']}'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: statsInk)),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFCBD5E1)),
        ]),
      ),
    );
  }
}

// ─── Fiche statistique d'un joueur ───────────────────────────────────────────
class _PlayerStatsDetailPage extends StatefulWidget {
  final Map<String, dynamic> player;
  const _PlayerStatsDetailPage({required this.player});

  @override
  State<_PlayerStatsDetailPage> createState() => _PlayerStatsDetailPageState();
}

class _PlayerStatsDetailPageState extends State<_PlayerStatsDetailPage> {
  String? _stat;

  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    final stats = (p['stats'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final pos = _detectPos(p['position'] as String?);
    final c = _posColor(pos);
    final kpis = _kpisForPos(pos);
    final secondary = _secondaryForPos(pos);
    final perMatch = (stats['perMatchStats'] as List? ?? []).whereType<Map>().toList();
    final avail = perMatch.isEmpty ? <String>{} : perMatch.first.keys.map((k) => '$k').toSet();
    final opts = [
      for (final s in _chartStatsForPos(pos))
        if (avail.contains(s['key'])) (key: s['key'] as String, label: s['name'] as String, color: s['color'] as Color),
    ];
    for (final extra in [
      (key: 'goals', label: 'Buts', color: const Color(0xFF16A34A)),
      (key: 'assists', label: 'Passes D.', color: const Color(0xFF1A73E8)),
      (key: 'goalsAgainst', label: 'Buts encaissés', color: const Color(0xFFEF4444)),
    ]) {
      if (!opts.any((o) => o.key == extra.key) && avail.contains(extra.key)) opts.add(extra);
    }
    final sel = opts.isEmpty ? null : opts.firstWhere((o) => o.key == _stat, orElse: () => opts.first);
    final last = perMatch.length > 10 ? perMatch.sublist(perMatch.length - 10) : perMatch;

    return Scaffold(
      backgroundColor: statsBg,
      appBar: AppBar(
        backgroundColor: statsInk,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(p['name'] ?? 'Joueur'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          StatsHero(
            badgeIcon: _posIcon(pos),
            badge: '#${p['jerseyNumber'] ?? '–'} · ${_posLabel(pos)}',
            trailing: '${_toInt(stats['matchesPlayed'])} matchs',
            kpis: [
              for (final k in kpis) StatKpi(k.label, _toInt(stats[k.key]), k.icon, Color.lerp(c, Colors.white, 0.35)!),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedRadar(skills: _radarValues(pos, stats), color: Color.lerp(c, Colors.white, 0.3)!),
          if (sel != null) ...[
            StatsSectionTitle('Évolution par match', icon: Icons.show_chart_rounded, color: c),
            StatChips(options: opts, selected: sel.key, onSelect: (k) => setState(() => _stat = k)),
            const SizedBox(height: 12),
            AnimatedLineChart(
              key: ValueKey(sel.key),
              title: sel.label,
              description: '${last.length} derniers matchs',
              labels: [for (final m in last) '${m['result'] ?? ''}'],
              values: [for (final m in last) _toInt(m[sel.key]).toDouble()],
              color: Color.lerp(sel.color, Colors.white, 0.25)!,
              lowerIsBetter: sel.key == 'goalsAgainst' || sel.key == 'yellowCards' || sel.key == 'redCards',
              labelColor: (i) => last[i]['result'] == 'V'
                  ? const Color(0xFF4ADE80)
                  : last[i]['result'] == 'D'
                      ? const Color(0xFFF87171)
                      : const Color(0xFF94A3B8),
              tooltipTitle: (i) => 'vs ${last[i]['opponent'] ?? '?'} (${last[i]['goalsFor'] ?? 0}-${last[i]['goalsAgainst'] ?? 0})',
              tooltipBody: (i) => '${_toInt(last[i][sel.key])} · ${sel.label}',
            ),
          ],
          if (secondary.isNotEmpty) ...[
            StatsSectionTitle('Détail', icon: Icons.analytics_outlined, color: c),
            StatBarsCard(color: c, items: [for (final k in secondary) StatBarItem(k.label, _toInt(stats[k.key]), k.icon)]),
          ],
          const StatsSectionTitle('Temps de jeu & discipline', icon: Icons.timer_outlined, color: Color(0xFF0EA5B7)),
          StatBarsCard(color: const Color(0xFF0EA5B7), items: [
            StatBarItem('Minutes jouées', _toInt(stats['minutesPlayed']), Icons.timer_outlined),
            StatBarItem('Matchs joués', _toInt(stats['matchesPlayed']), Icons.sports),
            StatBarItem('Cartons jaunes', _toInt(stats['yellowCards']), Icons.style_rounded),
            StatBarItem('Cartons rouges', _toInt(stats['redCards']), Icons.style_rounded),
          ]),
        ],
      ),
    );
  }
}
