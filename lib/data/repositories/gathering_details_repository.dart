// import 'dart:convert';
// import 'package:flutter/services.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/gathering_model.dart';

// Remove the current user from a gathering in Firebase.
// The gathering itself remains available to other participants.
Future<void> leaveGathering(String gatheringId) async {
  final user = FirebaseAuth.instance.currentUser;

  if (user == null) {
    throw StateError('User is not signed in.');
  }

  await FirebaseFirestore.instance
      .collection('gatherings')
      .doc(gatheringId)
      .update({
    'participantIds': FieldValue.arrayRemove([user.uid]),
  });
}

// Load gatherings that the current user participates in.
Future<List<GatheringModel>> loadGatherings() async {
  final user = FirebaseAuth.instance.currentUser;

  if (user == null) {
    throw StateError('Sign in to Gather to see your gatherings.');
  }

  final snapshot = await FirebaseFirestore.instance
      .collection('gatherings')
      .where('participantIds', arrayContains: user.uid)
      .get();

  return snapshot.docs.map((doc) {
    return GatheringModel.fromJson({
      ...doc.data(),
      'id': doc.id,
    });
  }).toList();
}
