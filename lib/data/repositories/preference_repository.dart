import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/preference_model.dart';
import '../../models/gathering_model.dart';

import 'package:firebase_auth/firebase_auth.dart';

abstract class PreferenceRepository {
  Future<void> savePreferences(PreferenceModel preferences, {String? gatheringId});

  Future<List<Map<String, double>>> getParticipantLocations(
    List<String> participantIds, {String? gatheringId}
  );
}

class FirebasePreferenceRepository implements PreferenceRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<void> savePreferences(PreferenceModel preferences, {String? gatheringId}) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    final ref = gatheringId == null
        ? _firestore.collection('preferences').doc(user.uid)
        : _firestore.collection('preferences').doc('${gatheringId}_${user.uid}');
    await ref.set({
      ...preferences.toJson(),
      'userId': user.uid,
      if (gatheringId != null) 'gatheringId': gatheringId,
      'latitude': preferences.latitude,
      'longitude': preferences.longitude,
      'isCompleted': true,
    });
  }

  Future<PreferenceModel?> getMyPreferences({String? gatheringId}) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return null;

    final snapshot = await (gatheringId == null
        ? _firestore.collection('preferences').doc(user.uid)
        : _firestore.collection('preferences').doc('${gatheringId}_${user.uid}')).get();

    final data = snapshot.data();

    if (data == null) return null;

    return PreferenceModel.fromJson(data);
  }

  @override
  Future<List<Map<String, double>>> getParticipantLocations(
    List<String> participantIds, {String? gatheringId}
  ) async {
    final locations = <Map<String, double>>[];

    final Iterable<Map<String, dynamic>?> records;
    if (gatheringId != null) {
      final snapshot = await _firestore.collection('preferences')
          .where('gatheringId', isEqualTo: gatheringId).get();
      records = snapshot.docs.map((doc) => doc.data())
          .where((data) => participantIds.contains(data['userId']));
    } else {
      records = await Future.wait(participantIds.map((userId) async {
        final doc = await _firestore.collection('preferences').doc(userId).get();
        return doc.data();
      }));
    }

    for (final data in records) {
      if (data == null ||
          data['isCompleted'] != true ||
          data['latitude'] == null ||
          data['longitude'] == null) {
        continue;
      }

      locations.add({
        'latitude': (data['latitude'] as num).toDouble(),
        'longitude': (data['longitude'] as num).toDouble(),
      });
    }

    return locations;
  }
}

// Read date/time fields from gathering-specific preference documents.
// Legacy options remain readable so existing votes keep their original IDs.
Future<List<DateOptionModel>> loadDateOptions(GatheringModel gathering) async {
  if (gathering.votingEnded && gathering.selectedDate != null) {
    return gathering.dateOptions;
  }
  final firestore = FirebaseFirestore.instance;
  final options = <String, DateOptionModel>{
    for (final option in gathering.dateOptions) option.id: option,
  };
  // Compare the actual day and period as well as the ID. Older options may
  // have different IDs for the same combination; keep their IDs and votes.
  final existingDateTimes = <String>{};
  for (final option in options.values) {
    final period = option.timePeriod;
    if (period == null) continue;
    final day = formatGatheringDate(option.dateTime)!;
    existingDateTimes.add('${day}_${period.toLowerCase()}');
  }
  final start = formatGatheringDate(gathering.startDate);
  final end = formatGatheringDate(gathering.endDate);
  final snapshot = await firestore.collection('preferences')
      .where('gatheringId', isEqualTo: gathering.id)
      .get();
  final records = snapshot.docs
      .map((doc) => doc.data())
      .where((data) => gathering.participantIds.contains(data['userId']) &&
          data['isCompleted'] == true);
  for (final data in records) {
    final times = data['times'] as Map? ?? const {};
    for (final raw in (data['dates'] as List? ?? const [])) {
      if (raw is! String) continue;
      final date = DateTime.tryParse(raw);
      if (date == null) continue;
      final day = formatGatheringDate(date)!;
      if (start != null && day.compareTo(start) < 0) continue;
      if (end != null && day.compareTo(end) > 0) continue;
      final period = normalizeTimePeriod(times[raw] ?? times[DateTime(date.year, date.month, date.day).toIso8601String()]);
      if (period == null) continue;
      final dateTimeKey = '${day}_${period.toLowerCase()}';
      if (!existingDateTimes.add(dateTimeKey)) continue;
      final id = 'date_${day}_${Uri.encodeComponent(period.toLowerCase())}';
      options.putIfAbsent(
        id,
        () => DateOptionModel(
          id: id,
          label: '$day - $period',
          storedTimePeriod: period,
          // Preferences specify a period, not an exact meeting time.
          dateTime: DateTime.utc(date.year, date.month, date.day),
          votes: 0,
        ),
      );
    }
  }
  return options.values.toList()..sort((a, b) {
    final result = a.dateTime.compareTo(b.dateTime);
    return result == 0 ? a.id.compareTo(b.id) : result;
  });
}

Stream<List<DateOptionModel>> watchDateOptions(GatheringModel gathering) {
  return FirebaseFirestore.instance.collection('preferences')
      .where('gatheringId', isEqualTo: gathering.id).snapshots().asyncMap((_) => loadDateOptions(gathering));
}
