import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/club_repository.dart';

class AcceptClubInvitationScreen extends StatefulWidget {
  const AcceptClubInvitationScreen({super.key});

  @override
  State<AcceptClubInvitationScreen> createState() => _AcceptClubInvitationScreenState();
}

class _AcceptClubInvitationScreenState extends State<AcceptClubInvitationScreen> {
  final _clubId = TextEditingController();
  final _invitationId = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _clubId.dispose();
    _invitationId.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_clubId.text.trim().isEmpty || _invitationId.text.trim().isEmpty) {
      setState(() => _error = 'Enter both the club ID and invitation ID.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ClubRepository(
        FirebaseFirestore.instance,
        FirebaseAuth.instance,
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      );
      await repository.acceptInvitation(
        clubId: _clubId.text.trim(),
        invitationId: _invitationId.text.trim(),
      );
      if (mounted) context.go('/dashboard');
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'permission-denied' => 'This invitation is for a different email address.',
        'already-exists' => 'You are already a member of this club.',
        'not-found' => 'The invitation or club could not be found.',
        'failed-precondition' => 'The invitation has expired, was used, or your email is not verified.',
        'unauthenticated' => 'Sign in before accepting an invitation.',
        _ => error.message ?? 'Could not accept invitation.',
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not accept invitation. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Accept invitation')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Join a club', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Use the club ID and invitation ID shared by the club owner. Your signed-in, verified email must match the invitation.'),
              const SizedBox(height: 24),
              TextField(
                controller: _clubId,
                decoration: const InputDecoration(labelText: 'Club ID'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _invitationId,
                decoration: const InputDecoration(labelText: 'Invitation ID'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _accept,
                child: Text(_busy ? 'Accepting…' : 'Accept invitation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
