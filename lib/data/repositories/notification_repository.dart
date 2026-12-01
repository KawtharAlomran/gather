
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/notification_model.dart';

class NotificationRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  NotificationRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');

  // Get the authenticated user's UID.
  String get _currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('User is not signed in.');
    }

    return user.uid;
  }

  // Watch the current user's notifications in real time.
  Stream<List<NotificationModel>> watchNotifications() {
    final userId = _currentUserId;

    return _notifications
        .where('receiverId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final notifications = snapshot.docs.map((doc) {
        return NotificationModel.fromMap(
          doc.data(),
          doc.id,
        );
      }).toList();

      notifications.sort(
        (a, b) => b.date.compareTo(a.date),
      );

      return notifications;
    });
  }

  // Mark an owned notification as read.
  Future<void> markAsRead(String notificationId) async {
    final userId = _currentUserId;
    final ref = _notifications.doc(notificationId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists) {
        throw StateError('Notification not found.');
      }

      if (snapshot.data()?['receiverId'] != userId) {
        throw StateError(
          'You cannot update another user notification.',
        );
      }

      transaction.update(ref, {
        'isRead': true,
      });
    });
  }

  // Delete an owned notification.
  Future<void> deleteNotification(
    String notificationId,
  ) async {
    final userId = _currentUserId;
    final ref = _notifications.doc(notificationId);

    final snapshot = await ref.get();

    if (!snapshot.exists) {
      throw StateError('Notification not found.');
    }

    if (snapshot.data()?['receiverId'] != userId) {
      throw StateError(
        'You cannot delete another user notification.',
      );
    }

    await ref.delete();
  }

  // Prepare a notification for a Firestore batch.
  //
  // This method does not commit the batch.
  // The caller must commit the batch together
  // with the event that triggered the notification.
  void addNotificationToBatch({
    required WriteBatch batch,
    required String notificationId,
    required String receiverId,
    required String heading,
    required String caption,
    required String type,
    required String gatheringId,
  }) {
    final ref = _notifications.doc(notificationId);

    batch.set(ref, {
      'receiverId': receiverId,
      'heading': heading,
      'caption': caption,
      'type': type,
      'gatheringId': gatheringId,
      'date': FieldValue.serverTimestamp(),
      'isRead': false,
    });
  }

  // Prepare notifications for multiple participants.
  void addParticipantNotificationsToBatch({
    required WriteBatch batch,
    required String eventId,
    required List<String> participantIds,
    required String heading,
    required String caption,
    required String type,
    required String gatheringId,
    String? excludeUserId,
  }) {
    final recipients = participantIds
        .where((id) => id.isNotEmpty && id != excludeUserId)
        .toSet();

    for (final receiverId in recipients) {
      addNotificationToBatch(
        batch: batch,
        notificationId: '${eventId}_$receiverId',
        receiverId: receiverId,
        heading: heading,
        caption: caption,
        type: type,
        gatheringId: gatheringId,
      );
    }
  }
}
