import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class SeasonManagementScreen extends StatefulWidget {
  const SeasonManagementScreen({required this.clubId, super.key});
  final String clubId;
  @override
  State<SeasonManagementScreen> createState() => _SeasonManagementScreenState();
}

class _SeasonManagementScreenState extends State<SeasonManagementScreen> {
  final _name = TextEditingController();
  DateTime _start = DateTime(DateTime.now().year, 1, 1);
  DateTime _end = DateTime(DateTime.now().year, 12, 31);
  String? _seasonId;
  bool _busy = false;
  String? _message;
  @override
  void dispose() { _name.dispose(); super.dispose(); }

  Future<void> _createSeason() async {
    if (_name.text.trim().isEmpty || !_end.isAfter(_start)) {
      setState(() => _message = 'Enter a season name and valid date range.'); return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('createClubSeason').call({
        'clubId': widget.clubId, 'name': _name.text.trim(),
        'startsAtMs': _start.millisecondsSinceEpoch, 'endsAtMs': _end.millisecondsSinceEpoch,
      });
      if (mounted) setState(() { _seasonId = result.data['seasonId'] as String; _name.clear(); _message = 'Season created.'; });
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not create season.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _closeSeason(String id) async {
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1').httpsCallable('closeClubSeason').call({'clubId': widget.clubId, 'seasonId': id});
      if (mounted) setState(() => _message = 'Season closed.');
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? 'Could not close season.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _pickDate({required bool start}) async {
    final current = start ? _start : _end;
    final picked = await showDatePicker(context: context, initialDate: current, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (picked != null && mounted) setState(() { if (start) { _start = picked; } else { _end = picked; } });
  }

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    return Scaffold(appBar: AppBar(title: const Text('Seasons & league table')), body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Create a season', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'Season name (e.g. 2026/27)', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      Wrap(spacing: 8, children: [
        OutlinedButton(onPressed: () => _pickDate(start: true), child: Text('Start: ${_start.day}/${_start.month}/${_start.year}')),
        OutlinedButton(onPressed: () => _pickDate(start: false), child: Text('End: ${_end.day}/${_end.month}/${_end.year}')),
      ]),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: _busy ? null : _createSeason, icon: const Icon(Icons.add), label: Text(_busy ? 'Please wait…' : 'Create season')),
      if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!)),
      const Divider(height: 32),
      Text('Seasons', style: Theme.of(context).textTheme.titleLarge),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: club.collection('seasons').orderBy('startsAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Could not load seasons.');
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final seasons = snapshot.data!.docs;
          if (seasons.isEmpty) return const Text('No seasons yet. Create a season to begin tracking league standings.');
          if (_seasonId == null || !seasons.any((s) => s.id == _seasonId)) _seasonId = seasons.first.id;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(value: _seasonId, decoration: const InputDecoration(labelText: 'Selected season', border: OutlineInputBorder()),
              items: seasons.map((s) => DropdownMenuItem(value: s.id, child: Text('${s.data()['name'] ?? 'Season'} • ${s.data()['status'] ?? ''}'))).toList(),
              onChanged: (v) => setState(() => _seasonId = v)),
            ...seasons.where((s) => s.data()['status'] == 'active').map((s) => Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _busy ? null : () => _closeSeason(s.id), icon: const Icon(Icons.lock_outline), label: Text('Close ${s.data()['name'] ?? 'season'}')))),
          ]);
        }),
      const Divider(height: 32),
      Text('League standings', style: Theme.of(context).textTheme.titleLarge),
      const Text('Points: win 3 • draw 1 • loss 0. Only completed matches assigned to the selected season are counted.'),
      const SizedBox(height: 10),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: club.collection('matches').where('status', isEqualTo: 'completed').snapshots(),
        builder: (context, snapshot) {
          if (_seasonId == null) return const Text('Select a season.');
          if (snapshot.hasError) return const Text('Could not calculate standings.');
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final rows = <String, Map<String, dynamic>>{};
          for (final doc in snapshot.data!.docs) {
            final m = doc.data();
            if (m['seasonId'] != _seasonId) continue;
            final teamId = m['teamId'] as String? ?? '';
            if (teamId.isEmpty) continue;
            final teamName = m['teamName'] as String? ?? m['teamCategory'] as String? ?? 'Team';
            final row = rows.putIfAbsent(teamId, () => {'team': teamName, 'played': 0, 'won': 0, 'drawn': 0, 'lost': 0, 'gf': 0, 'ga': 0, 'points': 0});
            final gf = (m['homeScore'] as num?)?.toInt() ?? 0;
            final ga = (m['awayScore'] as num?)?.toInt() ?? 0;
            row['played'] = (row['played'] as int) + 1;
            row['gf'] = (row['gf'] as int) + gf;
            row['ga'] = (row['ga'] as int) + ga;
            if (gf > ga) { row['won'] = (row['won'] as int) + 1; row['points'] = (row['points'] as int) + 3; }
            else if (gf == ga) { row['drawn'] = (row['drawn'] as int) + 1; row['points'] = (row['points'] as int) + 1; }
            else { row['lost'] = (row['lost'] as int) + 1; }
          }
          final entries = rows.entries.toList()..sort((a, b) {
            final p = (b.value['points'] as int).compareTo(a.value['points'] as int);
            if (p != 0) return p;
            final gd = ((b.value['gf'] as int) - (b.value['ga'] as int)).compareTo((a.value['gf'] as int) - (a.value['ga'] as int));
            if (gd != 0) return gd;
            return (b.value['gf'] as int).compareTo(a.value['gf'] as int);
          });
          if (entries.isEmpty) return const Text('No completed matches linked to this season yet.');
          return SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(columns: const [
            DataColumn(label: Text('#')), DataColumn(label: Text('Team')), DataColumn(label: Text('P')), DataColumn(label: Text('W')), DataColumn(label: Text('D')), DataColumn(label: Text('L')), DataColumn(label: Text('GF')), DataColumn(label: Text('GA')), DataColumn(label: Text('GD')), DataColumn(label: Text('Pts')),
          ], rows: [for (var i = 0; i < entries.length; i++)
            DataRow(cells: [
              DataCell(Text('${i + 1}')), DataCell(Text(entries[i].value['team'] as String)),
              DataCell(Text('${entries[i].value['played']}')), DataCell(Text('${entries[i].value['won']}')),
              DataCell(Text('${entries[i].value['drawn']}')), DataCell(Text('${entries[i].value['lost']}')),
              DataCell(Text('${entries[i].value['gf']}')), DataCell(Text('${entries[i].value['ga']}')),
              DataCell(Text('${(entries[i].value['gf'] as int) - (entries[i].value['ga'] as int)}')), DataCell(Text('${entries[i].value['points']}')),
            ])
          ]));
        }),
      const SizedBox(height: 16),
      const Text('Note: this first standings version ranks your club teams using their recorded matches. It does not yet model an external multi-club competition or head-to-head tie-break rules.'),
    ]));
  }
}