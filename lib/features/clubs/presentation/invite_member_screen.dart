import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/club_repository.dart';

class InviteMemberScreen extends StatefulWidget {
  const InviteMemberScreen({required this.clubId, super.key});

  final String clubId;

  @override
  State<InviteMemberScreen> createState() => _InviteMemberScreenState();
}

class _InviteMemberScreenState extends State<InviteMemberScreen> {
  final _email = TextEditingController();
  String _role = 'coach';
  bool _busy = false;
  String? _error;
  String? _invitationId;
  DateTime? _expiresAt;

  ClubRepository get _repository => ClubRepository(
        FirebaseFirestore.instance,
        FirebaseAuth.instance,
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      );

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _createInvitation() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _invitationId = null;
    });
    try {
      final result = await _repository.inviteMember(
        clubId: widget.clubId,
        email: email,
        role: _role,
      );
      if (!mounted) return;
      setState(() {
        _invitationId = result.invitationId;
        _expiresAt = result.expiresAt;
      });
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'permission-denied' => 'Only an authorized owner or administrator can invite this role.',
        'already-exists' => 'This email is already a member of the club.',
        'unauthenticated' => 'Your session has expired. Sign in again.',
        'failed-precondition' => 'Firebase App Check or project configuration is not ready.',
        _ => error.message ?? 'Could not create invitation.',
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not create invitation. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invite a member')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Invite to club', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Create a secure, single-use invitation for a verified email address. Invitations expire after 7 days.'),
              const SizedBox(height: 24),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Member email'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _role,
                decoration: const InputDecoration(labelText: 'Club role'),
                items: const [
                  DropdownMenuItem(value: 'coach', child: Text('Coach')),
                  DropdownMenuItem(value: 'editor', child: Text('Editor')),
                  DropdownMenuItem(value: 'admin', child: Text('Administrator')),
                ],
                onChanged: _busy ? null : (value) => setState(() => _role = value ?? 'coach'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _createInvitation,
                child: Text(_busy ? 'Creating…' : 'Create invitation'),
              ),
              if (_invitationId != null) ...[
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Invitation created'),
                        const SizedBox(height: 8),
                        SelectableText('Club ID: ${widget.clubId}\\nInvitation ID: ${_invitationId!}'),
                        const SizedBox(height: 8),
                        Text('Expires: ${_expiresAt!.toLocal()}'),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => Clipboard.setData(ClipboardData(text: '${widget.clubId}:${_invitationId!}')),
                          icon: const Icon(Icons.copy),
                          label: const Text('Copy invitation details'),
                        ),
                        const SizedBox(height: 8),
                        const Text('Email delivery and shareable invitation links will be connected in a later step. Share these invitation details only with the invited person through a trusted channel.'),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
