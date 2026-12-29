import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class TrainingScheduleScreen extends StatefulWidget {
  const TrainingScheduleScreen({required this.clubId, super.key});
  final String clubId;

  @override
  State<TrainingScheduleScreen> createState() => _TrainingScheduleScreenState();
}

class _TrainingScheduleScreenState extends State<TrainingScheduleScreen> {
  final _title = TextEditingController(text: 'Training');
  final _location = TextEditingController();
  String? _teamId;
  String? _coachUid;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _start = const TimeOfDay(hour: 17, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 18, minute: 30);
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _createSession() async {
    if (_teamId == null || _location.text.trim().isEmpty || _title.text.trim().isEmpty) {
      setState(() => _message = 'Choose a team and enter title and location.');
      return;
    }
    final start = DateTime(_date.year, _date.month, _date.day, _start.hour, _start.minute);
    final end = DateTime(_date.year, _date.month, _date.day, _end.hour, _end.minute);
    if (!end.isAfter(start)) {
      setState(() => _message = 'End time must be later than start time.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('createTrainingSession').call({
        'clubId': widget.clubId,
        'teamId': _teamId,
        'title': _title.text.trim(),
        'location': _location.text.trim(),
        'startsAtMs': start.millisecondsSinceEpoch,
        'endsAtMs': end.millisecondsSinceEpoch,
      });
      if (mounted) setState(() => _message = 'Training session scheduled.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not schedule training.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _assignCoach() async {
    if (_teamId == null || _coachUid == null) {
      setState(() => _message = 'Choose a team and a coach.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('assignClubCoachToTeam').call({
        'clubId': widget.clubId, 'teamId': _teamId, 'coachUid': _coachUid,
      });
      if (mounted) setState(() => _message = 'Coach assigned to team.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not assign coach.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseDate() async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (chosen != null && mounted) setState(() => _date = chosen);
  }

  Future<void> _chooseTime({required bool start}) async {
    final chosen = await showTimePicker(context: context, initialTime: start ? _start : _end);
    if (chosen != null && mounted) setState(() { if (start) { _start = chosen; } else { _end = chosen; } });
  }

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    final teamsStream = club.collection('teams').where('status', isEqualTo: 'active').snapshots();
    final coachesStream = club.collection('members').where('role', isEqualTo: 'coach').where('status', isEqualTo: 'active').snapshots();
    return Scaffold(
      appBar: AppBar(title: const Text('Coaches & training')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Team and coach assignment', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: teamsStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final teams = snapshot.data!.docs;
              if (teams.isEmpty) return const Text('Create a team before assigning coaches or scheduling training.');
              if (_teamId == null || !teams.any((e) => e.id == _teamId)) _teamId = teams.first.id;
              return DropdownButtonFormField<String>(
                value: _teamId,
                decoration: const InputDecoration(labelText: 'Team', border: OutlineInputBorder()),
                items: teams.map((e) => DropdownMenuItem(value: e.id, child: Text('${e.data()['name'] ?? 'Team'} • ${e.data()['category'] ?? ''}'))).toList(),
                onChanged: (v) => setState(() => _teamId = v),
              );
            },
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: coachesStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final coaches = snapshot.data!.docs;
              if (coaches.isEmpty) return const Text('No active coach accounts. Invite a user with the Coach role first.');
              if (_coachUid == null || !coaches.any((e) => e.id == _coachUid)) _coachUid = coaches.first.id;
              return DropdownButtonFormField<String>(
                value: _coachUid,
                decoration: const InputDecoration(labelText: 'Coach', border: OutlineInputBorder()),
                items: coaches.map((e) => DropdownMenuItem(value: e.id, child: Text(e.data()['email'] as String? ?? e.id))).toList(),
                onChanged: (v) => setState(() => _coachUid = v),
              );
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _busy ? null : _assignCoach, icon: const Icon(Icons.person_add_alt), label: const Text('Assign coach to selected team')),
          const Divider(height: 36),
          Text('Schedule training', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Session title', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _location, decoration: const InputDecoration(labelText: 'Training location / field', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(onPressed: _chooseDate, icon: const Icon(Icons.calendar_month), label: Text('${_date.day}/${_date.month}/${_date.year}')),
            OutlinedButton.icon(onPressed: () => _chooseTime(start: true), icon: const Icon(Icons.schedule), label: Text('Start ${_start.format(context)}')),
            OutlinedButton.icon(onPressed: () => _chooseTime(start: false), icon: const Icon(Icons.schedule_outlined), label: Text('End ${_end.format(context)}')),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _busy ? null : _createSession, icon: const Icon(Icons.add_task), label: Text(_busy ? 'Please wait…' : 'Schedule training')),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!)),
          const Divider(height: 36),
          Text('Upcoming sessions', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: club.collection('trainingSessions').orderBy('startsAt').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Could not load training schedule.');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final sessions = snapshot.data!.docs.where((doc) {
                final date = doc.data()['startsAt'];
                return date is Timestamp && date.toDate().isAfter(DateTime.now().subtract(const Duration(hours: 2)));
              }).toList();
              if (sessions.isEmpty) return const Text('No upcoming training sessions.');
              return Column(children: sessions.map((doc) {
                final data = doc.data();
                final start = (data['startsAt'] as Timestamp).toDate().toLocal();
                final end = (data['endsAt'] as Timestamp).toDate().toLocal();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(child: Icon(Icons.sports_soccer)),
                  title: Text(data['title'] as String? ?? 'Training'),
                  subtitle: Text('${data['teamCategory'] ?? ''} • ${data['location'] ?? ''}\n${start.day}/${start.month}/${start.year} • ${TimeOfDay.fromDateTime(start).format(context)}–${TimeOfDay.fromDateTime(end).format(context)}'),
                  isThreeLine: true,
                );
              }).toList());
            },
          ),
        ],
      ),
    );
  }
}
