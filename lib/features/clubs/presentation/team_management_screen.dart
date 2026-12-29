import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({required this.clubId, super.key});
  final String clubId;

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen> {
  static const categories = ['U7', 'U9', 'U11', 'U13', 'U15', 'U17', 'U19', 'U21', 'Senior', 'Women'];
  final _name = TextEditingController();
  String _category = 'U13';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _createTeam() async {
    if (_name.text.trim().length < 2) {
      setState(() => _error = 'Enter a team name with at least 2 characters.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('createClubTeam')
          .call({'clubId': widget.clubId, 'name': _name.text.trim(), 'category': _category});
      _name.clear();
      if (mounted) Navigator.of(context).pop();
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _error = error.message ?? 'Could not create team.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(String teamId, String status) async {
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('updateClubTeamStatus')
          .call({'clubId': widget.clubId, 'teamId': teamId, 'status': status});
    } on FirebaseFunctionsException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Could not update team.')),
      );
    }
  }

  void _showCreateDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Create team'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Team name')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'Age category'),
                items: categories.map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                onChanged: (value) => setDialogState(() { if (value != null) _category = value; }),
              ),
              if (_error != null) Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: _busy ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(onPressed: _busy ? null : _createTeam, child: Text(_busy ? 'Saving…' : 'Create')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teams = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId)
        .collection('teams').orderBy('createdAt', descending: true);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teams & categories'),
        actions: [IconButton(onPressed: _showCreateDialog, icon: const Icon(Icons.add), tooltip: 'Create team')],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: teams.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Could not load teams. Check your club permissions.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('No teams created yet.'),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _showCreateDialog, icon: const Icon(Icons.add), label: const Text('Create first team')),
            ]),
          );
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final archived = data['status'] == 'archived';
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text(data['category'] as String? ?? '?')),
                  title: Text(data['name'] as String? ?? 'Unnamed team'),
                  subtitle: Text('${data['category'] ?? ''} • ${archived ? 'Archived' : 'Active'}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) => _setStatus(doc.id, value),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: archived ? 'active' : 'archived', child: Text(archived ? 'Reactivate' : 'Archive')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add team'),
      ),
    );
  }
}
