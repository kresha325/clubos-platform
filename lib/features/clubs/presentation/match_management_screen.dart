import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class MatchManagementScreen extends StatefulWidget {
  const MatchManagementScreen({required this.clubId, super.key});
  final String clubId;
  @override
  State<MatchManagementScreen> createState() => _MatchManagementScreenState();
}

class _MatchManagementScreenState extends State<MatchManagementScreen> {
  final _opponent = TextEditingController();
  final _venue = TextEditingController();
  final _competition = TextEditingController();
  String? _teamId;
  String? _seasonId;
  DateTime _kickoff = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _time = const TimeOfDay(hour: 15, minute: 0);
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _opponent.dispose();
    _venue.dispose();
    _competition.dispose();
    super.dispose();
  }

  Future<void> _schedule() async {
    if (_teamId == null || _opponent.text.trim().isEmpty || _venue.text.trim().isEmpty) {
      setState(() => _message = 'Select a team and enter opponent and venue.');
      return;
    }
    final kickoff = DateTime(_kickoff.year, _kickoff.month, _kickoff.day, _time.hour, _time.minute);
    if (!kickoff.isAfter(DateTime.now())) {
      setState(() => _message = 'Kickoff must be in the future.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('createClubMatch').call({
        'clubId': widget.clubId, 'teamId': _teamId,
        'opponent': _opponent.text.trim(), 'venue': _venue.text.trim(),
        'competition': _competition.text.trim(), 'seasonId': _seasonId, 'kickoffMs': kickoff.millisecondsSinceEpoch,
      });
      if (mounted) {
        _opponent.clear(); _venue.clear(); _competition.clear();
        setState(() => _message = 'Match scheduled.');
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not schedule match.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordResult(String matchId) async {
    final home = TextEditingController();
    final away = TextEditingController();
    final values = await showDialog<List<int>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Record match result'),
        content: Row(children: [
          Expanded(child: TextField(controller: home, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Club goals'))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('–')),
          Expanded(child: TextField(controller: away, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Opponent goals'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            final h = int.tryParse(home.text); final a = int.tryParse(away.text);
            if (h != null && a != null && h >= 0 && a >= 0) Navigator.pop(context, [h, a]);
          }, child: const Text('Save')),
        ],
      ),
    );
    home.dispose(); away.dispose();
    if (values == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('recordClubMatchResult').call({
        'clubId': widget.clubId, 'matchId': matchId,
        'homeScore': values[0], 'awayScore': values[1],
      });
      if (mounted) setState(() => _message = 'Match result saved.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not save result.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    return Scaffold(
      appBar: AppBar(title: const Text('Matches & results')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Schedule a match', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: club.collection('teams').where('status', isEqualTo: 'active').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Could not load teams.');
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final teams = snapshot.data!.docs;
            if (teams.isEmpty) return const Text('Create a team before scheduling a match.');
            if (_teamId == null || !teams.any((team) => team.id == _teamId)) _teamId = teams.first.id;
            return DropdownButtonFormField<String>(
              value: _teamId,
              decoration: const InputDecoration(labelText: 'Team', border: OutlineInputBorder()),
              items: teams.map((team) => DropdownMenuItem(value: team.id, child: Text('${team.data()['name'] ?? 'Team'} • ${team.data()['category'] ?? ''}'))).toList(),
              onChanged: (value) => setState(() => _teamId = value),
            );
          },
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: club.collection('seasons').where('status', isEqualTo: 'active').orderBy('startsAt', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Could not load active seasons.');
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final seasons = snapshot.data!.docs;
            if (seasons.isEmpty) {
              _seasonId = null;
              return const Text('No active season. You can schedule this match without linking it to a season.');
            }
            if (_seasonId == null || !seasons.any((s) => s.id == _seasonId)) _seasonId = seasons.first.id;
            return DropdownButtonFormField<String>(
              value: _seasonId,
              decoration: const InputDecoration(labelText: 'Season (optional)', border: OutlineInputBorder()),
              items: seasons.map((s) => DropdownMenuItem(value: s.id, child: Text(s.data()['name'] as String? ?? 'Season'))).toList(),
              onChanged: (v) => setState(() => _seasonId = v),
            );
          },
        ),
        const SizedBox(height: 12),
        TextField(controller: _opponent, decoration: const InputDecoration(labelText: 'Opponent', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _venue, decoration: const InputDecoration(labelText: 'Venue / field', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _competition, decoration: const InputDecoration(labelText: 'Competition (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          OutlinedButton(onPressed: () async {
            final date = await showDatePicker(context: context, initialDate: _kickoff, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730)));
            if (date != null && mounted) setState(() => _kickoff = date);
          }, child: Text('${_kickoff.day}/${_kickoff.month}/${_kickoff.year}')),
          OutlinedButton(onPressed: () async {
            final time = await showTimePicker(context: context, initialTime: _time);
            if (time != null && mounted) setState(() => _time = time);
          }, child: Text(_time.format(context))),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _busy ? null : _schedule, icon: const Icon(Icons.event_available), label: Text(_busy ? 'Please wait…' : 'Schedule match')),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_message!)),
        const Divider(height: 36),
        Text('Fixtures & results', style: Theme.of(context).textTheme.titleLarge),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: club.collection('matches').orderBy('kickoff', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Could not load matches.');
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final matches = snapshot.data!.docs;
            if (matches.isEmpty) return const Text('No matches scheduled yet.');
            return Column(children: matches.map((match) {
              final data = match.data();
              final kickoff = data['kickoff'] is Timestamp ? (data['kickoff'] as Timestamp).toDate().toLocal() : null;
              final completed = data['status'] == 'completed';
              return Card(child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.sports_soccer)),
                title: Text('${data['teamCategory'] ?? ''} vs ${data['opponent'] ?? 'Opponent'}'),
                subtitle: Text('${data['competition'] ?? ''} • ${data['venue'] ?? ''}\n${kickoff == null ? '' : '${kickoff.day}/${kickoff.month}/${kickoff.year} ${TimeOfDay.fromDateTime(kickoff).format(context)}'}'),
                isThreeLine: true,
                trailing: completed
                    ? Text('${data['homeScore']}–${data['awayScore']}', style: Theme.of(context).textTheme.titleLarge)
                    : IconButton(tooltip: 'Record result', onPressed: _busy ? null : () => _recordResult(match.id), icon: const Icon(Icons.edit_note)),
              ));
            }).toList());
          },
        ),
      ]),
    );
  }
}
