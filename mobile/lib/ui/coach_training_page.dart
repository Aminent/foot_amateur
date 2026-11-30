import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../services/coach_service.dart';
import '../services/api_client.dart';
import 'training_attendance_page.dart';
import '../widgets/training_design.dart';

class CoachTrainingPage extends StatefulWidget {
  final AuthController auth;
  final VoidCallback? onBackToProfile;
  const CoachTrainingPage({super.key, required this.auth, this.onBackToProfile});

  @override
  State<CoachTrainingPage> createState() => _CoachTrainingPageState();
}

class _CoachTrainingPageState extends State<CoachTrainingPage> {
  late CoachService _coachService;
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;
  String? _error;

  // Filter: 'all' | 'scheduled' | 'completed'
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _coachService = CoachService(ApiClient(token: widget.auth.token));
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() { _loading = true; _error = null; });
    try {
      final sessions = await _coachService.getMyTrainings();
      setState(() { _sessions = sessions; _loading = false; });
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _sessions;
    return _sessions.where((s) => s['statusRaw'] == _filter).toList();
  }

  // ── type helpers ─────────────────────────────────────────────────────────────



  // ── build ─────────────────────────────────────────────────────────────────────

  DateTime? _selectedDay;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Séances d\'entraînement'),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (widget.onBackToProfile != null) {
              widget.onBackToProfile!();
            } else if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
      ),
      floatingActionButton: _loading || _error != null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(null),
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nouvelle séance', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1A73E8)))
          : _error != null
              ? _buildError()
              : _buildList(),
    );
  }

  // ── filtres ──────────────────────────────────────────────────────────────────

  Widget _buildFilterBar() {
    final all = _sessions.length;
    final scheduled = _sessions.where((s) => s['statusRaw'] == 'scheduled').length;
    final completed = _sessions.where((s) => s['statusRaw'] == 'completed').length;
    Widget seg(String key, String label, int n) {
      final sel = _filter == key;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _filter = key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: sel ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: sel ? [BoxShadow(color: Colors.black.withAlpha(15), blurRadius: 6, offset: const Offset(0, 2))] : null,
            ),
            child: Column(children: [
              Text('$n', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: sel ? const Color(0xFF1A73E8) : const Color(0xFF334155))),
              Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: sel ? const Color(0xFF1A73E8) : const Color(0xFF64748B))),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE5E9F0), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        seg('all', 'Toutes', all),
        seg('scheduled', 'À venir', scheduled),
        seg('completed', 'Terminées', completed),
      ]),
    );
  }

  // ── liste ────────────────────────────────────────────────────────────────────

  Widget _buildList() {
    final now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    var list = _filtered;
    if (_selectedDay != null) {
      list = list.where((s) {
        final d = trainingDate(s);
        return d != null && sameDay(d, _selectedDay!);
      }).toList();
    }
    final upcoming = list.where((s) => s['statusRaw'] == 'scheduled').toList()
      ..sort((a, b) => (trainingDate(a) ?? now).compareTo(trainingDate(b) ?? now));
    final others = list.where((s) => s['statusRaw'] != 'scheduled').toList()
      ..sort((a, b) => (trainingDate(b) ?? now).compareTo(trainingDate(a) ?? now));
    final next = _selectedDay == null && upcoming.isNotEmpty ? upcoming.first : null;
    final restUpcoming = next == null ? upcoming : upcoming.skip(1).toList();

    return RefreshIndicator(
      onRefresh: _loadSessions,
      color: const Color(0xFF1A73E8),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          WeekStrip(
            sessions: _sessions,
            selected: _selectedDay,
            onSelect: (d) => setState(() => _selectedDay = d),
          ),
          const SizedBox(height: 14),
          _buildFilterBar(),
          if (next != null) ...[
            const SizedBox(height: 16),
            NextSessionHero(
              session: next,
              onTap: () => _openForm(next),
              trailing: Row(children: [
                Expanded(child: _heroBtn(Icons.checklist_rounded, 'Présences', () => _openAttendance(next))),
                const SizedBox(width: 10),
                Expanded(child: _heroBtn(Icons.check_rounded, 'Terminée', () => _markCompleted(next), filled: true)),
              ]),
            ),
          ],
          if (restUpcoming.isNotEmpty) ...[
            TrainingSectionTitle(_selectedDay == null ? 'À venir' : 'Ce jour-là', count: restUpcoming.length),
            ...restUpcoming.map(_buildCard),
          ],
          if (others.isNotEmpty) ...[
            TrainingSectionTitle('Historique', count: others.length),
            ...others.map(_buildCard),
          ],
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(children: [
                SizedBox(width: 130, height: 130, child: Lottie.asset('assets/empty_state.json')),
                const SizedBox(height: 12),
                Text(
                  _selectedDay != null
                      ? 'Aucune séance ce jour-là'
                      : _filter == 'scheduled'
                          ? 'Aucune séance à venir'
                          : _filter == 'completed'
                              ? 'Aucune séance terminée'
                              : 'Aucune séance programmée',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text('Crée une séance avec le bouton « Nouvelle séance »',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _heroBtn(IconData icon, String label, VoidCallback onTap, {bool filled = false}) {
    return Material(
      color: filled ? Colors.white : Colors.white.withOpacity(0.18),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: filled ? const Color(0xFF0F172A) : Colors.white),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: filled ? const Color(0xFF0F172A) : Colors.white)),
          ]),
        ),
      ),
    );
  }

  // ── carte séance ─────────────────────────────────────────────────────────────

  Widget _buildCard(Map<String, dynamic> s) {
    final completed = s['statusRaw'] == 'completed';
    final loc = (s['location'] ?? '').toString();
    return SessionCard(
      session: s,
      onTap: completed ? null : () => _openForm(s),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF475569)),
        onSelected: (v) {
          switch (v) {
            case 'edit':
              _openForm(s);
              break;
            case 'attendance':
              _openAttendance(s);
              break;
            case 'done':
              _markCompleted(s);
              break;
            case 'delete':
              _confirmDelete(s);
              break;
            case 'maps':
              _openMaps(loc);
              break;
          }
        },
        itemBuilder: (_) => [
          if (!completed) _menuItem('edit', Icons.edit_outlined, 'Modifier'),
          _menuItem('attendance', Icons.checklist_rounded, 'Présences'),
          if (!completed) _menuItem('done', Icons.check_circle_outline, 'Marquer terminée'),
          if (loc.isNotEmpty) _menuItem('maps', Icons.map_outlined, 'Ouvrir dans Maps'),
          _menuItem('delete', Icons.delete_outline, 'Supprimer'),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String v, IconData icon, String label) => PopupMenuItem(
        value: v,
        child: Row(children: [Icon(icon, size: 20, color: const Color(0xFF334155)), const SizedBox(width: 10), Text(label)]),
      );




  Future<void> _openMaps(String location) async {
    final query = Uri.encodeComponent(location);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'ouvrir Maps')),
        );
      }
    }
  }

  Future<void> _openAttendance(Map<String, dynamic> s) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrainingAttendancePage(
          auth: widget.auth,
          sessionId: s['id'] as int,
          sessionTitle: s['title'] as String,
          sessionDate: '${s['date']} à ${s['time']}',
        ),
      ),
    );
  }

  // ── error state ───────────────────────────────────────────────────────────────

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('Impossible de charger les séances', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(_error ?? '', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadSessions,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF55C1CF), foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  // ── mark completed ────────────────────────────────────────────────────────────

  Future<void> _markCompleted(Map<String, dynamic> s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Marquer comme terminée'),
        content: Text('Confirmer la fin de la séance "${s['title']}" ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _coachService.updateTraining(s['id'], {'status': 'completed'});
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Séance marquée comme terminée ✓'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── delete ────────────────────────────────────────────────────────────────────

  Future<void> _confirmDelete(Map<String, dynamic> s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Supprimer la séance'),
        content: Text('Supprimer "${s['title']}" ? Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _coachService.deleteTraining(s['id']);
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Séance supprimée'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── form (create / edit) ──────────────────────────────────────────────────────

  void _openForm(Map<String, dynamic>? existing) {
    final isEdit = existing != null;
    final titleCtrl    = TextEditingController(text: existing?['title'] ?? '');
    final descCtrl     = TextEditingController(text: existing?['description'] ?? '');
    final locationCtrl = TextEditingController(text: existing?['location'] ?? '');
    final durationCtrl = TextEditingController(
        text: existing?['durationMin'] != null ? existing!['durationMin'].toString() : '');
    final notesCtrl    = TextEditingController(text: existing?['notes'] ?? '');

    String selectedType   = existing?['typeRaw'] ?? 'technique';
    String selectedStatus = existing?['statusRaw'] ?? 'scheduled';
    DateTime? selectedDate;
    TimeOfDay? selectedTime;

    // Parse existing date/time
    // ignore: unnecessary_null_comparison
    if (isEdit && existing != null && (existing['dateIso'] as String? ?? '').isNotEmpty) {
      try {
        final dt = DateTime.parse(existing['dateIso'] as String);
        selectedDate = DateTime(dt.year, dt.month, dt.day);
        selectedTime = TimeOfDay(hour: dt.hour, minute: dt.minute);
      } catch (_) {}
    }

    final dateCtrl = TextEditingController(text: existing?['date'] ?? '');
    final timeCtrl = TextEditingController(text: existing?['time'] ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return DraggableScrollableSheet(
            initialChildSize: 0.9,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (_, controller) => Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  // Handle bar
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                  ),
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                    child: Row(
                      children: [
                        Text(
                          isEdit ? 'Modifier la séance' : 'Nouvelle séance',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  // Scrollable form
                  Expanded(
                    child: ListView(
                      controller: controller,
                      padding: EdgeInsets.only(
                        left: 20, right: 20, top: 16,
                        bottom: MediaQuery.of(ctx).viewInsets.bottom + 100,
                      ),
                      children: [
                        // Title
                        _formField('Titre *', titleCtrl, hint: 'Ex : Travail technique'),
                        const SizedBox(height: 14),
                        // Description
                        _formField('Description', descCtrl, hint: 'Objectifs de la séance…', maxLines: 3),
                        const SizedBox(height: 14),

                        // Type dropdown
                        _label('Type *'),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: selectedType,
                          decoration: _inputDeco(null),
                          items: const [
                            DropdownMenuItem(value: 'technique', child: Text('⚽ Technique')),
                            DropdownMenuItem(value: 'tactique',  child: Text('🗺️ Tactique')),
                            DropdownMenuItem(value: 'physique',  child: Text('🏃 Physique')),
                            DropdownMenuItem(value: 'match',     child: Text('🏆 Match')),
                            DropdownMenuItem(value: 'autre',     child: Text('📋 Autre')),
                          ],
                          onChanged: (v) { if (v != null) setSheetState(() => selectedType = v); },
                        ),
                        const SizedBox(height: 14),

                        // Date
                        _label('Date *'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: dateCtrl,
                          readOnly: true,
                          decoration: _inputDeco('JJ/MM/AAAA').copyWith(
                            suffixIcon: const Icon(Icons.calendar_today, size: 18),
                          ),
                          onTap: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: selectedDate ?? DateTime.now(),
                              firstDate: DateTime.now().subtract(const Duration(days: 365)),
                              lastDate: DateTime.now().add(const Duration(days: 730)),
                            );
                            if (d != null) {
                              setSheetState(() {
                                selectedDate = d;
                                dateCtrl.text =
                                    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // Time
                        _label('Heure *'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: timeCtrl,
                          readOnly: true,
                          decoration: _inputDeco('HH:MM').copyWith(
                            suffixIcon: const Icon(Icons.access_time, size: 18),
                          ),
                          onTap: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: selectedTime ?? TimeOfDay.now(),
                            );
                            if (t != null) {
                              setSheetState(() {
                                selectedTime = t;
                                timeCtrl.text =
                                    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // Duration + Location (side by side)
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Durée (min)'),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: durationCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: _inputDeco('90'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Lieu'),
                                  const SizedBox(height: 6),
                                  _formField(null, locationCtrl, hint: 'Terrain A'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Status (edit only)
                        if (isEdit) ...[
                          _label('Statut'),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            value: selectedStatus,
                            decoration: _inputDeco(null),
                            items: const [
                              DropdownMenuItem(value: 'scheduled',  child: Text('📅 À venir')),
                              DropdownMenuItem(value: 'completed',  child: Text('✅ Terminée')),
                              DropdownMenuItem(value: 'cancelled',  child: Text('❌ Annulée')),
                            ],
                            onChanged: (v) { if (v != null) setSheetState(() => selectedStatus = v); },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Notes
                        _formField('Notes', notesCtrl, hint: 'Remarques, exercices spécifiques…', maxLines: 3),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),

                  // Save button
                  Container(
                    padding: EdgeInsets.fromLTRB(
                        20, 12, 20, 12 + MediaQuery.of(ctx).padding.bottom),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Colors.grey.shade200)),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () => _saveForm(
                          ctx: ctx,
                          isEdit: isEdit,
                          existing: existing,
                          titleCtrl: titleCtrl,
                          descCtrl: descCtrl,
                          selectedDate: selectedDate,
                          selectedTime: selectedTime,
                          selectedType: selectedType,
                          selectedStatus: selectedStatus,
                          durationCtrl: durationCtrl,
                          locationCtrl: locationCtrl,
                          notesCtrl: notesCtrl,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          isEdit ? 'Enregistrer les modifications' : 'Créer la séance',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveForm({
    required BuildContext ctx,
    required bool isEdit,
    required Map<String, dynamic>? existing,
    required TextEditingController titleCtrl,
    required TextEditingController descCtrl,
    required DateTime? selectedDate,
    required TimeOfDay? selectedTime,
    required String selectedType,
    required String selectedStatus,
    required TextEditingController durationCtrl,
    required TextEditingController locationCtrl,
    required TextEditingController notesCtrl,
  }) async {
    // Validation
    if (titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Le titre est obligatoire'), backgroundColor: Colors.red),
      );
      return;
    }
    if (selectedDate == null || selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La date et l\'heure sont obligatoires'), backgroundColor: Colors.red),
      );
      return;
    }

    // Build ISO datetime
    final dt = DateTime(
      selectedDate.year, selectedDate.month, selectedDate.day,
      selectedTime.hour, selectedTime.minute,
    );

    final payload = <String, dynamic>{
      'title': titleCtrl.text.trim(),
      'type':  selectedType,
      'date':  dt.toIso8601String(),
    };
    final desc     = descCtrl.text.trim();
    final loc      = locationCtrl.text.trim();
    final notes    = notesCtrl.text.trim();
    final durStr   = durationCtrl.text.trim();
    final durInt   = durStr.isNotEmpty ? int.tryParse(durStr) : null;
    if (desc.isNotEmpty)   payload['description'] = desc;
    if (loc.isNotEmpty)    payload['location']    = loc;
    if (notes.isNotEmpty)  payload['notes']       = notes;
    if (durInt != null)    payload['duration']    = durInt;
    if (isEdit)            payload['status']      = selectedStatus;

    Navigator.pop(ctx); // close sheet first

    try {
      if (isEdit) {
        await _coachService.updateTraining(existing!['id'], payload);
      } else {
        await _coachService.createTraining(payload);
      }
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEdit ? 'Séance modifiée ✓' : 'Séance créée ✓'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── form helpers ──────────────────────────────────────────────────────────────

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
      );

  InputDecoration _inputDeco(String? hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF55C1CF), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        isDense: true,
      );

  Widget _formField(String? label, TextEditingController ctrl, {String? hint, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[_label(label), const SizedBox(height: 6)],
        TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          decoration: _inputDeco(hint),
        ),
      ],
    );
  }
}
