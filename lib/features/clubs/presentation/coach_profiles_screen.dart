import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class CoachProfilesScreen extends StatefulWidget {
  const CoachProfilesScreen({required this.clubId, super.key});
  final String clubId;
  @override
  State<CoachProfilesScreen> createState() => _CoachProfilesScreenState();
}

class _CoachProfilesScreenState extends State<CoachProfilesScreen> {
  final _bio = TextEditingController();
  final _qualification = TextEditingController();
  final _license = TextEditingController();
  String? _coachUid;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _bio.dispose();
    _qualification.dispose();
    _license.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_coachUid == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await FirebaseFunctions.instanceFor(region: 'europe-west1')
          .httpsCallable('saveClubCoachProfile').call({
        'clubId': widget.clubId,
        'coachUid': _coachUid,
        'bio': _bio.text.trim(),
        'qualification': _qualification.text.trim(),
        'license': _license.text.trim(),
      });
      if (mounted) setState(() => _message = 'Coach profile saved.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not save coach profile.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final club = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
    return Scaffold(
      appBar: AppBar(title: const Text('Coach profiles')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: club.collection('members').where('role', isEqualTo: 'coach').where('status', isEqualTo: 'active').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Could not load coach accounts.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final coaches = snapshot.data!.docs;
          if (coaches.isEmpty) return const Center(child: Text('No active coaches. Invite a member with the Coach role first.'));
          if (_coachUid == null || !coaches.any((coach) => coach.id == _coachUid)) _coachUid = coaches.first.id;
          return ListView(padding: const EdgeInsets.all(20), children: [
            DropdownButtonFormField<String>(
              value: _coachUid,
              decoration: const InputDecoration(labelText: 'Coach', border: OutlineInputBorder()),
              items: coaches.map((coach) => DropdownMenuItem(
                value: coach.id,
                child: Text(coach.data()['email'] as String? ?? coach.id),
              )).toList(),
              onChanged: (value) {
                setState(() { _coachUid = value; _message = null; });
                _loadProfile(value!);
              },
            ),
            const SizedBox(height: 16),
            if (_coachUid != null) StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: club.collection('coachProfiles').doc(_coachUid).snapshots(),
              builder: (context, profileSnapshot) {
                final profile = profileSnapshot.data?.data();
                if (profile != null && !_busy) {
                  _bio.text = profile['bio'] as String? ?? '';
                  _qualification.text = profile['qualification'] as String? ?? '';
                  _license.text = profile['license'] as String? ?? '';
                }
                return const SizedBox.shrink();
              },
            ),
            TextField(controller: _bio, maxLines: 4, decoration: const InputDecoration(labelText: 'Professional biography', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _qualification, decoration: const InputDecoration(labelText: 'Qualifications', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _license, decoration: const InputDecoration(labelText: 'Coaching license', border: OutlineInputBorder())),
            if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save coach profile')),
            const SizedBox(height: 12),
            const Text('Only club owners and administrators can edit professional coach profiles.'),
          ]);
        },
      ),
    );
  }

  Future<void> _loadProfile(String uid) async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('clubs')
          .doc(widget.clubId).collection('coachProfiles').doc(uid).get();
      if (!mounted || uid != _coachUid) return;
      final data = snapshot.data() ?? {};
      setState(() {
        _bio.text = data['bio'] as String? ?? '';
        _qualification.text = data['qualification'] as String? ?? '';
        _license.text = data['license'] as String? ?? '';
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not load this coach profile.');
    }
  }
}
