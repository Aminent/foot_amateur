import 'package:flutter/material.dart';

import '../state/auth_controller.dart';
import '../services/player_service.dart';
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
enum PlayerPosition { gardien, defenseur, milieu, attaquant, autre }

PlayerPosition _detectPosition(String? pos) {
  if (pos == null) return PlayerPosition.autre;
  final p = pos.toLowerCase();
  if (p.contains('gard') || p == 'gk' || p == 'goalkeeper') return PlayerPosition.gardien;
  if (p.contains('def') || p == 'cb' || p == 'lb' || p == 'rb' || p == 'rwb' || p == 'lwb') return PlayerPosition.defenseur;
  if (p.contains('mil') || p == 'cm' || p == 'cdm' || p == 'cam' || p == 'lm' || p == 'rm' || p == 'dm') return PlayerPosition.milieu;
  if (p.contains('att') || p.contains('avant') || p == 'st' || p == 'cf' || p == 'lw' || p == 'rw' || p == 'ss') return PlayerPosition.attaquant;
  return PlayerPosition.autre;
}

// ─── Position-specific stat chips for line chart ──────────────────────────────
List<Map<String, dynamic>> _chartStatsForPosition(PlayerPosition pos) {
  switch (pos) {
    case PlayerPosition.gardien:
      return [
        {'key': 'saves',        'name': 'Arrêts',      'color': const Color(0xFF3B82F6)},
        {'key': 'cleanSheets',  'name': 'Clean sheets','color': const Color(0xFF10B981)},
        {'key': 'goalsConceded','name': 'Buts encaissés','color': const Color(0xFFEF4444)},
        {'key': 'yellowCards',  'name': 'Cartons j.',  'color': const Color(0xFFF59E0B)},
      ];
    case PlayerPosition.defenseur:
      return [
        {'key': 'tackles',      'name': 'Tacles',      'color': const Color(0xFF3B82F6)},
        {'key': 'interceptions','name': 'Interceptions','color': const Color(0xFF10B981)},
        {'key': 'goals',        'name': 'Buts',        'color': const Color(0xFF8B5CF6)},
        {'key': 'yellowCards',  'name': 'Cartons j.',  'color': const Color(0xFFF59E0B)},
      ];
    case PlayerPosition.milieu:
      return [
        {'key': 'passes',       'name': 'Passes',      'color': const Color(0xFF3B82F6)},
        {'key': 'assists',      'name': 'Passes déc.', 'color': const Color(0xFF10B981)},
        {'key': 'goals',        'name': 'Buts',        'color': const Color(0xFF8B5CF6)},
        {'key': 'yellowCards',  'name': 'Cartons j.',  'color': const Color(0xFFF59E0B)},
      ];
    case PlayerPosition.attaquant:
    case PlayerPosition.autre:
      return [
        {'key': 'goals',        'name': 'Buts',        'color': const Color(0xFF10B981)},
        {'key': 'assists',      'name': 'Passes déc.', 'color': const Color(0xFF3B82F6)},
        {'key': 'shots',        'name': 'Tirs',        'color': const Color(0xFF8B5CF6)},
        {'key': 'yellowCards',  'name': 'Cartons j.',  'color': const Color(0xFFF59E0B)},
      ];
  }
}

// ─── Radar axes per position ──────────────────────────────────────────────────

Map<String, double> _radarValuesForPosition(PlayerPosition pos, Map<String, dynamic> stats) {
  switch (pos) {
    case PlayerPosition.gardien:
      return {
        'ARRÊTS':       (_toInt(stats['saves']) * 8.0).clamp(0, 99),
        'CLEAN\nSHEETS':(_toInt(stats['cleanSheets']) * 20.0).clamp(0, 99),
        'PASSES':       (_toInt(stats['passes']) * 0.8).clamp(0, 99),
        'RÉFLEXES':     (_toInt(stats['saves']) * 6.0 + _toInt(stats['penaltiesSaved']) * 15.0).clamp(0, 99),
        'POSITION':     (_toInt(stats['saves']) * 4.0 + _toInt(stats['cleanSheets']) * 10.0).clamp(0, 99),
        'AÉRIEN':       (_toInt(stats['aerialDuelsWon']) * 8.0 + _toInt(stats['clearances']) * 5.0).clamp(0, 99),
      };
    case PlayerPosition.defenseur:
      return {
        'TACLES':   (_toInt(stats['tackles']) * 8.0).clamp(0, 99),
        'INTERC.':  (_toInt(stats['interceptions']) * 8.0).clamp(0, 99),
        'DÉGAG.':   (_toInt(stats['clearances']) * 6.0).clamp(0, 99),
        'PASSES':   (_toInt(stats['passes']) * 0.5).clamp(0, 99),
        'DUELS':    (_toInt(stats['duelsWon']) * 5.0).clamp(0, 99),
        'AÉRIEN':   (_toInt(stats['aerialDuelsWon']) * 8.0).clamp(0, 99),
      };
    case PlayerPosition.milieu:
      return {
        'PASSES':    (_toInt(stats['passes']) * 0.5).clamp(0, 99),
        'PASSES D.': (_toInt(stats['assists']) * 15.0 + _toInt(stats['keyPasses']) * 8.0).clamp(0, 99),
        'BUTS':      (_toInt(stats['goals']) * 20.0).clamp(0, 99),
        'TACLES':    (_toInt(stats['tackles']) * 8.0).clamp(0, 99),
        'DRIBBLES':  (_toInt(stats['dribbles']) * 10.0).clamp(0, 99),
        'PHYSIQUE':  (_toInt(stats['minutesPlayed']) / 10.0).clamp(0, 99),
      };
    case PlayerPosition.attaquant:
    case PlayerPosition.autre:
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

// ─── Header key stats per position ───────────────────────────────────────────
List<Map<String, dynamic>> _headerStatsForPosition(PlayerPosition pos, Map<String, dynamic> stats) {
  switch (pos) {
    case PlayerPosition.gardien:
      return [
        {'label': 'Arrêts',        'value': _toInt(stats['saves']).toString(),       'icon': Icons.pan_tool, 'color': const Color(0xFF3B82F6)},
        {'label': 'Clean sheets',  'value': _toInt(stats['cleanSheets']).toString(),  'icon': Icons.shield, 'color': const Color(0xFF10B981)},
        {'label': 'Matchs',        'value': _toInt(stats['matchesPlayed']).toString(),'icon': Icons.sports, 'color': const Color(0xFFF59E0B)},
        {'label': 'Pénaltys arr.', 'value': _toInt(stats['penaltiesSaved']).toString(),'icon': Icons.security,'color': const Color(0xFF8B5CF6)},
      ];
    case PlayerPosition.defenseur:
      return [
        {'label': 'Tacles',      'value': _toInt(stats['tackles']).toString(),      'icon': Icons.sports_soccer, 'color': const Color(0xFF3B82F6)},
        {'label': 'Interceptions','value': _toInt(stats['interceptions']).toString(),'icon': Icons.pan_tool,      'color': const Color(0xFF10B981)},
        {'label': 'Matchs',      'value': _toInt(stats['matchesPlayed']).toString(),'icon': Icons.sports,        'color': const Color(0xFFF59E0B)},
        {'label': 'Duels gagnés','value': _toInt(stats['duelsWon']).toString(),     'icon': Icons.emoji_events,  'color': const Color(0xFF8B5CF6)},
      ];
    case PlayerPosition.milieu:
      return [
        {'label': 'Passes',      'value': _toInt(stats['passes']).toString(),   'icon': Icons.swap_horiz,   'color': const Color(0xFF3B82F6)},
        {'label': 'Passes déc.', 'value': _toInt(stats['assists']).toString(),  'icon': Icons.share,        'color': const Color(0xFF10B981)},
        {'label': 'Buts',        'value': _toInt(stats['goals']).toString(),    'icon': Icons.sports_soccer,'color': const Color(0xFF8B5CF6)},
        {'label': 'Matchs',      'value': _toInt(stats['matchesPlayed']).toString(),'icon': Icons.sports,  'color': const Color(0xFFF59E0B)},
      ];
    case PlayerPosition.attaquant:
    case PlayerPosition.autre:
      return [
        {'label': 'Buts',        'value': _toInt(stats['goals']).toString(),    'icon': Icons.sports_soccer,'color': const Color(0xFF10B981)},
        {'label': 'Passes déc.', 'value': _toInt(stats['assists']).toString(),  'icon': Icons.share,        'color': const Color(0xFF3B82F6)},
        {'label': 'Matchs',      'value': _toInt(stats['matchesPlayed']).toString(),'icon': Icons.sports,  'color': const Color(0xFFF59E0B)},
        {'label': 'Tirs cadrés', 'value': _toInt(stats['shotsOnTarget']).toString(),'icon': Icons.gps_fixed,'color': const Color(0xFFEF4444)},
      ];
  }
}

// ─── Stat sections per position ───────────────────────────────────────────────
class _StatDef {
  final String label;
  final String key;
  final IconData icon;
  const _StatDef(this.label, this.key, this.icon);
}

List<Map<String, dynamic>> _sectionsForPosition(PlayerPosition pos) {
  switch (pos) {
    case PlayerPosition.gardien:
      return [
        {
          'title': 'Gardiennage',
          'icon': Icons.shield,
          'color': const Color(0xFF3B82F6),
          'stats': [
            _StatDef('Arrêts', 'saves', Icons.pan_tool),
            _StatDef('Clean sheets', 'cleanSheets', Icons.verified),
            _StatDef('Buts encaissés', 'goalsConceded', Icons.sports_soccer),
            _StatDef('Pénaltys arrêtés', 'penaltiesSaved', Icons.security),
          ],
        },
        {
          'title': 'Jeu au pied',
          'icon': Icons.swap_horiz,
          'color': const Color(0xFF10B981),
          'stats': [
            _StatDef('Passes', 'passes', Icons.swap_horiz),
            _StatDef('Passes clés', 'keyPasses', Icons.star),
            _StatDef('Dégagements', 'clearances', Icons.clear),
          ],
        },
        {
          'title': 'Jeu aérien',
          'icon': Icons.flight,
          'color': const Color(0xFF8B5CF6),
          'stats': [
            _StatDef('Duels aériens gagnés', 'aerialDuelsWon', Icons.flight),
          ],
        },
        {
          'title': 'Discipline',
          'icon': Icons.gavel,
          'color': const Color(0xFFF59E0B),
          'stats': [
            _StatDef('Cartons jaunes', 'yellowCards', Icons.warning),
            _StatDef('Cartons rouges', 'redCards', Icons.dangerous),
          ],
        },
      ];
    case PlayerPosition.defenseur:
      return [
        {
          'title': 'Défense',
          'icon': Icons.shield,
          'color': const Color(0xFF3B82F6),
          'stats': [
            _StatDef('Tacles', 'tackles', Icons.sports_soccer),
            _StatDef('Interceptions', 'interceptions', Icons.pan_tool),
            _StatDef('Dégagements', 'clearances', Icons.clear),
            _StatDef('Duels gagnés', 'duelsWon', Icons.emoji_events),
          ],
        },
        {
          'title': 'Jeu aérien',
          'icon': Icons.flight,
          'color': const Color(0xFF8B5CF6),
          'stats': [
            _StatDef('Duels aériens gagnés', 'aerialDuelsWon', Icons.flight),
          ],
        },
        {
          'title': 'Passes',
          'icon': Icons.swap_horiz,
          'color': const Color(0xFF10B981),
          'stats': [
            _StatDef('Passes', 'passes', Icons.swap_horiz),
            _StatDef('Passes clés', 'keyPasses', Icons.star),
          ],
        },
        {
          'title': 'Attaque',
          'icon': Icons.trending_up,
          'color': const Color(0xFF10B981),
          'stats': [
            _StatDef('Buts', 'goals', Icons.sports_soccer),
            _StatDef('Passes déc.', 'assists', Icons.share),
          ],
        },
        {
          'title': 'Fautes',
          'icon': Icons.report_problem,
          'color': const Color(0xFFEF4444),
          'stats': [
            _StatDef('Fautes commises', 'foulsCommitted', Icons.report_problem),
            _StatDef('Fautes subies', 'foulsSuffered', Icons.person_off),
          ],
        },
        {
          'title': 'Discipline',
          'icon': Icons.gavel,
          'color': const Color(0xFFF59E0B),
          'stats': [
            _StatDef('Cartons jaunes', 'yellowCards', Icons.warning),
            _StatDef('Cartons rouges', 'redCards', Icons.dangerous),
          ],
        },
      ];
    case PlayerPosition.milieu:
      return [
        {
          'title': 'Passes',
          'icon': Icons.swap_horiz,
          'color': const Color(0xFF3B82F6),
          'stats': [
            _StatDef('Passes', 'passes', Icons.swap_horiz),
            _StatDef('Passes clés', 'keyPasses', Icons.star),
            _StatDef('Passes déc.', 'assists', Icons.share),
          ],
        },
        {
          'title': 'Attaque',
          'icon': Icons.trending_up,
          'color': const Color(0xFF10B981),
          'stats': [
            _StatDef('Buts', 'goals', Icons.sports_soccer),
            _StatDef('Tirs', 'shots', Icons.gps_fixed),
            _StatDef('Tirs cadrés', 'shotsOnTarget', Icons.my_location),
            _StatDef('Dribbles', 'dribbles', Icons.directions_run),
          ],
        },
        {
          'title': 'Défense',
          'icon': Icons.shield,
          'color': const Color(0xFF8B5CF6),
          'stats': [
            _StatDef('Tacles', 'tackles', Icons.sports_soccer),
            _StatDef('Interceptions', 'interceptions', Icons.pan_tool),
          ],
        },
        {
          'title': 'Fautes',
          'icon': Icons.report_problem,
          'color': const Color(0xFFEF4444),
          'stats': [
            _StatDef('Fautes commises', 'foulsCommitted', Icons.report_problem),
            _StatDef('Fautes subies', 'foulsSuffered', Icons.person_off),
          ],
        },
        {
          'title': 'Discipline',
          'icon': Icons.gavel,
          'color': const Color(0xFFF59E0B),
          'stats': [
            _StatDef('Cartons jaunes', 'yellowCards', Icons.warning),
            _StatDef('Cartons rouges', 'redCards', Icons.dangerous),
          ],
        },
      ];
    case PlayerPosition.attaquant:
    case PlayerPosition.autre:
      return [
        {
          'title': 'Attaque',
          'icon': Icons.trending_up,
          'color': const Color(0xFF10B981),
          'stats': [
            _StatDef('Buts', 'goals', Icons.sports_soccer),
            _StatDef('Passes déc.', 'assists', Icons.share),
            _StatDef('Tirs', 'shots', Icons.gps_fixed),
            _StatDef('Tirs cadrés', 'shotsOnTarget', Icons.my_location),
            _StatDef('Dribbles', 'dribbles', Icons.directions_run),
            _StatDef('Hors-jeu', 'offsides', Icons.flag),
          ],
        },
        {
          'title': 'Passes',
          'icon': Icons.swap_horiz,
          'color': const Color(0xFF3B82F6),
          'stats': [
            _StatDef('Passes', 'passes', Icons.swap_horiz),
            _StatDef('Passes clés', 'keyPasses', Icons.star),
          ],
        },
        {
          'title': 'Fautes',
          'icon': Icons.report_problem,
          'color': const Color(0xFFEF4444),
          'stats': [
            _StatDef('Fautes commises', 'foulsCommitted', Icons.report_problem),
            _StatDef('Fautes subies', 'foulsSuffered', Icons.person_off),
          ],
        },
        {
          'title': 'Discipline',
          'icon': Icons.gavel,
          'color': const Color(0xFFF59E0B),
          'stats': [
            _StatDef('Cartons jaunes', 'yellowCards', Icons.warning),
            _StatDef('Cartons rouges', 'redCards', Icons.dangerous),
          ],
        },
      ];
  }
}

String _positionLabel(PlayerPosition pos) {
  switch (pos) {
    case PlayerPosition.gardien: return 'Gardien de but';
    case PlayerPosition.defenseur: return 'Défenseur';
    case PlayerPosition.milieu: return 'Milieu de terrain';
    case PlayerPosition.attaquant: return 'Attaquant';
    case PlayerPosition.autre: return 'Joueur';
  }
}

Color _positionColor(PlayerPosition pos) {
  switch (pos) {
    case PlayerPosition.gardien: return const Color(0xFF3B82F6);
    case PlayerPosition.defenseur: return const Color(0xFF10B981);
    case PlayerPosition.milieu: return const Color(0xFF8B5CF6);
    case PlayerPosition.attaquant: return const Color(0xFFEF4444);
    case PlayerPosition.autre: return const Color(0xFF64748B);
  }
}

// ─── Widget ───────────────────────────────────────────────────────────────────
class PlayerStatsPage extends StatefulWidget {
  final AuthController auth;
  final VoidCallback? onBackToProfile;
  const PlayerStatsPage({super.key, required this.auth, this.onBackToProfile});

  @override
  State<PlayerStatsPage> createState() => _PlayerStatsPageState();
}

class _PlayerStatsPageState extends State<PlayerStatsPage> {
  late PlayerService _playerService;
  late Future<_StatsData> _future;
  String _selectedStat = 'goals';

  @override
  void initState() {
    super.initState();
    _playerService = PlayerService(ApiClient(token: widget.auth.token));
    _future = _load();
  }

  Future<_StatsData> _load() async {
    final results = await Future.wait([
      _playerService.getMyPlayerProfile(),
      _playerService.getMyStats(),
    ]);
    final profile = results[0] as Map<String, dynamic>;
    final stats   = results[1] as Map<String, dynamic>;
    final posRaw  = profile['player']?['position'] as String?;
    final pos     = _detectPosition(posRaw);
    // Set default selected stat for position
    final chartStats = _chartStatsForPosition(pos);
    return _StatsData(stats: stats, position: pos, positionRaw: posRaw ?? '', chartStats: chartStats);
  }

  // ── Évolution par match : seules les stats réellement suivies match par match ──
  List<({String key, String label, Color color})> _chartOptions(List<Map<String, dynamic>> chartStats, List perMatch) {
    final available = perMatch.isEmpty ? <String>{} : (perMatch.first as Map).keys.map((k) => '$k').toSet();
    final out = <({String key, String label, Color color})>[];
    for (final s in chartStats) {
      var key = s['key'] as String;
      if (key == 'goalsConceded') key = 'goalsAgainst';
      if (key == 'cleanSheets') key = '_cleanSheet';
      if (key != '_cleanSheet' && !available.contains(key)) continue;
      out.add((key: key, label: s['name'] as String, color: s['color'] as Color));
    }
    for (final extra in [
      (key: 'goals', label: 'Buts', color: const Color(0xFF10B981)),
      (key: 'assists', label: 'Passes déc.', color: const Color(0xFF3B82F6)),
    ]) {
      if (!out.any((o) => o.key == extra.key) && available.contains(extra.key)) out.add(extra);
    }
    return out;
  }

  num _perMatchValue(Map m, String key) {
    if (key == '_cleanSheet') return _toInt(m['goalsAgainst']) == 0 ? 1 : 0;
    return _toInt(m[key]);
  }

  Widget _buildEvolution(Map<String, dynamic> stats, List<Map<String, dynamic>> chartStats) {
    final perMatch = (stats['perMatchStats'] as List? ?? []);
    if (perMatch.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 30),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Center(child: Text('Aucun match joué pour le moment', style: TextStyle(color: statsMuted))),
      );
    }
    final opts = _chartOptions(chartStats, perMatch);
    if (!opts.any((o) => o.key == _selectedStat)) _selectedStat = opts.first.key;
    final opt = opts.firstWhere((o) => o.key == _selectedStat);
    final last = perMatch.length > 10 ? perMatch.sublist(perMatch.length - 10) : perMatch;
    Color resColor(Map m) => m['result'] == 'V'
        ? const Color(0xFF4ADE80)
        : m['result'] == 'D'
            ? const Color(0xFFF87171)
            : const Color(0xFF94A3B8);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      StatChips(options: opts, selected: _selectedStat, onSelect: (k) => setState(() => _selectedStat = k)),
      const SizedBox(height: 12),
      AnimatedLineChart(
        key: ValueKey(_selectedStat),
        title: opt.label,
        description: '${last.length} derniers matchs',
        labels: [for (final m in last) '${(m as Map)['result'] ?? ''}'],
        values: [for (final m in last) _perMatchValue(m as Map, _selectedStat).toDouble()],
        color: Color.lerp(opt.color, Colors.white, 0.25)!,
        lowerIsBetter: _selectedStat == 'goalsAgainst' || _selectedStat == 'yellowCards' || _selectedStat == 'redCards',
        labelColor: (i) => resColor(last[i] as Map),
        tooltipTitle: (i) {
          final m = last[i] as Map;
          return 'vs ${m['opponent'] ?? '?'} (${m['goalsFor'] ?? 0}-${m['goalsAgainst'] ?? 0})';
        },
        tooltipBody: (i) => '${_perMatchValue(last[i] as Map, _selectedStat)} · ${opt.label}',
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: statsBg,
      appBar: AppBar(
        backgroundColor: statsInk,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Mes statistiques', style: TextStyle(fontWeight: FontWeight.w700)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (widget.onBackToProfile != null) {
              widget.onBackToProfile!();
            } else if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: FutureBuilder<_StatsData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF1A73E8)));
          }
          if (snap.hasError) {
            return AppErrorWidget(message: snap.error.toString(), onRetry: () => setState(() { _future = _load(); }));
          }

          final data = snap.data!;
          final stats = data.stats;
          final pos = data.position;
          final posColor = _positionColor(pos);
          final kpis = _headerStatsForPosition(pos, stats);

          return RefreshIndicator(
            onRefresh: () async => setState(() { _future = _load(); }),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                StatsHero(
                  badgeIcon: _positionIcon(pos),
                  badge: _positionLabel(pos),
                  trailing: '${_toInt(stats['matchesPlayed'])} matchs · ${_toInt(stats['minutesPlayed'])} min',
                  kpis: [
                    for (final k in kpis)
                      StatKpi(k['label'] as String, int.tryParse(k['value'] as String) ?? 0, k['icon'] as IconData,
                          Color.lerp(k['color'] as Color, Colors.white, 0.3)!),
                  ],
                ),
                const SizedBox(height: 16),
                AnimatedRadar(
                  skills: _radarValuesForPosition(pos, stats),
                  color: Color.lerp(posColor, Colors.white, 0.3)!,
                ),
                StatsSectionTitle('Évolution par match', icon: Icons.show_chart_rounded, color: posColor),
                _buildEvolution(stats, data.chartStats),
                for (final section in _sectionsForPosition(pos)) ...[
                  StatsSectionTitle(section['title'] as String,
                      icon: section['icon'] as IconData, color: section['color'] as Color),
                  StatBarsCard(
                    color: section['color'] as Color,
                    items: [
                      for (final d in section['stats'] as List<_StatDef>) StatBarItem(d.label, _toInt(stats[d.key]), d.icon),
                    ],
                  ),
                ],
                const StatsSectionTitle('Temps de jeu', icon: Icons.timer_outlined, color: Color(0xFF0EA5B7)),
                StatBarsCard(color: const Color(0xFF0EA5B7), items: [
                  StatBarItem('Minutes jouées', _toInt(stats['minutesPlayed']), Icons.timer_outlined),
                  StatBarItem('Matchs joués', _toInt(stats['matchesPlayed']), Icons.sports),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }

  IconData _positionIcon(PlayerPosition pos) {
    switch (pos) {
      case PlayerPosition.gardien:   return Icons.shield;
      case PlayerPosition.defenseur: return Icons.security;
      case PlayerPosition.milieu:    return Icons.swap_horiz;
      case PlayerPosition.attaquant: return Icons.sports_soccer;
      case PlayerPosition.autre:     return Icons.person;
    }
  }
}

// ─── Data container ───────────────────────────────────────────────────────────
class _StatsData {
  final Map<String, dynamic> stats;
  final PlayerPosition position;
  final String positionRaw;
  final List<Map<String, dynamic>> chartStats;
  const _StatsData({required this.stats, required this.position, required this.positionRaw, required this.chartStats});
}

