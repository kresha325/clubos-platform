import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class MultiClubLeagueScreen extends StatefulWidget {
  const MultiClubLeagueScreen({required this.clubId, super.key});
  final String clubId;
  @override
  State<MultiClubLeagueScreen> createState() => _MultiClubLeagueScreenState();
}

class _MultiClubLeagueScreenState extends State<MultiClubLeagueScreen> {
  final _name = TextEditingController();
  final _category = TextEditingController(text: 'U13');
  final _season = TextEditingController(text: '2026/27');
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now().add(const Duration(days: 180));
  String? _leagueId;
  String? _teamId;
  String? _homeTeamKey;
  String? _awayTeamKey;
  DateTime _kickoff = DateTime.now().add(const Duration(days: 7));
  bool _busy = false;
  String? _message;
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');
  @override
  void dispose() { _name.dispose(); _category.dispose(); _season.dispose(); super.dispose(); }

  Future<void> _createLeague() async {
    if (_name.text.trim().isEmpty || !_end.isAfter(_start)) { setState(() => _message = 'Enter league name and valid dates.'); return; }
    setState(() { _busy = true; _message = null; });
    try {
      final result = await _functions.httpsCallable('createMultiClubLeague').call({
        'clubId': widget.clubId, 'name': _name.text.trim(), 'category': _category.text.trim(),
        'season': _season.text.trim(), 'startsAtMs': _start.millisecondsSinceEpoch, 'endsAtMs': _end.millisecondsSinceEpoch,
      });
      if (mounted) setState(() { _leagueId = result.data['leagueId'] as String; _message = 'League created. Register teams from participating clubs.'; });
    } on FirebaseFunctionsException catch (e) { if (mounted) setState(() => _message = e.message ?? 'Could not create league.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _activateLeague() async {
    if (_leagueId == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('activateMultiClubLeague').call({'leagueId': _leagueId});
      if (mounted) setState(() => _message = 'League activated. Fixtures can now be scheduled.');
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not activate league.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _registerTeam() async {
    if (_leagueId == null || _teamId == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('registerTeamForLeague').call({'leagueId': _leagueId, 'clubId': widget.clubId, 'teamId': _teamId});
      if (mounted) setState(() => _message = 'Team registered in league.');
    } on FirebaseFunctionsException catch (e) { if (mounted) setState(() => _message = e.message ?? 'Could not register team.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _scheduleFixture(List<Map<String, dynamic>> teams) async {
    if (_leagueId == null || _homeTeamKey == null || _awayTeamKey == null || _homeTeamKey == _awayTeamKey) {
      setState(() => _message = 'Choose two different registered teams.'); return;
    }
    final home = teams.firstWhere((t) => '${t['clubId']}:${t['teamId']}' == _homeTeamKey);
    final away = teams.firstWhere((t) => '${t['clubId']}:${t['teamId']}' == _awayTeamKey);
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('createLeagueFixture').call({
        'leagueId': _leagueId, 'homeClubId': home['clubId'], 'homeTeamId': home['teamId'],
        'awayClubId': away['clubId'], 'awayTeamId': away['teamId'], 'kickoffMs': _kickoff.millisecondsSinceEpoch,
      });
      if (mounted) setState(() => _message = 'League fixture scheduled.');
    } on FirebaseFunctionsException catch (e) { if (mounted) setState(() => _message = e.message ?? 'Could not schedule fixture.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _recordResult(String fixtureId) async {
    final home = TextEditingController(); final away = TextEditingController();
    final values = await showDialog<List<int>>(context: context, builder: (context) => AlertDialog(
      title: const Text('League match result'),
      content: Row(children: [Expanded(child: TextField(controller: home, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Home'))), const SizedBox(width: 12), Expanded(child: TextField(controller: away, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Away')))]),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () {
        final h = int.tryParse(home.text); final a = int.tryParse(away.text);
        if (h != null && a != null && h >= 0 && a >= 0 && h <= 99 && a <= 99) Navigator.pop(context, [h, a]);
      }, child: const Text('Save'))],
    ));
    home.dispose(); away.dispose(); if (values == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('recordLeagueFixtureResult').call({'leagueId': _leagueId, 'fixtureId': fixtureId, 'homeScore': values[0], 'awayScore': values[1]});
      if (mounted) setState(() => _message = 'League result saved.');
    } on FirebaseFunctionsException catch (e) { if (mounted) setState(() => _message = e.message ?? 'Could not save result.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final club = db.collection('clubs').doc(widget.clubId);
    return Scaffold(appBar: AppBar(title: const Text('Multi-club leagues')), body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Create a league', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'League name', border: OutlineInputBorder())),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [SizedBox(width: 110, child: TextField(controller: _category, decoration: const InputDecoration(labelText: 'Category'))), SizedBox(width: 130, child: TextField(controller: _season, decoration: const InputDecoration(labelText: 'Season')))]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [OutlinedButton(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _start, firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null && mounted) setState(() => _start = d); }, child: Text('From ${_start.day}/${_start.month}/${_start.year}')), OutlinedButton(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _end, firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null && mounted) setState(() => _end = d); }, child: Text('To ${_end.day}/${_end.month}/${_end.year}'))]),
      FilledButton(onPressed: _busy ? null : _createLeague, child: Text(_busy ? 'Please wait…' : 'Create league')),
      if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_message!)),
      const Divider(height: 30),
      Text('Your club leagues', style: Theme.of(context).textTheme.titleLarge),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: db.collection('leagues').where('participatingClubIds', arrayContains: widget.clubId).snapshots(), builder: (context, leagueSnap) {
        if (leagueSnap.hasError) return const Text('Could not load leagues.');
        if (!leagueSnap.hasData) return const LinearProgressIndicator();
        final leagues = leagueSnap.data!.docs;
        if (leagues.isEmpty) return const Text('No leagues yet. Create one above or ask another league organizer to register your team.');
        if (_leagueId == null || !leagues.any((l) => l.id == _leagueId)) _leagueId = leagues.first.id;
        final league = leagues.firstWhere((l) => l.id == _leagueId);
        final data = league.data();
        final teams = (data['participatingTeams'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DropdownButtonFormField<String>(value: _leagueId, decoration: const InputDecoration(labelText: 'Selected league', border: OutlineInputBorder()), items: leagues.map((l) => DropdownMenuItem(value: l.id, child: Text('${l.data()['name'] ?? 'League'} • ${l.data()['season'] ?? ''}'))).toList(), onChanged: (v) => setState(() => _leagueId = v)),
          const SizedBox(height: 12),
          Text('${data['name']} • ${data['category']} • ${data['status']}'),
          Text('Registered teams: ${teams.length}'),
          if (data['organizerClubId'] == widget.clubId && data['status'] == 'registration')
            Align(alignment: Alignment.centerRight, child: FilledButton.tonal(onPressed: _busy || teams.length < 2 ? null : _activateLeague, child: const Text('Activate league'))),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: club.collection('teams').where('status', isEqualTo: 'active').snapshots(), builder: (context, teamSnap) {
            if (!teamSnap.hasData) return const LinearProgressIndicator();
            final eligible = teamSnap.data!.docs.where((t) => t.data()['category'] == data['category']).toList();
            if (eligible.isEmpty) return const Text('No active club team matches this league category.');
            if (_teamId == null || !eligible.any((t) => t.id == _teamId)) _teamId = eligible.first.id;
            return Row(children: [Expanded(child: DropdownButtonFormField<String>(value: _teamId, decoration: const InputDecoration(labelText: 'Register your team'), items: eligible.map((t) => DropdownMenuItem(value: t.id, child: Text(t.data()['name'] as String? ?? 'Team'))).toList(), onChanged: (v) => setState(() => _teamId = v))), const SizedBox(width: 8), IconButton(onPressed: _busy ? null : _registerTeam, icon: const Icon(Icons.add_circle_outline))]);
          }),
          if (teams.length >= 2 && data['organizerClubId'] == widget.clubId) ...[
            const SizedBox(height: 16), Text('Schedule league fixture', style: Theme.of(context).textTheme.titleMedium),
            DropdownButtonFormField<String>(value: _homeTeamKey, decoration: const InputDecoration(labelText: 'Home team'), items: teams.map((t) { final key = '${t['clubId']}:${t['teamId']}'; return DropdownMenuItem(value: key, child: Text('${t['teamName']} • ${t['clubName']}')); }).toList(), onChanged: (v) => setState(() => _homeTeamKey = v)),
            DropdownButtonFormField<String>(value: _awayTeamKey, decoration: const InputDecoration(labelText: 'Away team'), items: teams.map((t) { final key = '${t['clubId']}:${t['teamId']}'; return DropdownMenuItem(value: key, child: Text('${t['teamName']} • ${t['clubName']}')); }).toList(), onChanged: (v) => setState(() => _awayTeamKey = v)),
            OutlinedButton(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _kickoff, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730))); if (d != null && mounted) setState(() => _kickoff = d); }, child: Text('Fixture date: ${_kickoff.day}/${_kickoff.month}/${_kickoff.year}')),
            FilledButton(onPressed: _busy ? null : () => _scheduleFixture(teams), child: const Text('Schedule fixture')),
          ],
          const Divider(height: 28), Text('Fixtures', style: Theme.of(context).textTheme.titleMedium),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: db.collection('leagues').doc(_leagueId).collection('fixtures').orderBy('kickoff').snapshots(), builder: (context, fixtureSnap) {
            if (fixtureSnap.hasError) return const Text('Could not load fixtures.');
            if (!fixtureSnap.hasData) return const LinearProgressIndicator();
            final fixtures = fixtureSnap.data!.docs;
            if (fixtures.isEmpty) return const Text('No fixtures scheduled.');
            return Column(children: fixtures.map((f) { final d = f.data(); final done = d['status'] == 'completed'; final score = done ? '${d['homeScore']} – ${d['awayScore']}' : 'Scheduled'; return ListTile(title: Text('${d['homeTeamName']} vs ${d['awayTeamName']}'), subtitle: Text('${d['kickoff'] is Timestamp ? (d['kickoff'] as Timestamp).toDate().toLocal().toString().substring(0, 16) : ''} • $score'), trailing: done ? null : TextButton(onPressed: _busy ? null : () => _recordResult(f.id), child: const Text('Result'))); }).toList());
          }),
          const Divider(height: 28), Text('League table', style: Theme.of(context).textTheme.titleMedium),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: db.collection('leagues').doc(_leagueId).collection('fixtures').where('status', isEqualTo: 'completed').snapshots(), builder: (context, resultSnap) {
            if (resultSnap.hasError) return const Text('Could not calculate league table.');
            if (!resultSnap.hasData) return const LinearProgressIndicator();
            final table = <String, Map<String, dynamic>>{};
            for (final f in resultSnap.data!.docs) { final d = f.data();
              for (final side in ['home', 'away']) { final key = '${d[side + 'ClubId']}:${d[side + 'TeamId']}'; final name = d[side + 'TeamName'] as String? ?? 'Team'; table.putIfAbsent(key, () => {'name': name, 'p': 0, 'w': 0, 'd': 0, 'l': 0, 'gf': 0, 'ga': 0, 'pts': 0}); }
              final h = (d['homeScore'] as num).toInt(); final a = (d['awayScore'] as num).toInt();
              final hk = '${d['homeClubId']}:${d['homeTeamId']}'; final ak = '${d['awayClubId']}:${d['awayTeamId']}';
              final hr = table[hk]!; final ar = table[ak]!;
              hr['p'] = hr['p'] + 1; ar['p'] = ar['p'] + 1; hr['gf'] = hr['gf'] + h; hr['ga'] = hr['ga'] + a; ar['gf'] = ar['gf'] + a; ar['ga'] = ar['ga'] + h;
              if (h > a) { hr['w']++; hr['pts'] += 3; ar['l']++; } else if (h < a) { ar['w']++; ar['pts'] += 3; hr['l']++; } else { hr['d']++; ar['d']++; hr['pts']++; ar['pts']++; }
            }
            final sorted = table.values.toList()..sort((a,b) { final p = (b['pts'] as int).compareTo(a['pts'] as int); if (p != 0) return p; return ((b['gf'] as int)-(b['ga'] as int)).compareTo((a['gf'] as int)-(a['ga'] as int)); });
            if (sorted.isEmpty) return const Text('Standings appear after the first completed fixture.');
            return SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(columns: const [DataColumn(label: Text('#')), DataColumn(label: Text('Team')), DataColumn(label: Text('P')), DataColumn(label: Text('W')), DataColumn(label: Text('D')), DataColumn(label: Text('L')), DataColumn(label: Text('GF')), DataColumn(label: Text('GA')), DataColumn(label: Text('Pts'))], rows: [for (var i=0; i<sorted.length; i++) DataRow(cells: [DataCell(Text('${i+1}')), DataCell(Text(sorted[i]['name'] as String)), DataCell(Text('${sorted[i]['p']}')), DataCell(Text('${sorted[i]['w']}')), DataCell(Text('${sorted[i]['d']}')), DataCell(Text('${sorted[i]['l']}')), DataCell(Text('${sorted[i]['gf']}')), DataCell(Text('${sorted[i]['ga']}')), DataCell(Text('${sorted[i]['pts']}'))])]));
          }),
        ]);
      }),
    ]));
  }
}