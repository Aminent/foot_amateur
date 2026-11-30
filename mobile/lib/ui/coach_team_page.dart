import '../widgets/badge_medal.dart';
import 'package:flutter/material.dart';
import '../services/coach_service.dart';
import '../services/api_client.dart';
import '../state/auth_controller.dart';
import '../widgets/custom_widgets.dart';
import '../widgets/stats_design.dart';
import '../widgets/animated_line_chart.dart';

class CoachTeamPage extends StatefulWidget {
  final AuthController auth;
  const CoachTeamPage({super.key, required this.auth});

  @override
  State<CoachTeamPage> createState() => _CoachTeamPageState();
}

class _CoachTeamPageState extends State<CoachTeamPage> {
  late final CoachService _service;
  Map<String, dynamic>? _teamData;
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _recentRewards = [];
  bool _rewardsLoading = false;

  @override
  void initState() {
    super.initState();
    _service = CoachService(ApiClient(token: widget.auth.token));
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _service.getMyTeam();
      if (mounted) {
        setState(() { _teamData = data; _loading = false; });
        _loadRecentRewards();
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadRecentRewards() async {
    final players = List<Map<String, dynamic>>.from(_teamData?['players'] ?? []);
    if (players.isEmpty) return;
    if (mounted) setState(() => _rewardsLoading = true);
    final all = <Map<String, dynamic>>[];
    for (final p in players) {
      final id = p['id'];
      if (id == null) continue;
      final parsed = id is int ? id : int.tryParse(id.toString()) ?? 0;
      if (parsed == 0) continue;
      final badges = await _service.getPlayerBadges(parsed);
      for (final b in badges) {
        all.add({...b, '_playerName': p['name'] ?? '—'});
      }
    }
    all.sort((a, b) {
      final da = DateTime.tryParse(a['awardedAt'] ?? a['createdAt'] ?? '') ?? DateTime(2000);
      final db = DateTime.tryParse(b['awardedAt'] ?? b['createdAt'] ?? '') ?? DateTime(2000);
      return db.compareTo(da);
    });
    if (mounted) {
      setState(() {
        _recentRewards = all;
        _rewardsLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Mon Équipe'),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () { setState(() { _loading = true; _error = null; }); _load(); },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF55C1CF)))
          : _error != null
              ? _buildError()
              : _buildContent(),

    );
  }

  Widget _buildError() => AppErrorWidget(
        message: _error,
        onRetry: () { setState(() { _loading = true; _error = null; }); _load(); },
      );

  // ── Contenu : carte équipe, récompenses en bulles, effectif ───────────────

  int _rosterTab = 0; // 0 = Joueurs, 1 = Staff
  String _query = '';

  static const _ink = Color(0xFF0F172A);
  static const _accent = Color(0xFF1A73E8);

  Widget _buildContent() {
    final team = _teamData!['team'] as Map<String, dynamic>;
    final players = List<Map<String, dynamic>>.from(_teamData!['players'] ?? [])
      ..sort((a, b) => ((a['jerseyNumber'] ?? 999) as num).compareTo((b['jerseyNumber'] ?? 999) as num));
    final coach = _teamData!['coach'] as Map<String, dynamic>?;
    final staff = [if (coach != null) coach];

    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? players
        : players.where((p) {
            final s = '${p['name'] ?? ''} ${p['position'] ?? ''} ${p['jerseyNumber'] ?? ''}'.toLowerCase();
            return s.contains(q);
          }).toList();

    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _teamCard(team, players.length),
          const SizedBox(height: 20),
          _buildRecentRewardsSection(),
          const SizedBox(height: 22),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 12, offset: const Offset(0, 3))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _rosterTabs(players.length, staff.length),
                if (_rosterTab == 0) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Rechercher un joueur...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        fillColor: const Color(0xFFF1F4F9),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Column(children: [
                        Icon(Icons.group_off, size: 44, color: Colors.grey[300]),
                        const SizedBox(height: 10),
                        Text(players.isEmpty ? 'Aucun joueur dans l\'équipe' : 'Aucun joueur trouvé',
                            style: TextStyle(color: Colors.grey[500], fontSize: 14)),
                      ]),
                    )
                  else
                    ..._groupedRoster(filtered),
                ] else ...[
                  for (final s in staff) _staffRow(s),
                  if (staff.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Center(child: Text('Aucun membre du staff', style: TextStyle(color: Colors.grey[500]))),
                    ),
                ],
                const SizedBox(height: 6),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// Effectif classé par poste : bandeau de section (titre + nombre) puis lignes joueurs.
  List<Widget> _groupedRoster(List<Map<String, dynamic>> players) {
    const order = [
      (_PosType.gardien, 'Gardiens'),
      (_PosType.defenseur, 'Défenseurs'),
      (_PosType.milieu, 'Milieux'),
      (_PosType.attaquant, 'Attaquants'),
      (_PosType.autre, 'Autres'),
    ];
    final out = <Widget>[];
    for (final (pos, title) in order) {
      final group = players.where((p) => _detectPos(p['position'] as String?) == pos).toList();
      if (group.isEmpty) continue;
      out.add(Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        decoration: BoxDecoration(
          border: out.isEmpty ? null : const Border(top: BorderSide(color: Color(0xFFEDF0F4), width: 6)),
        ),
        child: Row(children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
          const Spacer(),
          Text('${group.length}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8))),
        ]),
      ));
      for (var i = 0; i < group.length; i++) {
        out.add(_playerRow(group[i]));
        if (i < group.length - 1) out.add(const Divider(height: 1, indent: 82, endIndent: 16));
      }
    }
    return out;
  }

  Widget _rosterTabs(int nPlayers, int nStaff) {
    Widget tab(String label, int i) {
      final sel = _rosterTab == i;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() => _rosterTab = i),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 15),
            decoration: BoxDecoration(
              color: sel ? Colors.white : const Color(0xFFF1F4F9),
              border: Border(bottom: BorderSide(color: sel ? _accent : Colors.transparent, width: 2.5)),
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  color: sel ? _accent : const Color(0xFF334155),
                )),
          ),
        ),
      );
    }

    return Row(children: [tab('Joueurs ($nPlayers)', 0), tab('Staff ($nStaff)', 1)]);
  }

  /// Photo du joueur (ou emplacement vide) avec le numéro de maillot toujours visible.
  Widget _playerAvatar(Map<String, dynamic> player) {
    final avatar = player['avatar'] as String?;
    final hasPhoto = avatar != null && avatar.startsWith('http');
    final jersey = player['jerseyNumber'];
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(clipBehavior: Clip.none, children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: const Color(0xFFE2E8F0),
          backgroundImage: hasPhoto ? NetworkImage(avatar) : null,
          child: hasPhoto ? null : const Icon(Icons.person_rounded, color: Color(0xFF94A3B8), size: 30),
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            constraints: const BoxConstraints(minWidth: 24),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(jersey != null ? '$jersey' : '–',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ),
      ]),
    );
  }

  Widget _playerRow(Map<String, dynamic> player) {
    final jerseyNum = player['jerseyNumber'];
    final isCaptain = player['isCaptain'] == true;
    final position = (player['position'] ?? '').toString();
    final sub = [
      jerseyNum != null ? '#$jerseyNum' : '#–',
      if (position.isNotEmpty) position,
    ].join(' • ');

    return InkWell(
      onTap: () => _openProfile(player),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(children: [
          _playerAvatar(player),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(player['name'] ?? '—',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                ),
                if (isCaptain) ...[const SizedBox(width: 6), const Icon(Icons.star_rounded, size: 16, color: Colors.amber)],
              ]),
              const SizedBox(height: 3),
              Text(sub, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
            ]),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF334155)),
            onSelected: (v) {
              if (v == 'profile') _openProfile(player);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'profile',
                child: Row(children: [Icon(Icons.person_outline, size: 20), SizedBox(width: 10), Text('Voir le profil')]),
              ),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _staffRow(Map<String, dynamic> s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(children: [
        const CircleAvatar(
          radius: 24,
          backgroundColor: Color(0xFFE2E8F0),
          child: Icon(Icons.sports, color: Color(0xFF64748B)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['name'] ?? 'Coach',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 3),
            Text(['Entraîneur', if ((s['email'] ?? '').toString().isNotEmpty) s['email']].join(' • '),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          ]),
        ),
      ]),
    );
  }

  // ── Récompenses récentes en bulles ─────────────────────────────────────────

  static const _rarityColors = <String, Color>{
    'common': Color(0xFF94A3B8),
    'uncommon': Color(0xFF22C55E),
    'rare': Color(0xFF3B82F6),
    'epic': Color(0xFF8B5CF6),
    'legendary': Color(0xFFF59E0B),
  };

  static const _typeLabels = <String, String>{
    'training': 'Entraînement',
    'match': 'Match',
    'achievement': 'Accomplissement',
    'participation': 'Participation',
    'excellence': 'Excellence',
    'tournament': 'Tournoi',
  };

  Color _rarityOf(Map<String, dynamic> r) => _rarityColors[r['rarity'] ?? 'common'] ?? _rarityColors['common']!;

  String _dateOf(Map<String, dynamic> r) {
    final dt = DateTime.tryParse((r['awardedAt'] ?? r['createdAt'] ?? '').toString());
    if (dt == null) return '';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  Widget _buildRecentRewardsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Icon(Icons.emoji_events_outlined, size: 16, color: Color(0xFF64748B)),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('RÉCOMPENSES RÉCENTES',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 1.2)),
          ),
          if (_recentRewards.isNotEmpty)
            TextButton(
              onPressed: _showAllRewards,
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 32)),
              child: const Text('Afficher tout', style: TextStyle(fontSize: 13)),
            ),
        ]),
        const SizedBox(height: 8),
        if (_rewardsLoading)
          const SizedBox(
            height: 96,
            child: Center(child: CircularProgressIndicator(color: _accent, strokeWidth: 2)),
          )
        else if (_recentRewards.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Icon(Icons.emoji_events_outlined, size: 34, color: Colors.grey[300]),
              const SizedBox(height: 8),
              Text('Aucune récompense attribuée', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
              const SizedBox(height: 4),
              Text('Ouvrez un joueur pour attribuer un badge', style: TextStyle(color: Colors.grey[400], fontSize: 11)),
            ]),
          )
        else
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _recentRewards.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (_, i) => _rewardBubble(_recentRewards[i]),
            ),
          ),
      ],
    );
  }

  Widget _rewardBubble(Map<String, dynamic> r) {
    final color = _rarityOf(r);
    final player = (r['_playerName'] as String? ?? '—').split(' ').first;
    return GestureDetector(
      onTap: () => _showRewardDetail(r),
      child: SizedBox(
        width: 70,
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withAlpha(30),
              border: Border.all(color: color, width: 2.5),
              boxShadow: [BoxShadow(color: color.withAlpha(50), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            alignment: Alignment.center,
            child: BadgeMedal(type: r['type'] as String?, rarity: r['rarity'] as String?, size: 40),
          ),
          const SizedBox(height: 6),
          Text(player,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _ink)),
          Text(r['name'] as String? ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: Colors.grey[500])),
        ]),
      ),
    );
  }

  Widget _rewardTile(Map<String, dynamic> r) {
    final color = _rarityOf(r);
    final type = _typeLabels[r['type']] ?? (r['type'] ?? '').toString();
    final date = _dateOf(r);
    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color.withAlpha(30), border: Border.all(color: color, width: 2)),
        alignment: Alignment.center,
        child: BadgeMedal(type: r['type'] as String?, rarity: r['rarity'] as String?, size: 28),
      ),
      title: Text(r['name'] as String? ?? '—', style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text([r['_playerName'] ?? '—', if (date.isNotEmpty) date].join(' • ')),
      trailing: type.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(10)),
              child: Text(type, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color)),
            ),
    );
  }

  void _showRewardDetail(Map<String, dynamic> r) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(padding: const EdgeInsets.only(bottom: 24), child: _rewardTile(r)),
    );
  }

  void _showAllRewards() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (_, sc) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(children: [
              const Expanded(child: Text('Toutes les récompenses', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              Text('${_recentRewards.length}', style: TextStyle(color: Colors.grey[500], fontWeight: FontWeight.w600)),
            ]),
          ),
          Expanded(
            child: ListView.separated(
              controller: sc,
              itemCount: _recentRewards.length,
              separatorBuilder: (_, __) => const Divider(indent: 72, endIndent: 16),
              itemBuilder: (_, i) => _rewardTile(_recentRewards[i]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _teamCard(Map<String, dynamic> team, int playerCount) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E3A5F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(50), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFF55C1CF).withAlpha(40),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.shield, color: Color(0xFF55C1CF), size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  team['name'] ?? 'Mon Équipe',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if ((team['description'] ?? '').toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      team['description'].toString(),
                      style: TextStyle(color: Colors.white.withAlpha(160), fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.people, color: Color(0xFF55C1CF), size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '$playerCount joueur${playerCount != 1 ? 's' : ''}',
                      style: const TextStyle(
                          color: Color(0xFF55C1CF), fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openProfile(Map<String, dynamic> player) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _PlayerProfilePage(player: player, service: _service),
      ),
    );
  }

}

// ── Player Profile Page ───────────────────────────────────────────────────────

class _PlayerProfilePage extends StatefulWidget {
  final Map<String, dynamic> player;
  final CoachService service;

  const _PlayerProfilePage({required this.player, required this.service});

  @override
  State<_PlayerProfilePage> createState() => _PlayerProfilePageState();
}

class _PlayerProfilePageState extends State<_PlayerProfilePage> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _selectedChartStat;

  List<Map<String, dynamic>> _badges = [];
  bool _badgesLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchStats();
    _fetchBadges();
  }

  Future<void> _fetchBadges() async {
    final id = widget.player['id'];
    if (id == null) { setState(() => _badgesLoading = false); return; }
    final parsed = id is int ? id : int.tryParse(id.toString()) ?? 0;
    final badges = await widget.service.getPlayerBadges(parsed);
    if (mounted) setState(() { _badges = badges; _badgesLoading = false; });
  }

  Future<void> _fetchStats() async {
    try {
      final id = widget.player['id'];
      if (id != null) {
        final parsed = id is int ? id : int.tryParse(id.toString()) ?? 0;
        final stats = await widget.service.getPlayerStats(parsed);
        if (mounted) {
          final pos = _detectPos(widget.player['position'] as String?);
          final chartStats = _chartStatsForPos(pos);
          setState(() {
            _stats = stats;
            _loading = false;
            _selectedChartStat ??= chartStats[0]['key'] as String;
          });
        }
      } else {
        if (mounted) setState(() { _loading = false; });
      }
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    final isCaptain = p['isCaptain'] == true;
    final isActive = p['status'] == 'Actif';
    final jerseyNum = p['jerseyNumber'];
    final pos = _detectPos(p['position'] as String?);
    final avatar = p['avatar'] as String?;
    final hasPhoto = avatar != null && avatar.startsWith('http');
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: statsBg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 210,
            pinned: true,
            backgroundColor: statsInk,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            title: Text(p['name'] ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.pin,
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF062A45), Color(0xFF05679B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: EdgeInsets.fromLTRB(20, top + 60, 20, 18),
                child: Row(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: CircleAvatar(
                        radius: 38,
                        backgroundColor: const Color(0xFFE2E8F0),
                        backgroundImage: hasPhoto ? NetworkImage(avatar) : null,
                        child: hasPhoto ? null : const Icon(Icons.person_rounded, size: 46, color: Color(0xFF94A3B8)),
                      ),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: statsInk,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(jerseyNum != null ? '#$jerseyNum' : '#–',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                      ),
                    ),
                  ]),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(p['name'] ?? '—',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.1)),
                        ),
                        if (isCaptain) ...[const SizedBox(width: 6), const Icon(Icons.star_rounded, color: Colors.amber, size: 20)],
                      ]),
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        _heroChip(_posIcon(pos), (p['position'] ?? 'Joueur').toString(), Colors.white.withOpacity(0.15)),
                        _heroChip(isActive ? Icons.check_circle_rounded : Icons.pause_circle_rounded, isActive ? 'Actif' : 'Inactif',
                            isActive ? const Color(0xFF16A34A).withOpacity(0.55) : const Color(0xFFDC2626).withOpacity(0.55)),
                        if (isCaptain) _heroChip(Icons.shield_rounded, 'Capitaine', const Color(0xFFF59E0B).withOpacity(0.6)),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Contact
                Row(children: [
                  Expanded(child: _contactTile(Icons.email_outlined, 'Email', (p['email'] ?? '').toString(), const Color(0xFF0EA5B7))),
                  const SizedBox(width: 10),
                  Expanded(child: _contactTile(Icons.phone_outlined, 'Téléphone', (p['phone'] ?? '').toString(), const Color(0xFF7C3AED))),
                ]),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator(color: Color(0xFF1A73E8))),
                  )
                else if (_stats == null)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: const Center(child: Text('Aucune statistique disponible', style: TextStyle(color: statsMuted))),
                  )
                else
                  ..._statsBlocks(_stats!, pos),
                StatsSectionTitle('Badges',
                    icon: Icons.emoji_events_rounded,
                    color: const Color(0xFFF59E0B),
                    trailing: TextButton.icon(
                      onPressed: _showAwardBadgeSheet,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Attribuer'),
                    )),
                _badgesGrid(),
                const StatsSectionTitle('Objectifs personnels', icon: Icons.track_changes_rounded, color: Color(0xFF1A73E8)),
                _buildGoalsInfoSection(),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroChip(IconData icon, String label, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _contactTile(IconData icon, String label, String value, Color color) {
    final empty = value.isEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11, color: statsMuted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(empty ? '—' : value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: statsInk)),
          ]),
        ),
      ]),
    );
  }

  IconData _posIcon(_PosType pos) {
    switch (pos) {
      case _PosType.gardien:   return Icons.back_hand_rounded;
      case _PosType.defenseur: return Icons.shield_rounded;
      case _PosType.milieu:    return Icons.compare_arrows_rounded;
      case _PosType.attaquant: return Icons.sports_soccer_rounded;
      case _PosType.autre:     return Icons.person_rounded;
    }
  }

  Color _accentOf(_PosType pos) {
    switch (pos) {
      case _PosType.gardien:   return const Color(0xFF3B82F6);
      case _PosType.defenseur: return const Color(0xFF10B981);
      case _PosType.milieu:    return const Color(0xFF8B5CF6);
      case _PosType.attaquant: return const Color(0xFFEF4444);
      case _PosType.autre:     return const Color(0xFF64748B);
    }
  }

  List<Widget> _statsBlocks(Map<String, dynamic> stats, _PosType pos) {
    final c = _accentOf(pos);
    final kpis = _kpisForPos(pos);
    final secondary = _secondaryForPos(pos);
    final perMatch = (stats['perMatchStats'] as List? ?? []).whereType<Map>().toList();
    final avail = perMatch.isEmpty ? <String>{} : perMatch.first.keys.map((k) => '$k').toSet();
    final opts = <({String key, String label, Color color})>[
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
    final sel = opts.isEmpty ? null : opts.firstWhere((o) => o.key == _selectedChartStat, orElse: () => opts.first);
    final last = perMatch.length > 10 ? perMatch.sublist(perMatch.length - 10) : perMatch;

    return [
      StatsHero(
        badgeIcon: _posIcon(pos),
        badge: 'Saison',
        trailing: '${_si(stats['matchesPlayed'])} matchs · ${_si(stats['minutesPlayed'])} min',
        kpis: [for (final k in kpis) StatKpi(k.label, _si(stats[k.key]), k.icon, Color.lerp(c, Colors.white, 0.35)!)],
      ),
      const SizedBox(height: 16),
      AnimatedRadar(skills: _radarValuesFor(pos, stats), color: Color.lerp(c, Colors.white, 0.3)!),
      if (sel != null) ...[
        StatsSectionTitle('Évolution par match', icon: Icons.show_chart_rounded, color: c),
        StatChips(options: opts, selected: sel.key, onSelect: (k) => setState(() => _selectedChartStat = k)),
        const SizedBox(height: 12),
        AnimatedLineChart(
          key: ValueKey(sel.key),
          title: sel.label,
          description: '${last.length} derniers matchs',
          labels: [for (final m in last) '${m['result'] ?? ''}'],
          values: [for (final m in last) _si(m[sel.key]).toDouble()],
          color: Color.lerp(sel.color, Colors.white, 0.25)!,
          lowerIsBetter: sel.key == 'goalsAgainst' || sel.key == 'yellowCards' || sel.key == 'redCards',
          labelColor: (i) => last[i]['result'] == 'V'
              ? const Color(0xFF4ADE80)
              : last[i]['result'] == 'D'
                  ? const Color(0xFFF87171)
                  : const Color(0xFF94A3B8),
          tooltipTitle: (i) => 'vs ${last[i]['opponent'] ?? '?'} (${last[i]['goalsFor'] ?? 0}-${last[i]['goalsAgainst'] ?? 0})',
          tooltipBody: (i) => '${_si(last[i][sel.key])} · ${sel.label}',
        ),
      ],
      if (secondary.isNotEmpty) ...[
        StatsSectionTitle('Détail', icon: Icons.analytics_outlined, color: c),
        StatBarsCard(color: c, items: [for (final k in secondary) StatBarItem(k.label, _si(stats[k.key]), k.icon)]),
      ],
      const StatsSectionTitle('Discipline', icon: Icons.style_rounded, color: Color(0xFFF59E0B)),
      StatBarsCard(color: const Color(0xFFF59E0B), items: [
        StatBarItem('Cartons jaunes', _si(stats['yellowCards']), Icons.style_rounded),
        StatBarItem('Cartons rouges', _si(stats['redCards']), Icons.style_rounded),
      ]),
    ];
  }

  Widget _badgesGrid() {
    if (_badgesLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(color: Color(0xFF1A73E8))),
      );
    }
    if (_badges.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 22),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          const BadgeMedal(size: 40),
          const SizedBox(height: 10),
          Text('Aucun badge pour le moment', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          const SizedBox(height: 2),
          Text('Appuie sur « Attribuer » pour récompenser ce joueur',
              style: TextStyle(color: Colors.grey[400], fontSize: 11)),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Wrap(
        alignment: WrapAlignment.start,
        children: [
          for (final b in _badges)
            SizedBox(
              width: (MediaQuery.of(context).size.width - 32 - 16) / 4,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(children: [
                  BadgeMedal(type: b['type'] as String?, rarity: b['rarity'] as String?, size: 44),
                  const SizedBox(height: 6),
                  Text(b['name'] as String? ?? '—',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statsInk, height: 1.2)),
                  Text(((_rarityMeta[b['rarity']] ?? _rarityMeta['common']!)['label']) as String,
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: ((_rarityMeta[b['rarity']] ?? _rarityMeta['common']!)['color']) as Color)),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  // ── Badges section ────────────────────────────────────────────────────────────
  static const _rarityMeta = {
    'common':   {'label': 'Commun',    'color': Color(0xFF94A3B8)},
    'uncommon': {'label': 'Inhabituel','color': Color(0xFF22C55E)},
    'rare':     {'label': 'Rare',      'color': Color(0xFF3B82F6)},
    'epic':     {'label': 'Épique',    'color': Color(0xFF8B5CF6)},
    'legendary':{'label': 'Légendaire','color': Color(0xFFF59E0B)},
  };

  // Note: 'tournament' is excluded — that's admin's domain
  static const _typeLabels = {
    'tournament':    'Tournoi',       // kept for display of existing badges, not for award
    'training':      'Entraînement',
    'match':         'Match',
    'achievement':   'Accomplissement',
    'participation': 'Participation',
    'excellence':    'Excellence',
  };


  void _showAwardBadgeSheet() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedType = 'achievement';
    String selectedRarity = 'common';
    String selectedIcon = '⭐';
    String sheetError = ''; // error shown inside the sheet

    const icons = ['⭐', '🏆', '⚽', '🥅', '🎯', '🔥', '💪', '🛡️', '👑', '💎'];
    // 'tournament' is reserved for admin — coaches award training/match/achievement/participation/excellence
    const types = ['achievement', 'match', 'training', 'participation', 'excellence'];
    const rarities = ['common', 'uncommon', 'rare', 'epic', 'legendary'];

    final playerId = widget.player['id'];
    final parsed = playerId is int ? playerId : int.tryParse(playerId.toString()) ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (_, sc) => Container(
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(children: [
              // Handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2)),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(children: [
                  const Icon(Icons.emoji_events, color: Color(0xFF55C1CF), size: 22),
                  const SizedBox(width: 10),
                  Text('Attribuer un badge à ${widget.player['name'] ?? ''}',
                      style: const TextStyle(color: Colors.white,
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ]),
              ),
              const Divider(color: Colors.white12, height: 1),
              // Form
              Expanded(child: ListView(controller: sc, padding:
                  const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
                // Icon picker
                const Text('Icône', style: TextStyle(
                    color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                SizedBox(height: 50, child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: icons.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final ic = icons[i];
                    final sel = selectedIcon == ic;
                    return GestureDetector(
                      onTap: () => setSheet(() => selectedIcon = ic),
                      child: Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: sel ? const Color(0xFF55C1CF).withOpacity(0.2) : const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: sel ? const Color(0xFF55C1CF) : Colors.white12,
                              width: sel ? 2 : 1),
                        ),
                        child: Center(child: Text(ic, style: const TextStyle(fontSize: 22))),
                      ),
                    );
                  },
                )),
                const SizedBox(height: 16),
                // Name
                const Text('Nom du badge *', style: TextStyle(
                    color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                _sheetTextField(nameCtrl, 'Ex: Meilleur buteur'),
                const SizedBox(height: 16),
                // Description
                const Text('Description (optionnelle)', style: TextStyle(
                    color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                _sheetTextField(descCtrl, 'Ex: A marqué 10 buts cette saison',
                    maxLines: 2),
                const SizedBox(height: 16),
                // Type
                const Text('Catégorie', style: TextStyle(
                    color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 6, children: types.map((t) {
                  final sel = selectedType == t;
                  return GestureDetector(
                    onTap: () => setSheet(() => selectedType = t),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFF55C1CF).withOpacity(0.15) : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: sel ? const Color(0xFF55C1CF) : Colors.white12),
                      ),
                      child: Text(_typeLabels[t] ?? t,
                          style: TextStyle(
                              color: sel ? const Color(0xFF55C1CF) : Colors.white54,
                              fontSize: 12, fontWeight: FontWeight.w500)),
                    ),
                  );
                }).toList()),
                const SizedBox(height: 16),
                // Rarity
                const Text('Rareté', style: TextStyle(
                    color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 6, children: rarities.map((r) {
                  final meta = _rarityMeta[r]!;
                  final color = meta['color'] as Color;
                  final sel = selectedRarity == r;
                  return GestureDetector(
                    onTap: () => setSheet(() => selectedRarity = r),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel ? color.withOpacity(0.15) : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: sel ? color : Colors.white12,
                            width: sel ? 1.5 : 1),
                      ),
                      child: Text(meta['label'] as String,
                          style: TextStyle(
                              color: sel ? color : Colors.white54,
                              fontSize: 12, fontWeight: FontWeight.w500)),
                    ),
                  );
                }).toList()),
                const SizedBox(height: 20),
                // In-sheet error message
                if (sheetError.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.withOpacity(0.4)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: Text(sheetError,
                          style: const TextStyle(color: Colors.redAccent, fontSize: 12))),
                    ]),
                  ),
                // Submit
                SizedBox(width: double.infinity, height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF55C1CF),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      final desc = descCtrl.text.trim();
                      if (name.isEmpty) {
                        setSheet(() => sheetError = 'Le nom du badge est requis');
                        return;
                      }
                      setSheet(() => sheetError = '');
                      try {
                        await widget.service.awardBadge(parsed, {
                          'name': name,
                          'description': desc,
                          'type': selectedType,
                          'rarity': selectedRarity,
                          'icon': selectedIcon,
                        });
                        if (mounted) {
                          Navigator.pop(context);
                          // snackbar on the outer scaffold — visible after sheet closes
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Badge "$name" attribué à ${widget.player['name']} !'),
                            backgroundColor: Colors.green[700],
                          ));
                          _fetchBadges();
                        }
                      } catch (e) {
                        if (mounted) setSheet(() => sheetError = 'Erreur: ${e.toString().replaceFirst('Exception: ', '')}');
                      }
                    },
                    child: const Text('Attribuer le badge',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ),
              ])),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildGoalsInfoSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionHeader('Objectifs personnels', Icons.track_changes_outlined),
      const SizedBox(height: 10),
      _card(Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.blue.withAlpha(25),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.info_outline, color: Colors.blue, size: 20),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Les objectifs personnels sont définis et gérés directement par le joueur dans son application. Ils ne sont pas accessibles depuis l\'interface coach.',
            style: TextStyle(
                fontSize: 13, color: Color(0xFF334155), height: 1.45),
          ),
        ),
      ])),
    ]);
  }

  Widget _sheetTextField(TextEditingController ctrl, String hint, {int maxLines = 1}) =>
    TextField(
      controller: ctrl,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
        filled: true,
        fillColor: const Color(0xFF1E293B),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF55C1CF), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );

  // ── Stats card (same layout as coach_stats_page card) ────────────────────────

  int _si(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }





  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Text(
          title.toUpperCase(),
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700,
              color: Color(0xFF64748B), letterSpacing: 1.2),
        ),
      ],
    );
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 10, offset: const Offset(0, 2)),
        ],
      ),
      child: child,
    );
  }

}

// ─── Position helpers (shared) ────────────────────────────────────────────────
enum _PosType { gardien, defenseur, milieu, attaquant, autre }

_PosType _detectPos(String? raw) {
  if (raw == null) return _PosType.autre;
  final p = raw.toLowerCase();
  if (p.contains('gard') || p == 'gk') return _PosType.gardien;
  if (p.contains('def') || p == 'cb' || p == 'lb' || p == 'rb') return _PosType.defenseur;
  if (p.contains('mil') || p == 'cm' || p == 'cdm' || p == 'cam') return _PosType.milieu;
  if (p.contains('att') || p.contains('avant') || p == 'st' || p == 'cf' || p == 'lw' || p == 'rw') return _PosType.attaquant;
  return _PosType.autre;
}


class _KpiDef { final String label; final String key; final IconData icon;
  const _KpiDef(this.label, this.key, this.icon); }

List<_KpiDef> _kpisForPos(_PosType pos) {
  switch (pos) {
    case _PosType.gardien:
      return [_KpiDef('Arrêts','saves',Icons.pan_tool), _KpiDef('Clean sheets','cleanSheets',Icons.verified),
              _KpiDef('Buts enc.','goalsConceded',Icons.sports_soccer), _KpiDef('Pén. arrêtés','penaltiesSaved',Icons.security)];
    case _PosType.defenseur:
      return [_KpiDef('Tacles','tackles',Icons.shield), _KpiDef('Interceptions','interceptions',Icons.pan_tool),
              _KpiDef('Dégagements','clearances',Icons.arrow_upward), _KpiDef('Duels gagnés','duelsWon',Icons.emoji_events)];
    case _PosType.milieu:
      return [_KpiDef('Passes','passes',Icons.swap_horiz), _KpiDef('Passes clés','keyPasses',Icons.star),
              _KpiDef('Passes déc.','assists',Icons.assistant), _KpiDef('Buts','goals',Icons.sports_soccer)];
    case _PosType.attaquant:
    case _PosType.autre:
      return [_KpiDef('Buts','goals',Icons.sports_soccer), _KpiDef('Passes déc.','assists',Icons.assistant),
              _KpiDef('Tirs','shots',Icons.gps_fixed), _KpiDef('Tirs cadrés','shotsOnTarget',Icons.my_location)];
  }
}

List<_KpiDef> _secondaryForPos(_PosType pos) {
  switch (pos) {
    case _PosType.gardien:
      return [_KpiDef('Passes','passes',Icons.swap_horiz), _KpiDef('Passes clés','keyPasses',Icons.star),
              _KpiDef('Dégagements','clearances',Icons.arrow_upward), _KpiDef('Duels aériens','aerialDuelsWon',Icons.flight)];
    case _PosType.defenseur:
      return [_KpiDef('Passes','passes',Icons.swap_horiz), _KpiDef('Buts','goals',Icons.sports_soccer),
              _KpiDef('Duels aériens','aerialDuelsWon',Icons.flight), _KpiDef('Fautes','foulsCommitted',Icons.report_problem)];
    case _PosType.milieu:
      return [_KpiDef('Tacles','tackles',Icons.shield), _KpiDef('Interceptions','interceptions',Icons.pan_tool),
              _KpiDef('Dribbles','dribbles',Icons.directions_run), _KpiDef('Fautes','foulsCommitted',Icons.report_problem)];
    case _PosType.attaquant:
    case _PosType.autre:
      return [_KpiDef('Passes','passes',Icons.swap_horiz), _KpiDef('Dribbles','dribbles',Icons.directions_run),
              _KpiDef('Hors-jeu','offsides',Icons.flag), _KpiDef('Fautes','foulsCommitted',Icons.report_problem)];
  }
}

List<Map<String, dynamic>> _chartStatsForPos(_PosType pos) {
  switch (pos) {
    case _PosType.gardien:
      return [
        {'name':'Arrêts','key':'saves','icon':Icons.pan_tool,'color':const Color(0xFF3B82F6)},
        {'name':'Clean sheets','key':'cleanSheets','icon':Icons.verified,'color':const Color(0xFF10B981)},
        {'name':'Buts enc.','key':'goalsConceded','icon':Icons.sports_soccer,'color':const Color(0xFFEF4444)},
        {'name':'Cartons j.','key':'yellowCards','icon':Icons.warning,'color':const Color(0xFFF59E0B)},
      ];
    case _PosType.defenseur:
      return [
        {'name':'Tacles','key':'tackles','icon':Icons.shield,'color':const Color(0xFF3B82F6)},
        {'name':'Interceptions','key':'interceptions','icon':Icons.pan_tool,'color':const Color(0xFF10B981)},
        {'name':'Buts','key':'goals','icon':Icons.sports_soccer,'color':const Color(0xFF8B5CF6)},
        {'name':'Cartons j.','key':'yellowCards','icon':Icons.warning,'color':const Color(0xFFF59E0B)},
      ];
    case _PosType.milieu:
      return [
        {'name':'Passes','key':'passes','icon':Icons.swap_horiz,'color':const Color(0xFF3B82F6)},
        {'name':'Passes déc.','key':'assists','icon':Icons.assistant,'color':const Color(0xFF10B981)},
        {'name':'Buts','key':'goals','icon':Icons.sports_soccer,'color':const Color(0xFF8B5CF6)},
        {'name':'Cartons j.','key':'yellowCards','icon':Icons.warning,'color':const Color(0xFFF59E0B)},
      ];
    case _PosType.attaquant:
    case _PosType.autre:
      return [
        {'name':'Buts','key':'goals','icon':Icons.sports_soccer,'color':const Color(0xFF10B981)},
        {'name':'Passes déc.','key':'assists','icon':Icons.assistant,'color':const Color(0xFF3B82F6)},
        {'name':'Tirs','key':'shots','icon':Icons.gps_fixed,'color':const Color(0xFF8B5CF6)},
        {'name':'Cartons j.','key':'yellowCards','icon':Icons.warning,'color':const Color(0xFFF59E0B)},
      ];
  }
}

Map<String, double> _radarValuesFor(_PosType pos, Map<String, dynamic> s) {
  int v(String k) { final x = s[k]; if (x == null) return 0; if (x is int) return x; if (x is double) return x.toInt(); return int.tryParse(x.toString()) ?? 0; }
  switch (pos) {
    case _PosType.gardien:
      return {'ARRÊTS':(v('saves')*8.0).clamp(0,99),'CLEAN SH.':(v('cleanSheets')*20.0).clamp(0,99),
              'PASSES':(v('passes')*0.8).clamp(0,99),'RÉFLEXES':(v('saves')*6.0+v('penaltiesSaved')*15.0).clamp(0,99),
              'POSITION':(v('saves')*4.0+v('cleanSheets')*10.0).clamp(0,99),'AÉRIEN':(v('aerialDuelsWon')*8.0+v('clearances')*5.0).clamp(0,99)};
    case _PosType.defenseur:
      return {'TACLES':(v('tackles')*8.0).clamp(0,99),'INTERC.':(v('interceptions')*8.0).clamp(0,99),
              'DÉGAG.':(v('clearances')*6.0).clamp(0,99),'PASSES':(v('passes')*0.5).clamp(0,99),
              'DUELS':(v('duelsWon')*5.0).clamp(0,99),'AÉRIEN':(v('aerialDuelsWon')*8.0).clamp(0,99)};
    case _PosType.milieu:
      return {'PASSES':(v('passes')*0.5).clamp(0,99),'PASSES D.':(v('assists')*15.0+v('keyPasses')*8.0).clamp(0,99),
              'BUTS':(v('goals')*20.0).clamp(0,99),'TACLES':(v('tackles')*8.0).clamp(0,99),
              'DRIBBLES':(v('dribbles')*10.0).clamp(0,99),'PHYSIQUE':(v('minutesPlayed')/10.0).clamp(0,99)};
    case _PosType.attaquant:
    case _PosType.autre:
      return {'BUTS':(v('goals')*20.0).clamp(0,99),'PASSES D.':(v('assists')*15.0).clamp(0,99),
              'TIRS':(v('shots')*5.0+v('shotsOnTarget')*8.0).clamp(0,99),'DRIBBLES':(v('dribbles')*10.0).clamp(0,99),
              'VITESSE':(v('dribbles')*8.0+v('offsides')*3.0).clamp(0,99),'PHYSIQUE':(v('minutesPlayed')/10.0).clamp(0,99)};
  }
}

// ─── Mini radar painter ───────────────────────────────────────────────────────
