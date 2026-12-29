import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/club.dart';

class ClubRepository {
  ClubRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Stream<List<Club>> watchMyClubs() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);

    // Maintained by trusted Cloud Functions:
    // userMemberships/{uid}/clubs/{clubId}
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
      return clubs;
    });
  }
}
