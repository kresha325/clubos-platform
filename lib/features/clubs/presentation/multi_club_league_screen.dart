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
  final _joinCode = TextEditingController();
  String? _joinTeamId;
  late Future<Map<String, dynamic>> _leagueFuture;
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
  void initState() {
    super.initState();
    _leagueFuture = _fetchLeagueWorkspace();
  }

  Future<Map<String, dynamic>> _fetchLeagueWorkspace() async {
    final result = await _functions.httpsCallable('getClubLeagueWorkspace').call({
      'clubId': widget.clubId,
      if (_leagueId != null) 'leagueId': _leagueId,
    });
    return Map<String, dynamic>.from(result.data as Map);
  }

  void _refreshLeagueWorkspace() {
    if (mounted) setState(() => _leagueFuture = _fetchLeagueWorkspace());
  }

  List<Map<String, dynamic>> _maps(dynamic raw) =>
      (raw as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)).toList();

  @override
  void dispose() { _name.dispose(); _category.dispose(); _season.dispose(); _joinCode.dispose(); super.dispose(); }

  Future<void> _joinLeague() async {
    final code = _joinCode.text.trim();
    final teamId = _joinTeamId;
    if (code.isEmpty || teamId == null) {
      setState(() => _message = 'Enter the league code and select your team.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('registerTeamForLeague').call({
        'clubId': widget.clubId, 'leagueId': code, 'teamId': teamId,
      });
      if (mounted) setState(() {
        _leagueId = code;
        _joinCode.clear();
        _message = 'Your team joined the league.';
      });
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not join league.');
    } finally {
      if (mounted) setState(() { _busy = false; _leagueFuture = _fetchLeagueWorkspace(); });
    }
  }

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
    finally { if (mounted) setState(() { _busy = false; _leagueFuture = _fetchLeagueWorkspace(); }); }
  }

  Future<void> _activateLeague() async {
    if (_leagueId == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('activateMultiClubLeague').call({'leagueId': _leagueId});
      if (mounted) setState(() => _message = 'League activated. Fixtures can now be scheduled.');
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not activate league.');
    } finally { if (mounted) setState(() { _busy = false; _leagueFuture = _fetchLeagueWorkspace(); }); }
  }

  Future<void> _registerTeam() async {
    if (_leagueId == null || _teamId == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await _functions.httpsCallable('registerTeamForLeague').call({'leagueId': _leagueId, 'clubId': widget.clubId, 'teamId': _teamId});
      if (mounted) setState(() => _message = 'Team registered in league.');
    } on FirebaseFunctionsException catch (e) { if (mounted) setState(() => _message = e.message ?? 'Could not register team.'); }
    finally { if (mounted) setState(() { _busy = false; _leagueFuture = _fetchLeagueWorkspace(); }); }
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
    finally { if (mounted) setState(() { _busy = false; _leagueFuture = _fetchLeagueWorkspace(); }); }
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
    finally { if (mounted) setState(() { _busy = false; _leagueFuture = _fetchLeagueWorkspace(); }); }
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
      Text('Join a league', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      TextField(controller: _joinCode, decoration: const InputDecoration(labelText: 'League code from organizer', border: OutlineInputBorder())),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: club.collection('teams').where('status', isEqualTo: 'active').snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return const Text('Could not load club teams.');
          if (!snap.hasData) return const LinearProgressIndicator();
          final activeTeams = snap.data!.docs;
          if (activeTeams.isEmpty) return const Text('Create an active team to join another league.');
          if (!activeTeams.any((t) => t.id == _joinTeamId)) _joinTeamId = activeTeams.first.id;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DropdownButtonFormField<String>(value: _joinTeamId, decoration: const InputDecoration(labelText: 'Your team'),
              items: activeTeams.map((t) => DropdownMenuItem(value: t.id, child: Text('${t.data()['name'] ?? 'Team'} • ${t.data()['category'] ?? ''}'))).toList(),
              onChanged: (v) => setState(() => _joinTeamId = v)),
            const SizedBox(height: 8),
            FilledButton.tonal(onPressed: _busy ? null : _joinLeague, child: const Text('Join league')),
          ]);
        },
      ),
      const Divider(height: 30),
      Row(children: [
        Expanded(child: Text('Your club leagues', style: Theme.of(context).textTheme.titleLarge)),
        IconButton(tooltip: 'Refresh leagues', onPressed: _busy ? null : _refreshLeagueWorkspace, icon: const Icon(Icons.refresh)),
      ]),
      FutureBuilder<Map<String, dynamic>>(future: _leagueFuture, builder: (context, leagueSnap) {
        if (leagueSnap.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
        if (leagueSnap.hasError) return const Text('Could not load leagues. Use Refresh to try again.');
        if (!leagueSnap.hasData) return const LinearProgressIndicator();
        final workspace = leagueSnap.data!;
        final leagues = _maps(workspace['leagues']);
        final fixtures = _maps(workspace['fixtures']);
        if (leagues.isEmpty) return const Text('No leagues yet. Create one above or enter a league code.');
        _leagueId = workspace['selectedLeagueId'] as String?;
        final data = leagues.firstWhere((l) => l['id'] == _leagueId, orElse: () => leagues.first);
        final teams = _maps(data['participatingTeams']);
        final keys = teams.map((t) => '${t['clubId']}:${t['teamId']}').toSet();
        if (!keys.contains(_homeTeamKey)) _homeTeamKey = null;
        if (!keys.contains(_awayTeamKey)) _awayTeamKey = null;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DropdownButtonFormField<String>(value: _leagueId, decoration: const InputDecoration(labelText: 'Selected league', border: OutlineInputBorder()), items: leagues.map((l) => DropdownMenuItem(value: l['id'] as String, child: Text('${l['name'] ?? 'League'} • ${l['season'] ?? ''}'))).toList(), onChanged: (v) { setState(() { _leagueId = v; _teamId = null; _homeTeamKey = null; _awayTeamKey = null; _leagueFuture = _fetchLeagueWorkspace(); }); }),
          if (data['organizerClubId'] == widget.clubId && data['status'] == 'registration')
            Padding(padding: const EdgeInsets.only(top: 8), child: SelectableText('Share league code: $_leagueId')),
          if (workspace['truncated'] == true) const Text('Some league records exceed the view limit. Standings may be incomplete.'),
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
          Builder(builder: (context) {
            if (fixtures.isEmpty) return const Text('No fixtures scheduled.');
            return Column(children: fixtures.map((d) {
              final done = d['status'] == 'completed';
              final score = done ? '${d['homeScore']} – ${d['awayScore']}' : 'Scheduled';
              final kickoff = d['kickoffMs'] is num ? DateTime.fromMillisecondsSinceEpoch((d['kickoffMs'] as num).toInt()).toLocal().toString().substring(0,16) : '';
              return ListTile(title: Text('${d['homeTeamName']} vs ${d['awayTeamName']}'), subtitle: Text('$kickoff • $score'), trailing: done || (d['homeClubId'] != widget.clubId && d['awayClubId'] != widget.clubId) ? null : TextButton(onPressed: _busy ? null : () => _recordResult(d['id'] as String), child: const Text('Result')));
            }).toList());
          }),
          const Divider(height: 28), Text('League table', style: Theme.of(context).textTheme.titleMedium),
          Builder(builder: (context) {
            if (workspace['truncated'] == true) return const Text('Standings require the complete fixture list.');
            final table = <String, Map<String, dynamic>>{};
            for (final d in fixtures.where((f) => f['status'] == 'completed' && f['homeScore'] is num && f['awayScore'] is num)) {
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