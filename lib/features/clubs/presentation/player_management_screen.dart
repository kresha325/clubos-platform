import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class PlayerManagementScreen extends StatefulWidget {
  const PlayerManagementScreen({required this.clubId, super.key});
  final String clubId;

  @override
  State<PlayerManagementScreen> createState() => _PlayerManagementScreenState();
}

class _PlayerManagementScreenState extends State<PlayerManagementScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _year = TextEditingController(text: DateTime.now().year.toString());
  final _position = TextEditingController();
  String? _teamId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _year.dispose();
    _position.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final year = int.tryParse(_year.text.trim());
    if (_first.text.trim().isEmpty || _last.text.trim().isEmpty ||
        _position.text.trim().isEmpty || year == null || _teamId == null) {
      setState(() => _error = 'Complete all fields and select a team.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('registerClubPlayer')
          .call({
            'clubId': widget.clubId,
            'firstName': _first.text.trim(),
            'lastName': _last.text.trim(),
            'birthYear': year,
            'position': _position.text.trim(),
            'teamId': _teamId,
          });
      if (mounted) {
        _first.clear();
        _last.clear();
        _position.clear();
        setState(() => _error = 'Player registered. Profile remains private until guardian consent and club approval.');
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _error = error.message ?? 'Could not register player.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    return Scaffold(
      appBar: AppBar(title: const Text('Player registration')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: club.collection('teams').where('status', isEqualTo: 'active').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Could not load active teams.');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final teams = snapshot.data!.docs;
              if (teams.isEmpty) return const Text('Create an active team before registering players.');
              if (_teamId == null || !teams.any((team) => team.id == _teamId)) {
                _teamId = teams.first.id;
              }
              return DropdownButtonFormField<String>(
                value: _teamId,
                decoration: const InputDecoration(labelText: 'Team', border: OutlineInputBorder()),
                items: teams.map((team) => DropdownMenuItem(
                  value: team.id,
                  child: Text('${team.data()['name'] ?? 'Team'} • ${team.data()['category'] ?? ''}'),
                )).toList(),
                onChanged: (value) => setState(() => _teamId = value),
              );
            },
          ),
          const SizedBox(height: 16),
          TextField(controller: _first, decoration: const InputDecoration(labelText: 'First name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _last, decoration: const InputDecoration(labelText: 'Last name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Birth year', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _position, decoration: const InputDecoration(labelText: 'Playing position', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          FilledButton(
            onPressed: _busy ? null : _register,
            child: Text(_busy ? 'Registering…' : 'Register player'),
          ),
          const SizedBox(height: 16),
          const Card(
            child: ListTile(
              leading: Icon(Icons.privacy_tip_outlined),
              title: Text('Youth privacy protection'),
              subtitle: Text('New player profiles are private by default. Public visibility is disabled until a verified guardian-consent workflow and club approval are completed.'),
            ),
          ),
          const Divider(height: 32),
          Text('Registered players', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: club.collection('players').orderBy('createdAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Could not load player records.');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              if (snapshot.data!.docs.isEmpty) return const Text('No players registered yet.');
              return Column(
                children: snapshot.data!.docs.map((doc) {
                  final player = doc.data();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                    title: Text('${player['firstName'] ?? ''} ${player['lastName'] ?? ''}'),
                    subtitle: Text('${player['teamCategory'] ?? ''} • ${player['position'] ?? ''} • Private profile'),
                    trailing: const Icon(Icons.lock_outline),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
