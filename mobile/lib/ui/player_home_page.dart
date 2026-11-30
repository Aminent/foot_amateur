import 'package:flutter/material.dart';

import '../state/auth_controller.dart';
import '../services/player_service.dart';
import '../services/notification_prefs_service.dart';
import '../services/api_client.dart';
import '../widgets/custom_widgets.dart';
import '../widgets/home_design.dart';
import 'player_settings_page.dart';
import 'main_navigation_wrapper.dart';
import 'player_goals_page.dart';
import '../widgets/animated_line_chart.dart';

class PlayerHomePage extends StatefulWidget {
  final AuthController auth;
  const PlayerHomePage({super.key, required this.auth});

  @override
  State<PlayerHomePage> createState() => _PlayerHomePageState();
}

class _PlayerHomePageState extends State<PlayerHomePage> {
  late PlayerService _playerService;
  late Future<_PlayerDashData> _dashFuture;
  int _notifCount = 0;

  @override
  void initState() {
    super.initState();
    _playerService = PlayerService(ApiClient(token: widget.auth.token));
    _dashFuture = _loadDashboard();
    _loadNotifCount();
  }

  Future<_PlayerDashData> _loadDashboard() async {
    final results = await Future.wait([
      _playerService.getMyPlayerProfile(),
      _playerService.getMyStats(),
      _playerService.getMyTrainingSessions(),
    ]);
    return _PlayerDashData(
      profile:   results[0] as Map<String, dynamic>,
      stats:     results[1] as Map<String, dynamic>,
      trainings: results[2] as List<Map<String, dynamic>>,
    );
  }

  Future<void> _loadNotifCount() async {
    final count = await NotificationPrefsService.instance.getTotal();
    if (mounted) setState(() => _notifCount = count);
  }

  Future<void> _refreshData() async {
    setState(() => _dashFuture = _loadDashboard());
    _loadNotifCount();
  }

  void _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlayerSettingsPage(auth: widget.auth)),
    );
    _loadNotifCount();
  }

  void _goToTab(int index) {
    MainNavigationWrapper.of(context)?.navigateToTab(index);
  }

  int _tab = 0; // 0 = Ma saison, 1 = Mon profil

  static const _navy = Color(0xFF0F1B3D);
  static const _navy2 = Color(0xFF1B2B5C);
  static const _accent = Color(0xFF1A73E8);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        color: _accent,
        child: FutureBuilder<_PlayerDashData>(
          future: _dashFuture,
          builder: (context, snap) {
            final data = snap.data;
            final profile = data?.profile ?? {};
            final playerMap = profile['player'] as Map<String, dynamic>? ?? {};
            final teamMap = profile['team'] as Map<String, dynamic>? ?? {};
            final statsMap = data?.stats ?? {};
            final recentMatches = List<Map<String, dynamic>>.from(profile['recentMatches'] ?? []);
            final upcomingMatches = List<Map<String, dynamic>>.from(profile['upcomingMatches'] ?? []);
            final upcomingTrainings = (data?.trainings ?? []).where((t) => t['statusRaw'] == 'scheduled').toList();
            final name = playerMap['name'] as String? ?? widget.auth.user?.name ?? 'Joueur';
            final position = playerMap['position'] as String? ?? '';
            final jerseyNum = playerMap['jerseyNumber'];
            final teamName = teamMap['name'] as String? ?? '';
            final avatar = playerMap['avatar'] as String?;
            final loading = snap.connectionState == ConnectionState.waiting;
            final perMatch = List<Map<String, dynamic>>.from(statsMap['perMatchStats'] ?? []);

            final subtitle = [
              if (position.isNotEmpty) position,
              if (jerseyNum != null) '#$jerseyNum',
            ].join(' • ');

            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _header(name, subtitle, teamName, avatar, playerMap['isCaptain'] == true),
                ),
                SliverToBoxAdapter(
                  child: Transform.translate(
                    offset: const Offset(0, -18),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF4F6FA),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                      child: loading
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 80),
                              child: Center(child: CircularProgressIndicator(color: _accent)),
                            )
                          : snap.hasError
                              ? AppErrorWidget(message: snap.error.toString(), onRetry: _refreshData)
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _segmented(),
                                    const SizedBox(height: 16),
                                    Row(children: [
                                      _statTile(Icons.sports_soccer, const Color(0xFF202124), '${statsMap['matchesPlayed'] ?? 0}', 'Matchs', () => _goToTab(2)),
                                      const SizedBox(width: 10),
                                      _statTile(Icons.sports_score, _accent, '${statsMap['goals'] ?? 0}', 'Buts', () => _goToTab(5)),
                                      const SizedBox(width: 10),
                                      _statTile(Icons.star_rounded, const Color(0xFFFBBC04), '${statsMap['assists'] ?? 0}', 'Passes D.', () => _goToTab(5)),
                                    ]),
                                    const SizedBox(height: 22),
                                    if (_tab == 0) ..._seasonTab(position, perMatch, upcomingMatches, recentMatches, upcomingTrainings, teamMap['id'])
                                    else ..._profileTab(),
                                  ],
                                ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── En-tête bleu nuit ──────────────────────────────────────────────────────

  Widget _header(String name, String subtitle, String club, String? avatar, bool captain) {
    final hasPhoto = avatar != null && avatar.startsWith('http');
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [_navy, _navy2], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 8, 30),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFFE8EEF9),
            backgroundImage: hasPhoto ? NetworkImage(avatar) : null,
            child: hasPhoto
                ? null
                : Text(initialsOf(name),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _navy)),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
              ),
              if (captain) ...[const SizedBox(width: 6), const Icon(Icons.star_rounded, color: Color(0xFFFBBC04), size: 18)],
            ]),
            const SizedBox(height: 3),
            Text(
              [if (subtitle.isNotEmpty) subtitle, if (club.isNotEmpty) club].join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 13),
            ),
          ]),
        ),
        Stack(clipBehavior: Clip.none, children: [
          IconButton(
            onPressed: _openSettings,
            icon: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 26),
          ),
          if (_notifCount > 0)
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(color: Color(0xFFEA4335), shape: BoxShape.circle),
              ),
            ),
        ]),
      ]),
    );
  }

  // ── Onglets « Ma saison / Mon profil » ─────────────────────────────────────

  Widget _segmented() {
    Widget seg(String label, int i) {
      final sel = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(
              color: sel ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border(bottom: BorderSide(color: sel ? _accent : Colors.transparent, width: 2.5)),
              boxShadow: sel ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))] : null,
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: sel ? _accent : const Color(0xFF3C4043),
                )),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE9EDF4), borderRadius: BorderRadius.circular(18)),
      child: Row(children: [seg('Ma saison', 0), seg('Mon profil', 1)]),
    );
  }

  Widget _statTile(IconData icon, Color color, String value, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: _whiteCard,
          child: Column(children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF202124))),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF5F6368))),
          ]),
        ),
      ),
    );
  }

  // ── Onglet « Ma saison » ───────────────────────────────────────────────────

  List<Widget> _seasonTab(String position, List<Map<String, dynamic>> perMatch, List<Map<String, dynamic>> upcoming,
      List<Map<String, dynamic>> recent, List<Map<String, dynamic>> trainings, dynamic teamId) {
    return [
      _performanceChart(perMatch, _roleMetric(position)),
      const SizedBox(height: 26),
      HomeSectionHeader('Prochains matchs', Icons.sports_soccer, onSeeAll: () => _goToTab(2)),
      const SizedBox(height: 12),
      if (upcoming.isEmpty)
        _emptyCard(icon: Icons.sports_soccer, message: 'Aucun match à venir')
      else
        ...upcoming.take(3).map((m) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _matchRow(m, teamId))),
      const SizedBox(height: 26),
      HomeSectionHeader('Derniers résultats', Icons.history, onSeeAll: () => _goToTab(2)),
      const SizedBox(height: 12),
      if (recent.isEmpty)
        _emptyCard(icon: Icons.history, message: 'Aucun résultat récent')
      else
        ...recent.take(3).map((m) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _resultRow(m, teamId))),
      const SizedBox(height: 26),
      HomeSectionHeader('Prochaines séances', Icons.fitness_center, onSeeAll: () => _goToTab(3)),
      const SizedBox(height: 12),
      if (trainings.isEmpty)
        _emptyCard(icon: Icons.fitness_center, message: 'Aucune séance planifiée')
      else
        ...trainings.take(3).map((t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _trainingRow(t))),
    ];
  }

  Widget _performanceChart(List<Map<String, dynamic>> perMatch, _RoleMetric metric) {
    final last = perMatch.length > 8 ? perMatch.sublist(perMatch.length - 8) : perMatch;
    if (last.isEmpty) return _emptyCard(icon: Icons.show_chart, message: 'Aucun match joué pour le moment');
    Color resultColor(Map<String, dynamic> m) => m['result'] == 'V'
        ? const Color(0xFF4ADE80)
        : m['result'] == 'D'
            ? const Color(0xFFF87171)
            : const Color(0xFF94A3B8);
    return AnimatedLineChart(
      title: 'Mes dernières performances',
      description: metric.label,
      labels: [for (final m in last) (m['result'] ?? '').toString()],
      values: [for (final m in last) metric.value(m).toDouble()],
      color: metric.lineColor,
      lowerIsBetter: metric.lowerIsBetter,
      labelColor: (i) => resultColor(last[i]),
      tooltipTitle: (i) => 'vs ${last[i]['opponent']} (${last[i]['goalsFor'] ?? 0}-${last[i]['goalsAgainst'] ?? 0})',
      tooltipBody: (i) => metric.tooltip(last[i]),
    );
  }

  // ── Onglet « Mon profil » ──────────────────────────────────────────────────

  List<Widget> _profileTab() {
    Widget item(IconData icon, String label, VoidCallback onTap, {bool last = false}) => Column(children: [
          ListTile(
            onTap: onTap,
            leading: Icon(icon, color: _navy2, size: 24),
            title: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Color(0xFF202124))),
            trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF9AA0A6)),
          ),
          if (!last) const Divider(indent: 56, endIndent: 16),
        ]);

    return [
      Container(
        decoration: _whiteCard,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          item(Icons.insights_rounded, 'Mes performances', () => _goToTab(5)),
          item(Icons.flag_rounded, 'Mes objectifs', () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => PlayerGoalsPage(auth: widget.auth)))),
          item(Icons.emoji_events_rounded, 'Mes récompenses', () => _goToTab(1)),
          item(Icons.settings_rounded, 'Paramètres', _openSettings),
          item(Icons.help_rounded, 'Aide', _showHelp, last: true),
        ]),
      ),
    ];
  }

  void _showHelp() {
    showModalBottomSheet(
      context: context,
      builder: (_) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Aide', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          SizedBox(height: 12),
          Text('• Tes statistiques sont mises à jour après chaque match saisi par le délégué.'),
          SizedBox(height: 6),
          Text('• Les séances et convocations sont envoyées par ton coach.'),
          SizedBox(height: 6),
          Text('• Pour toute question, écris à ton coach depuis l\'onglet Chat.'),
        ]),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  BoxDecoration get _whiteCard => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 10, offset: const Offset(0, 3))],
      );

  Widget _meta(IconData icon, String text, {bool flexible = false}) {
    final grey = Colors.grey[500];
    final label = Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: grey));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: grey),
      const SizedBox(width: 4),
      flexible ? Flexible(child: label) : label,
    ]);
  }

  Widget _matchRow(Map<String, dynamic> match, dynamic teamId) {
    final homeTeam = match['homeTeam'] as Map<String, dynamic>? ?? {};
    final awayTeam = match['awayTeam'] as Map<String, dynamic>? ?? {};
    final isHome = match['homeTeamId'] == teamId;
    final opponent = isHome ? awayTeam : homeTeam;
    final time = match['time'] as String? ?? '';
    final location = match['location'] as String? ?? '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _whiteCard,
      child: Row(children: [
        const GradientSquare(colors: HomePalette.orange, size: 44, child: Icon(Icons.sports_soccer, color: Colors.white, size: 22)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('vs ${opponent['name'] ?? 'Inconnu'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: HomePalette.title)),
            const SizedBox(height: 5),
            Row(children: [
              _meta(Icons.calendar_today_outlined, _formatDate(match['date'] as String?)),
              if (time.isNotEmpty) ...[const SizedBox(width: 10), _meta(Icons.access_time, time)],
              if (location.isNotEmpty) ...[const SizedBox(width: 10), Flexible(child: _meta(Icons.location_on_outlined, location, flexible: true))],
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: const Color(0xFFFDF0C4), borderRadius: BorderRadius.circular(20)),
          child: Text(isHome ? 'Domicile' : 'Extérieur',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
        ),
      ]),
    );
  }

  Widget _resultRow(Map<String, dynamic> match, dynamic teamId) {
    final homeTeam = match['homeTeam'] as Map<String, dynamic>? ?? {};
    final awayTeam = match['awayTeam'] as Map<String, dynamic>? ?? {};
    final isHome = match['homeTeamId'] == teamId;
    final opponent = isHome ? awayTeam : homeTeam;
    final homeScore = match['homeTeamScore'] as int? ?? 0;
    final awayScore = match['awayTeamScore'] as int? ?? 0;
    final myScore = isHome ? homeScore : awayScore;
    final oppScore = isHome ? awayScore : homeScore;
    final won = myScore > oppScore, draw = myScore == oppScore;
    final colors = won ? HomePalette.green : draw ? HomePalette.orange : HomePalette.red;
    final dt = DateTime.tryParse(match['date'] as String? ?? '')?.toLocal();
    final date = dt == null ? '—' : '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _whiteCard,
      child: Row(children: [
        GradientSquare(
          colors: colors,
          size: 44,
          child: Text(won ? 'V' : draw ? 'N' : 'D', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('vs ${opponent['name'] ?? 'Inconnu'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: HomePalette.title)),
            const SizedBox(height: 4),
            Text(date, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
          ]),
        ),
        Text('$myScore — $oppScore', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: colors.first)),
      ]),
    );
  }

  Widget _trainingRow(Map<String, dynamic> t) {
    final colors = trainingColors(t['typeRaw']);
    final time = t['time'] as String? ?? '';
    final location = t['location'] as String? ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: _whiteCard,
      child: Row(children: [
        Container(
          width: 4,
          height: 46,
          decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topCenter, end: Alignment.bottomCenter), borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t['title'] ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: HomePalette.title)),
            const SizedBox(height: 5),
            Row(children: [
              _meta(Icons.calendar_today_outlined, t['date'] ?? ''),
              if (time.isNotEmpty) ...[const SizedBox(width: 10), _meta(Icons.access_time, time)],
              if (location.isNotEmpty) ...[const SizedBox(width: 10), Flexible(child: _meta(Icons.location_on_outlined, location, flexible: true))],
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(gradient: diagonal(colors), borderRadius: BorderRadius.circular(20)),
          child: Text(t['type'] ?? '', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
      ]),
    );
  }

  Widget _emptyCard({required IconData icon, required String message}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: _whiteCard,
      child: Column(children: [
        Icon(icon, size: 36, color: const Color(0xFFB8C4D2)),
        const SizedBox(height: 10),
        Text(message, style: const TextStyle(color: Color(0xFF9AA8B8), fontSize: 15)),
      ]),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return '—';
    try {
      final date = DateTime.parse(dateString);
      final diff = DateTime.now().difference(date);
      if (diff.isNegative) {
        final left = -diff.inDays;
        if (left == 0) return 'Aujourd\'hui';
        if (left == 1) return 'Demain';
        if (left < 7) return 'Dans ${left}j';
        return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
      }
      if (diff.inDays == 0) return 'Aujourd\'hui';
      if (diff.inDays == 1) return 'Hier';
      if (diff.inDays < 7) return 'Il y a ${diff.inDays}j';
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (_) {
      return dateString;
    }
  }
}

// ── Data container ────────────────────────────────────────────────────────────

class _PlayerDashData {
  final Map<String, dynamic> profile;
  final Map<String, dynamic> stats;
  final List<Map<String, dynamic>> trainings;
  _PlayerDashData(
      {required this.profile, required this.stats, required this.trainings});
}
// ── Statistique du graphique selon le poste ───────────────────────────────────

class _RoleMetric {
  final String label;
  final num Function(Map<String, dynamic>) value;
  final Color Function(Map<String, dynamic>) color;
  final String Function(Map<String, dynamic>) tooltip;
  final Color lineColor;
  final bool lowerIsBetter;
  const _RoleMetric(this.label, this.value, this.color, this.tooltip, {this.lineColor = const Color(0xFF60A5FA), this.lowerIsBetter = false});
}

num _n(dynamic v) => v is num ? v : num.tryParse('${v ?? 0}') ?? 0;

Color _concededColor(Map<String, dynamic> m) {
  final ga = _n(m['goalsAgainst']);
  if (ga == 0) return const Color(0xFF34A853);
  if (ga == 1) return const Color(0xFFF9AB00);
  return const Color(0xFFEA4335);
}

_RoleMetric _roleMetric(String position) {
  final p = position.toLowerCase();
  String plural(num n, String s) => '$n $s${n > 1 ? 's' : ''}';

  if (p.contains('gardien') || p == 'gk' || p.contains('goal')) {
    return _RoleMetric(
      'Buts encaissés',
      (m) => _n(m['goalsAgainst']),
      _concededColor,
      (m) => _n(m['goalsAgainst']) == 0 ? 'Clean sheet !' : plural(_n(m['goalsAgainst']), 'but encaissé').replaceAll('buts encaissé', 'buts encaissés'),
      lineColor: const Color(0xFFFBBF24), lowerIsBetter: true
    );
  }
  if (p.contains('défen') || p.contains('defen') || p.contains('latéral') || p.contains('lateral') || ['cb', 'lb', 'rb', 'def'].contains(p)) {
    return _RoleMetric(
      'Buts encaissés (équipe)',
      (m) => _n(m['goalsAgainst']),
      _concededColor,
      (m) => _n(m['goalsAgainst']) == 0
          ? 'Clean sheet de la défense'
          : '${_n(m['goalsAgainst'])} encaissé(s) · ${plural(_n(m['goals']), 'but')}',
      lineColor: const Color(0xFF2DD4BF), lowerIsBetter: true
    );
  }
  if (p.contains('milieu') || ['cm', 'cdm', 'cam', 'mid'].contains(p)) {
    return _RoleMetric(
      'Passes décisives',
      (m) => _n(m['assists']),
      (m) => const Color(0xFF7C4DFF),
      (m) => '${plural(_n(m['assists']), 'passe')} déc. · ${plural(_n(m['goals']), 'but')}',
      lineColor: const Color(0xFFA78BFA)
    );
  }
  if (p.contains('attaq') || p.contains('avant') || p.contains('ailier') || ['st', 'fw', 'lw', 'rw', 'att'].contains(p)) {
    return _RoleMetric(
      'Buts marqués',
      (m) => _n(m['goals']),
      (m) => const Color(0xFF1A73E8),
      (m) => '${plural(_n(m['goals']), 'but')} · ${plural(_n(m['assists']), 'passe')} déc.',
      lineColor: const Color(0xFF60A5FA)
    );
  }
  return _RoleMetric(
    'Buts + passes',
    (m) => _n(m['goals']) + _n(m['assists']),
    (m) => const Color(0xFF2BA4B8),
    (m) => '${plural(_n(m['goals']), 'but')} · ${plural(_n(m['assists']), 'passe')} déc.',
    lineColor: const Color(0xFF38BDF8),
  );
}
