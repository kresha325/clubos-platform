import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class PlayerPerformanceScreen extends StatefulWidget {
  const PlayerPerformanceScreen({required this.clubId, super.key});
  final String clubId;
  @override
  State<PlayerPerformanceScreen> createState() => _PlayerPerformanceScreenState();
}

class _PlayerPerformanceScreenState extends State<PlayerPerformanceScreen> {
  String? _matchId;
  String? _playerId;
  final _minutes = TextEditingController(text: '0');
  final _goals = TextEditingController(text: '0');
  final _assists = TextEditingController(text: '0');
  final _yellow = TextEditingController(text: '0');
  final _red = TextEditingController(text: '0');
  bool _mvp = false;
  bool _busy = false;
  String? _message;
  @override
  void dispose() { _minutes.dispose(); _goals.dispose(); _assists.dispose(); _yellow.dispose(); _red.dispose(); super.dispose(); }

  Future<void> _save() async {
    int? read(TextEditingController c) => int.tryParse(c.text.trim());
    final values = [read(_minutes), read(_goals), read(_assists), read(_yellow), read(_red)];
    if (_matchId == null || _playerId == null || values.any((v) => v == null)) {
      setState(() => _message = 'Select a match and player, then enter valid whole numbers.'); return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('recordPlayerMatchPerformance').call({
        'clubId': widget.clubId, 'matchId': _matchId, 'playerId': _playerId,
        'minutes': values[0], 'goals': values[1], 'assists': values[2],
        'yellowCards': values[3], 'redCards': values[4], 'isMvp': _mvp,
      });
      if (mounted) setState(() => _message = 'Player performance saved.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not save performance.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Widget _numberField(TextEditingController c, String label) => SizedBox(width: 105, child: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())));

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    return Scaffold(appBar: AppBar(title: const Text('Player performance')), body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Record match statistics', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: club.collection('matches').where('status', isEqualTo: 'completed').orderBy('kickoff', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Could not load completed matches.');
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final matches = snapshot.data!.docs;
          if (matches.isEmpty) return const Text('Record a match result before entering player statistics.');
          if (_matchId == null || !matches.any((m) => m.id == _matchId)) _matchId = matches.first.id;
          final match = matches.firstWhere((m) => m.id == _matchId);
          final teamId = match.data()['teamId'] as String? ?? '';
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(value: _matchId, decoration: const InputDecoration(labelText: 'Completed match', border: OutlineInputBorder()),
              items: matches.map((m) {
                final d = m.data(); final date = d['kickoff'] is Timestamp ? (d['kickoff'] as Timestamp).toDate().toLocal() : null;
                final dateLabel = date == null ? '' : '${date.day}/${date.month}/${date.year}';
                return DropdownMenuItem(value: m.id, child: Text('${d['teamCategory'] ?? ''} vs ${d['opponent'] ?? ''} • $dateLabel'));
              }).toList(),
              onChanged: (v) => setState(() { _matchId = v; _playerId = null; })),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: club.collection('players').where('teamId', isEqualTo: teamId).where('status', isEqualTo: 'active').snapshots(),
              builder: (context, ps) {
                if (ps.hasError) return const Text('Could not load eligible team players.');
                if (!ps.hasData) return const LinearProgressIndicator();
                final players = ps.data!.docs;
                if (players.isEmpty) return const Text('No active players for this team.');
                if (_playerId == null || !players.any((p) => p.id == _playerId)) _playerId = players.first.id;
                return DropdownButtonFormField<String>(value: _playerId, decoration: const InputDecoration(labelText: 'Player', border: OutlineInputBorder()),
                  items: players.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.data()['firstName'] ?? ''} ${p.data()['lastName'] ?? ''}'))).toList(),
                  onChanged: (v) => setState(() => _playerId = v));
              }),
          ]);
        }),
      const SizedBox(height: 16),
      Wrap(spacing: 10, runSpacing: 12, children: [_numberField(_minutes, 'Minutes'), _numberField(_goals, 'Goals'), _numberField(_assists, 'Assists'), _numberField(_yellow, 'Yellow cards'), _numberField(_red, 'Red cards')]),
      CheckboxListTile(contentPadding: EdgeInsets.zero, value: _mvp, onChanged: (v) => setState(() => _mvp = v ?? false), title: const Text('Player of the match (MVP)')),
      if (_message != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_message!)),
      FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.save_outlined), label: Text(_busy ? 'Saving…' : 'Save performance')),
      const SizedBox(height: 8),
      const Text('One performance record is stored per player per match. Editing a record updates season totals instead of double-counting the appearance.'),
      const Divider(height: 32),
      Text('Player season totals', style: Theme.of(context).textTheme.titleLarge),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: club.collection('players').orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Season totals are available to club managers and assigned coaches only.');
          if (!snapshot.hasData) return const LinearProgressIndicator();
          if (snapshot.data!.docs.isEmpty) return const Text('No players registered.');
          return Column(children: snapshot.data!.docs.map((doc) {
            final d = doc.data(); final stats = Map<String, dynamic>.from(d['stats'] as Map? ?? {});
            return ListTile(contentPadding: EdgeInsets.zero, title: Text('${d['firstName'] ?? ''} ${d['lastName'] ?? ''}'),
              subtitle: Text('Apps ${stats['appearances'] ?? 0} • Min ${stats['minutes'] ?? 0} • G ${stats['goals'] ?? 0} • A ${stats['assists'] ?? 0} • YC ${stats['yellowCards'] ?? 0} • RC ${stats['redCards'] ?? 0} • MVP ${stats['mvpAwards'] ?? 0}'));
          }).toList());
        }),
    ]));
  }
}