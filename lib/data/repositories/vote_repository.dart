import 'date_voting_result.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/vote_model.dart';

class VoteRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  VoteRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // Save or replace the user's vote.
  Future<void> saveVote({
    required String gatheringId,
    required String userId,
    required String targetId,
    required String targetType,
  }) async {
    // Place voting allows multiple selections, so each selected place needs
    // its own document. Date voting still has one vote per user.
    final voteId = targetType == 'place'
        ? '${gatheringId}_${userId}_${targetType}_$targetId'
        : '${gatheringId}_${userId}_$targetType';

    final vote = Vote(
      id: voteId,
      gatheringId: gatheringId,
      userId: userId,
      targetId: targetId,
      targetType: targetType,
    );

    await _firestore.runTransaction((transaction) async {
      await _checkVotingAccess(
        transaction,
        gatheringId,
        userId,
        targetType,
      );

      // Remove any older target-specific vote documents left by previous
      // versions of the app, so legacy data cannot count as extra votes.

      transaction.set(
        _firestore.collection('votes').doc(voteId),
        {
          'id': vote.id,
          'gatheringId': vote.gatheringId,
          'userId': vote.userId,
          'targetId': vote.targetId,
          'targetType': vote.targetType,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });
  }

  // Get all votes for a gathering.
  Future<List<Vote>> getVotes(
    String gatheringId, {
    String? targetType,
  }) async {
    Query<Map<String, dynamic>> query = _firestore
        .collection('votes')
        .where('gatheringId', isEqualTo: gatheringId);

    if (targetType != null) {
      query = query.where(
        'targetType',
        isEqualTo: targetType,
      );
    }

    final snapshot = await query.get();

    return snapshot.docs.map((doc) {
      final data = doc.data();

      return Vote(
        id: data['id']?.toString() ?? doc.id,
        gatheringId: data['gatheringId']?.toString() ?? '',
        userId: data['userId']?.toString() ?? '',
        targetId: data['targetId']?.toString() ?? '',
        targetType: data['targetType']?.toString() ?? '',
      );
    }).toList();
  }

  // Watch votes in real time.
  Stream<List<Vote>> watchVotes(
    String gatheringId, {
    required String targetType,
  }) {
    return _firestore
        .collection('votes')
        .where('gatheringId', isEqualTo: gatheringId)
        .where('targetType', isEqualTo: targetType)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();

            return Vote(
              id: doc.id,
              gatheringId: data['gatheringId'] as String,
              userId: data['userId'] as String,
              targetId: data['targetId'] as String,
              targetType: data['targetType'] as String,
            );
          }).toList();
        });
  }

  // Delete the user's vote.
  Future<void> deleteVote({
    required String gatheringId,
    required String userId,
    String? targetId,
    required String targetType,
  }) async {
    final voteId = targetType == 'place' && targetId != null
        ? '${gatheringId}_${userId}_${targetType}_$targetId'
        : '${gatheringId}_${userId}_$targetType';


    await _firestore.runTransaction((transaction) async {
      await _checkVotingAccess(
        transaction,
        gatheringId,
        userId,
        targetType,
      );

      transaction.delete(
        _firestore.collection('votes').doc(voteId),
      );
    });
  }

  // Verify voting permissions and gathering status.
  Future<void> _checkVotingAccess(
    Transaction transaction,
    String gatheringId,
    String userId,
    String targetType,
  ) async {
    if (_auth.currentUser?.uid != userId) {
      throw StateError('You can only update your own vote.');
    }

    final document = await transaction.get(
      _firestore.collection('gatherings').doc(gatheringId),
    );

    final data = document.data();

    if (data == null) {
      throw StateError('Gathering not found.');
    }

    final members =
        List<String>.from(data['participantIds'] ?? []);

    if (!members.contains(userId)) {
      throw StateError(
        'You are no longer participating in this gathering.',
      );
    }

    if (targetType == 'datetime' &&
        data['votingEnded'] == true) {
      throw StateError('Date voting has ended.');
    }

    if (targetType == 'place' &&
        data['status'] == 'confirmed') {
      throw StateError('Place voting has ended.');
    }

    if (targetType == 'place' &&
        data['votingEnded'] != true) {
      throw StateError(
        'Place voting starts after date voting ends.',
      );
    }
  }

  // End place voting and notify participants.
  Future<void> endPlaceVoting(
    String gatheringId, {
    String? tieChoiceId,
  }) async {
    final organizerId = _auth.currentUser?.uid;

    if (organizerId == null) {
      throw StateError('Please sign in first.');
    }

    final ref = _firestore
        .collection('gatherings')
        .doc(gatheringId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();

      if (data == null ||
          data['creatorId'] != organizerId) {
        throw StateError(
          'Only the inviter can end place voting.',
        );
      }

      // Prevent ending voting twice.
      if (data['status'] == 'confirmed') {
        return;
      }

      // Date voting must be completed first.
      if (data['votingEnded'] != true ||
          data['selectedDate'] == null ||
          ![
            'Morning',
            'Afternoon',
            'Evening',
          ].contains(data['selectedTimePeriod'])) {
        throw StateError(
          'Date and time must be finalized first.',
        );
      }

      final counts = <String, int>{};
      final names = <String, String>{};

      String? inviterVote;

      final participantIds =
          List<String>.from(
            data['participantIds'] ?? [],
          ).toSet();

      // Read all votes before performing writes.
      for (final uid in participantIds) {
        final voteSnapshot = await transaction.get(
          _firestore
              .collection('votes')
              .doc('${gatheringId}_${uid}_place'),
        );

        final vote = voteSnapshot.data();

        if (vote == null ||
            vote['userId'] != uid ||
            vote['gatheringId'] != gatheringId ||
            vote['targetType'] != 'place') {
          continue;
        }

        final id = vote['targetId'];

        if (id is! String ||
            id.isEmpty ||
            id.contains('/')) {
          continue;
        }

        final placeSnapshot = await transaction.get(
          ref.collection('places').doc(id),
        );

        final place = placeSnapshot.data();

        if (place == null || place['name'] is! String) {
          continue;
        }

        names[id] = place['name'] as String;

        if (uid == data['creatorId']) {
          inviterVote = id;
        }

        counts.update(
          id,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }

      if (counts.isEmpty) {
        throw StateError(
          'At least one valid place vote is needed.',
        );
      }

      final highest = counts.values.reduce(
        (a, b) => a > b ? a : b,
      );

      final tied = counts.keys
          .where((id) => counts[id] == highest)
          .toList();

      final winner = tied.length == 1
          ? tied.first
          : tied.contains(inviterVote)
              ? inviterVote
              : tieChoiceId;

      if (!tied.contains(winner)) {
        throw VotingTie({
          for (final id in tied) id: names[id]!,
        });
      }

      final winningPlaceName = names[winner]!;

      // Save the final place and confirm the gathering.
      transaction.update(ref, {
        'place': winningPlaceName,
        'selectedPlaceId': winner,
        'dateTime': data['selectedDate'],
        'status': 'confirmed',
        'placeVotingEndedAt':
            FieldValue.serverTimestamp(),
      });

      // Create a notification for each participant.
      // The organizer is excluded.
      for (final participantId in participantIds) {
        if (participantId == organizerId) {
          continue;
        }

        final notificationRef = _firestore
            .collection('notifications')
            .doc(
              'placeVotingEnded_${gatheringId}_$participantId',
            );

        transaction.set(notificationRef, {
          'receiverId': participantId,
          'gatheringId': gatheringId,
          'type': 'placeVotingEnded',
          'heading': 'Place Voting Ended',
          'caption':
              'Place voting has ended for ${data['title']}. '
              'The final gathering place is $winningPlaceName.',
          'date': FieldValue.serverTimestamp(),
          'isRead': false,
        });
      }
    });
  }

  // Count votes for each option.
  Future<Map<String, int>> countVotes({
    required String gatheringId,
    required String targetType,
  }) async {
    final votes = await getVotes(
      gatheringId,
      targetType: targetType,
    );

    final counts = <String, int>{};

    for (final vote in votes) {
      counts[vote.targetId] =
          (counts[vote.targetId] ?? 0) + 1;
    }

    return counts;
  }

  // Return the option with the most votes.
  Future<String?> getWinningOption({
    required String gatheringId,
    required String targetType,
  }) async {
    final counts = await countVotes(
      gatheringId: gatheringId,
      targetType: targetType,
    );

    if (counts.isEmpty) {
      return null;
    }

    String winnerId = counts.keys.first;

    for (final optionId in counts.keys) {
      if (counts[optionId]! > counts[winnerId]!) {
        winnerId = optionId;
      }
    }

    return winnerId;
  }
}