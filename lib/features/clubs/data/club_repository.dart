import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../domain/club.dart';

class ClubRepository {
  ClubRepository(this._firestore, this._auth, this._functions);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  Stream<List<Club>> watchMyClubs() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);

    return _firestore
        .collection('userMemberships')
        .doc(uid)
        .collection('clubs')
        .snapshots()
        .asyncMap((memberships) async {
      final clubs = <Club>[];
      for (final membership in memberships.docs) {
        if (membership.data()['status'] != 'active') continue;
        final snapshot = await _firestore
            .collection('clubs')
            .doc(membership.id)
            .get();
        if (snapshot.exists) {
          clubs.add(Club.fromMap(snapshot.id, snapshot.data()!));
        }
      }
      clubs.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return clubs;
    });
  }

  Stream<List<Map<String, dynamic>>> watchMembers(String clubId) {
    return _firestore.collection('clubs').doc(clubId).collection('members')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => <String, dynamic>{'uid': doc.id, ...doc.data()})
            .toList()
          ..sort((a, b) => (a['email'] as String? ?? '')
              .compareTo(b['email'] as String? ?? '')));
  }

  Stream<List<Map<String, dynamic>>> watchPendingInvitations(String clubId) {
    return _firestore.collection('clubs').doc(clubId).collection('invitations')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList());
  }

  Future<void> updateMemberRole({
    required String clubId,
    required String targetUid,
    required String role,
  }) async {
    await _functions.httpsCallable('updateClubMemberRole').call({
      'clubId': clubId, 'targetUid': targetUid, 'role': role,
    });
  }

  Future<void> deactivateMember({
    required String clubId,
    required String targetUid,
  }) async {
    await _functions.httpsCallable('deactivateClubMember').call({
      'clubId': clubId, 'targetUid': targetUid,
    });
  }

  Future<void> revokeInvitation({
    required String clubId,
    required String invitationId,
  }) async {
    await _functions.httpsCallable('revokeClubInvitation').call({
      'clubId': clubId, 'invitationId': invitationId,
    });
  }

  Future<ClubInvitationResult> inviteMember({
    required String clubId,
    required String email,
    required String role,
  }) async {
    final response = await _functions.httpsCallable('inviteClubMember').call<Map<String, dynamic>>({
      'clubId': clubId,
      'email': email.trim(),
      'role': role,
    });
    return ClubInvitationResult(
      invitationId: response.data['invitationId'] as String,
      expiresAt: DateTime.parse(response.data['expiresAt'] as String),
    );
  }

  Future<void> acceptInvitation({
    required String clubId,
    required String invitationId,
  }) async {
    await _functions.httpsCallable('acceptClubInvitation').call({
      'clubId': clubId,
      'invitationId': invitationId,
    });
  }

  Future<ClubCreationResult> createClub({
    required String name,
    required String slug,
  }) async {
    if (_auth.currentUser == null) {
      throw FirebaseAuthException(
        code: 'unauthenticated',
        message: 'Sign in before creating a club.',
      );
    }

    final user = _auth.currentUser!;
    await user.reload();
    if (_auth.currentUser?.emailVerified != true) {
      throw FirebaseAuthException(code: 'email-not-verified',
          message: 'Verify your email before creating a club.');
    }
    await _auth.currentUser!.getIdToken(true);
    final callable = _functions.httpsCallable('createClub');
    final response = await callable.call<Map<String, dynamic>>({
      'name': name.trim(),
      'slug': slug.trim(),
    });
    return ClubCreationResult(
      clubId: response.data['clubId'] as String,
      slug: response.data['slug'] as String,
    );
  }
}

class ClubCreationResult {
  const ClubCreationResult({required this.clubId, required this.slug});

  final String clubId;
  final String slug;
}

class ClubInvitationResult {
  const ClubInvitationResult({
    required this.invitationId,
    required this.expiresAt,
  });

  final String invitationId;
  final DateTime expiresAt;
}
