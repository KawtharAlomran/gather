
import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationType {
  invitation,
  timeVotingEnded,
  placeVotingStarted,
  placeVotingEnded,
}

class NotificationModel {
  final String id;
  final String receiverId;
  final String heading;
  final String caption;
  final DateTime date;
  final bool isRead;

  final NotificationType type;
  final String? gatheringId;

  const NotificationModel({
    required this.id,
    required this.receiverId,
    required this.heading,
    required this.caption,
    required this.date,
    this.isRead = false,
    this.type = NotificationType.invitation,
    this.gatheringId,
  });

  factory NotificationModel.fromMap(
    Map<String, dynamic> data,
    String documentId,
  ) {
    final rawDate = data['date'];

    return NotificationModel(
      id: documentId,
      receiverId: data['receiverId'] as String? ?? '',
      heading: data['heading'] as String? ?? '',
      caption: data['caption'] as String? ?? '',
      date: rawDate is Timestamp
          ? rawDate.toDate()
          : rawDate is String
              ? DateTime.tryParse(rawDate) ?? DateTime.now()
              : DateTime.now(),
      isRead: data['isRead'] as bool? ?? false,
      type: NotificationType.values.firstWhere(
        (value) => value.name == data['type'],
        orElse: () => NotificationType.invitation,
      ),
      gatheringId: data['gatheringId'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'receiverId': receiverId,
      'heading': heading,
      'caption': caption,
      'date': Timestamp.fromDate(date),
      'isRead': isRead,
      'type': type.name,
      'gatheringId': gatheringId,
    };
  }
}
