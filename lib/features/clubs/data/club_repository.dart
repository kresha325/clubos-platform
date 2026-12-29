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
