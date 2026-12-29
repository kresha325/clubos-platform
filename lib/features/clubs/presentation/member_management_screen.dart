import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/club_repository.dart';

class MemberManagementScreen extends StatefulWidget {
  const MemberManagementScreen({required this.clubId, super.key});
  final String clubId;

  @override
  State<MemberManagementScreen> createState() => _MemberManagementScreenState();
}

class _MemberManagementScreenState extends State<MemberManagementScreen> {
  late final ClubRepository _repository;
  String? _busyKey;
  String? _message;

  @override
  void initState() {
    super.initState();
    _repository = ClubRepository(
      FirebaseFirestore.instance,
      FirebaseAuth.instance,
      FirebaseFunctions.instanceFor(region: 'europe-west1'),
    );
  }

  Future<void> _run(String key, Future<void> Function() action) async {
    setState(() {
      _busyKey = key;
      _message = null;
    });
    try {
      await action();
      if (mounted) setState(() => _message = 'Change saved.');
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Permission denied or request failed.');
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not complete the operation.');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Members & permissions')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Active and inactive members', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _repository.watchMembers(widget.clubId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Unable to load members. Check your access.');
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final members = snapshot.data!;
              if (members.isEmpty) return const Text('No members found.');
              return Column(
                children: members.map((member) {
                  final uid = member['uid'] as String;
                  final role = member['role'] as String? ?? 'coach';
                  final status = member['status'] as String? ?? 'inactive';
                  final isOwner = role == 'owner';
                  final isSelf = uid == currentUid;
                  final busy = _busyKey == uid;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member['email'] as String? ?? uid,
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text('Status: $status'),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: role,
                                  decoration: const InputDecoration(labelText: 'Role'),
                                  items: const [
                                    DropdownMenuItem(value: 'owner', child: Text('Owner')),
                                    DropdownMenuItem(value: 'admin', child: Text('Administrator')),
                                    DropdownMenuItem(value: 'editor', child: Text('Editor')),
                                    DropdownMenuItem(value: 'coach', child: Text('Coach')),
                                  ],
                                  onChanged: isOwner || isSelf || status != 'active' || busy
                                      ? null
                                      : (next) {
                                          if (next == null || next == role) return;
                                          _run(uid, () => _repository.updateMemberRole(
                                            clubId: widget.clubId, targetUid: uid, role: next));
                                        },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Deactivate member',
                                onPressed: isOwner || isSelf || status != 'active' || busy
                                    ? null
                                    : () async {
                                        if (await _confirm('Deactivate member?', 'This member will lose access to this club.')) {
                                          _run(uid, () => _repository.deactivateMember(
                                            clubId: widget.clubId, targetUid: uid));
                                        }
                                      },
                                icon: const Icon(Icons.person_off_outlined),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          if (_message != null) Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_message!),
          ),
          const SizedBox(height: 24),
          Text('Pending invitations', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _repository.watchPendingInvitations(widget.clubId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Unable to load invitations.');
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final invitations = snapshot.data!;
              if (invitations.isEmpty) return const Text('No pending invitations.');
              return Column(
                children: invitations.map((invite) {
                  final id = invite['id'] as String;
                  return Card(
                    child: ListTile(
                      title: Text(invite['email'] as String? ?? 'Unknown email'),
                      subtitle: Text('Role: ${invite['role']}'),
                      trailing: IconButton(
                        tooltip: 'Revoke invitation',
                        onPressed: _busyKey == id ? null : () async {
                          if (await _confirm('Revoke invitation?', 'The invited person will no longer be able to join.')) {
                            _run(id, () => _repository.revokeInvitation(
                              clubId: widget.clubId, invitationId: id));
                          }
                        },
                        icon: const Icon(Icons.cancel_outlined),
                      ),
                    ),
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
