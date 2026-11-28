import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

// Keep the homepage badge synchronized with Firestore.
class NotificationReadState {
  NotificationReadState._();

  static final ValueNotifier<Set<String>> unreadKeys =
      ValueNotifier<Set<String>>(<String>{});

  static StreamSubscription<User?>? _authSubscription;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  static int _generation = 0;

  static String keyFor(String heading, DateTime date) =>
      '$heading|${date.toUtc().toIso8601String()}';

  static Future<void> load() async {
    _authSubscription ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      final generation = ++_generation;
      _subscription?.cancel();
      unreadKeys.value = <String>{};
      if (user == null) return;
      _subscription = FirebaseFirestore.instance
          .collection('notifications')
          .where('receiverId', isEqualTo: user.uid)
          .snapshots()
          .listen((snapshot) {
        if (generation != _generation) return;
        unreadKeys.value = {
          for (final doc in snapshot.docs)
            if (doc.data()['isRead'] != true) _keyForDocument(doc),
        };
      }, onError: (Object error) {
        if (generation != _generation) return;
        unreadKeys.value = <String>{};
        debugPrint('Notification badge: $error');
      });
    });
  }

  static String _keyForDocument(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final raw = data['date'];
    final date = raw is Timestamp ? raw.toDate() : DateTime.tryParse(raw.toString());
    return date == null ? doc.id : keyFor(data['heading']?.toString() ?? '', date);
  }

  static bool isUnread(String heading, DateTime date) =>
      unreadKeys.value.contains(keyFor(heading, date));

  static void markRead(String heading, DateTime date) {
    final key = keyFor(heading, date);
    if (!unreadKeys.value.contains(key)) return;
    unreadKeys.value = {...unreadKeys.value}..remove(key);
  }
}
