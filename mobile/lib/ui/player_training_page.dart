import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../services/player_service.dart';
import '../services/api_client.dart';
import '../widgets/custom_widgets.dart';
import '../widgets/training_design.dart';

class PlayerTrainingPage extends StatefulWidget {
  final AuthController auth;
  const PlayerTrainingPage({super.key, required this.auth});

  @override
  State<PlayerTrainingPage> createState() => _PlayerTrainingPageState();
}

class _PlayerTrainingPageState extends State<PlayerTrainingPage> {
  late PlayerService _playerService;
  late Future<List<Map<String, dynamic>>> _trainingsFuture;
  int? _attendanceRate;

  @override
  void initState() {
    super.initState();
    _playerService = PlayerService(ApiClient(token: widget.auth.token));
    _trainingsFuture = _loadTrainings();
    _loadAttendance();
  }

  Future<List<Map<String, dynamic>>> _loadTrainings() async {
    return await _playerService.getMyTrainingSessions();
  }

  Future<void> _loadAttendance() async {
    final data = await _playerService.getMyAttendance();
    if (mounted) setState(() => _attendanceRate = data['rate'] as int?);
  }

  Future<void> _refreshData() async {
    setState(() { _trainingsFuture = _loadTrainings(); });
    _loadAttendance();
  }

  Future<void> _openMaps(String location) async {
    final query = Uri.encodeComponent(location);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d\'ouvrir Maps')));
    }
  }

  DateTime? _selectedDay;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Mes entraînements'),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        color: const Color(0xFF1A73E8),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _trainingsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: Color(0xFF1A73E8)));
            }
            if (snapshot.hasError) {
              return AppErrorWidget(message: snapshot.error.toString(), onRetry: _refreshData);
            }
            final trainings = snapshot.data ?? [];
            if (trainings.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 80),
                SizedBox(width: 150, height: 150, child: Lottie.asset('assets/empty_state.json')),
                const SizedBox(height: 16),
                Text('Aucun entraînement pour le moment',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                Text('Ton coach ajoutera prochainement des séances',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
              ]);
            }

            final now = DateTime.now();
            bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
            final upcoming = trainings.where((t) {
              final d = trainingDate(t);
              return !trainingIsDone(t) && !trainingIsCancelled(t) && (d == null || !d.isBefore(DateTime(now.year, now.month, now.day)));
            }).toList()
              ..sort((a, b) => (trainingDate(a) ?? now).compareTo(trainingDate(b) ?? now));
            final past = trainings.where((t) => !upcoming.contains(t)).toList()
              ..sort((a, b) => (trainingDate(b) ?? now).compareTo(trainingDate(a) ?? now));

            final dayFilter = _selectedDay;
            List<Map<String, dynamic>> filter(List<Map<String, dynamic>> l) => dayFilter == null
                ? l
                : l.where((t) {
                    final d = trainingDate(t);
                    return d != null && sameDay(d, dayFilter);
                  }).toList();

            final next = upcoming.isNotEmpty ? upcoming.first : null;
            final up = filter(dayFilter == null && next != null ? upcoming.skip(1).toList() : upcoming);
            final ps = filter(past);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                if (_attendanceRate != null) ...[_buildAttendanceBanner(), const SizedBox(height: 14)],
                WeekStrip(
                  sessions: trainings,
                  selected: _selectedDay,
                  onSelect: (d) => setState(() => _selectedDay = d),
                ),
                if (dayFilter == null && next != null) ...[
                  const SizedBox(height: 16),
                  NextSessionHero(session: next, onTap: () => _showTrainingDetails(context, next)),
                ],
                if (up.isNotEmpty) ...[
                  TrainingSectionTitle(dayFilter == null ? 'À venir' : 'Ce jour-là', count: up.length),
                  ...up.map((t) => SessionCard(session: t, onTap: () => _showTrainingDetails(context, t), trailing: _mapsButton(t))),
                ],
                if (ps.isNotEmpty) ...[
                  TrainingSectionTitle('Passées', count: ps.length),
                  ...ps.map((t) => SessionCard(session: t, onTap: () => _showTrainingDetails(context, t), trailing: _mapsButton(t))),
                ],
                if (dayFilter != null && up.isEmpty && ps.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text('Aucune séance ce jour-là',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[500])),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAttendanceBanner() {
    final rate = _attendanceRate!;
    final color = rate >= 80 ? const Color(0xFF16A34A) : rate >= 60 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 12, offset: const Offset(0, 3))],
      ),
      child: Row(children: [
        SizedBox(
          width: 58,
          height: 58,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: rate / 100.0,
                strokeWidth: 6,
                strokeCap: StrokeCap.round,
                backgroundColor: color.withAlpha(30),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            Text('$rate%', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: color)),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Taux de présence', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
            const SizedBox(height: 3),
            Text(
              rate >= 80 ? 'Excellent, continue comme ça !' : rate >= 60 ? 'Bien, encore un effort.' : 'Ta présence est à améliorer.',
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
          ]),
        ),
      ]),
    );
  }

Widget? _mapsButton(Map<String, dynamic> t) {    final loc = (t['location'] ?? '').toString();    if (loc.isEmpty) return null;    return IconButton(      tooltip: 'Ouvrir dans Maps',      onPressed: () => _openMaps(loc),      icon: const Icon(Icons.map_outlined, color: Color(0xFF1A73E8)),    );  }

  Color _getTrainingTypeColor(String? type) {
    switch (type?.toLowerCase()) {
      case 'technique':
        return Colors.blue;
      case 'tactique':
        return Colors.purple;
      case 'physique':
        return Colors.orange;
      case 'match':
        return Colors.green;
      default:
        return const Color(0xFF55C1CF);
    }
  }

  void _showTrainingDetails(BuildContext context, Map<String, dynamic> training) {
    final typeColor   = _getTrainingTypeColor(training['type']);
    final isCompleted = training['status'] == 'Terminé';
    final statusColor = isCompleted ? const Color(0xFF22C55E) : const Color(0xFFF59E0B);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0F172A),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // ── Drag handle ──────────────────────────────────────────
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // ── Header with gradient ────────────────────────────────
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [typeColor.withOpacity(0.3), typeColor.withOpacity(0.05)],
                  ),
                  border: Border.all(color: typeColor.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Type badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: typeColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: typeColor.withOpacity(0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_getTypeIcon(training['type']), size: 13, color: typeColor),
                              const SizedBox(width: 5),
                              Text(
                                training['type'] ?? 'Entraînement',
                                style: TextStyle(color: typeColor, fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        // Status badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: statusColor.withOpacity(0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(width: 6, height: 6,
                                decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                              const SizedBox(width: 5),
                              Text(
                                training['status'] ?? 'À venir',
                                style: TextStyle(color: statusColor, fontWeight: FontWeight.w700, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      training['title'] ?? 'Séance d\'entraînement',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20),
                    ),
                    if (training['description'] != null && training['description'].toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        training['description'],
                        style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13, height: 1.5),
                      ),
                    ],
                  ],
                ),
              ),

              // ── Scrollable info ─────────────────────────────────────
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    // Info grid
                    Row(
                      children: [
                        Expanded(child: _buildDetailTile(Icons.calendar_today_outlined, 'Date', training['date'] ?? '—', typeColor)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildDetailTile(Icons.access_time_outlined, 'Heure', training['time'] ?? '—', typeColor)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildDetailTile(Icons.timer_outlined, 'Durée', training['duration'] ?? '—', typeColor)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildDetailTile(Icons.group_outlined, 'Joueurs', '${training['players'] ?? 0}', typeColor)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDetailTile(Icons.location_on_outlined, 'Lieu', training['location'] ?? 'Non spécifié', typeColor, fullWidth: true),

                    // Exercises section
                    if (training['exercises'] != null && (training['exercises'] as List).isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text('Exercices', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 10),
                      ...(training['exercises'] as List).asMap().entries.map((e) => _buildExerciseItem(e.key + 1, e.value, typeColor)),
                    ],

                    // Notes section
                    if (training['notes'] != null && training['notes'].toString().isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text('Notes du coach', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Text(
                          training['notes'],
                          style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13, height: 1.6),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),
                    // Close button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: typeColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        child: const Text('Fermer', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailTile(IconData icon, String label, String value, Color color, {bool fullWidth = false}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseItem(int index, dynamic exercise, Color color) {
    final name = exercise is Map ? (exercise['name'] ?? exercise.toString()) : exercise.toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
            child: Center(child: Text('$index', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13))),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  IconData _getTypeIcon(String? type) {
    switch (type?.toLowerCase()) {
      case 'technique':  return Icons.sports_soccer;
      case 'tactique':   return Icons.schema_outlined;
      case 'physique':   return Icons.fitness_center;
      case 'match':      return Icons.emoji_events_outlined;
      default:           return Icons.sports;
    }
  }
}

