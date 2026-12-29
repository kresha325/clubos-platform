import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class TrainingAttendanceScreen extends StatefulWidget {
  const TrainingAttendanceScreen({required this.clubId, super.key});
  final String clubId;
  @override
  State<TrainingAttendanceScreen> createState() => _TrainingAttendanceScreenState();
}

class _TrainingAttendanceScreenState extends State<TrainingAttendanceScreen> {
  String? _sessionId;
  final Map<String, String> _attendance = {};
  bool _saving = false;
  String? _message;

  Future<void> _save() async {
    if (_sessionId == null || _attendance.isEmpty) {
      setState(() => _message = 'Select a session and mark at least one player.');
      return;
    }
    setState(() { _saving = true; _message = null; });
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('recordTrainingAttendance')
          .call({'clubId': widget.clubId, 'sessionId': _sessionId, 'attendance': _attendance});
      if (mounted) setState(() => _message = 'Attendance saved for ${result.data['recorded']} players.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not save attendance.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    return Scaffold(
      appBar: AppBar(title: const Text('Training attendance')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: club.collection('trainingSessions').orderBy('startsAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Could not load sessions.');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final sessions = snapshot.data!.docs;
              if (sessions.isEmpty) return const Text('Create a training session first.');
              if (_sessionId == null || !sessions.any((s) => s.id == _sessionId)) _sessionId = sessions.first.id;
              final selected = sessions.firstWhere((s) => s.id == _sessionId);
              final teamId = selected.data()['teamId'] as String? ?? '';
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                DropdownButtonFormField<String>(
                  value: _sessionId,
                  decoration: const InputDecoration(labelText: 'Training session', border: OutlineInputBorder()),
                  items: sessions.map((s) {
                    final d = s.data();
                    final date = d['startsAt'] is Timestamp ? (d['startsAt'] as Timestamp).toDate().toLocal() : null;
                    final dateLabel = date == null ? (d['title'] as String? ?? 'Training') : '${date.day}/${date.month} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                    return DropdownMenuItem(value: s.id, child: Text('${d['teamCategory'] ?? ''} • $dateLabel'));
                  }).toList(),
                  onChanged: (value) => setState(() { _sessionId = value; _attendance.clear(); }),
                ),
                const SizedBox(height: 20),
                Text('Player list', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: club.collection('players').where('teamId', isEqualTo: teamId).where('status', isEqualTo: 'active').snapshots(),
                  builder: (context, playerSnapshot) {
                    if (playerSnapshot.hasError) return const Text('Could not load team players.');
                    if (!playerSnapshot.hasData) return const LinearProgressIndicator();
                    final players = playerSnapshot.data!.docs;
                    if (players.isEmpty) return const Text('No active players in this team.');
                    return Column(children: players.map((player) {
                      final data = player.data();
                      final name = '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
                      final status = _attendance.putIfAbsent(player.id, () => 'present');
                      return Card(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Wrap(spacing: 4, children: [
                            for (final option in ['present', 'absent', 'excused', 'late'])
                              ChoiceChip(
                                label: Text(switch (option) { 'present' => 'Present', 'absent' => 'Absent', 'excused' => 'Excused', _ => 'Late' }),
                                selected: status == option,
                                onSelected: (_) => setState(() => _attendance[player.id] = option),
                              ),
                          ]),
                        ]),
                      ));
                    }).toList());
                  },
                ),
              ]);
            },
          ),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!)),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'Saving…' : 'Save attendance')),
          const SizedBox(height: 8),
          const Text('Attendance is saved as a roster snapshot for the selected session.'),
        ],
      ),
    );
  }
}