import 'package:flutter/material.dart';
import '../data/repositories/gather_repository.dart';
import '../models/gathering_model.dart';
import '../shared_widgets/app_card.dart';
import '../shared_widgets/app_message.dart';
import '../shared_widgets/gathering_detail_widgets.dart';

/// Displays the confirmed gathering's date, selected time period, and place.
class ConfirmedGatheringPage extends StatefulWidget {
  final GatheringModel gathering;
  final Future<void> Function(GatheringModel)? onLeaveGathering;

  const ConfirmedGatheringPage({
    super.key,
    required this.gathering,
    this.onLeaveGathering,
  });

  @override
  State<ConfirmedGatheringPage> createState() => _ConfirmedGatheringPageState();
}

class _ConfirmedGatheringPageState extends State<ConfirmedGatheringPage> {
  GatheringModel get gathering => widget.gathering;

  Future<void> Function(GatheringModel)? get onLeaveGathering =>
      widget.onLeaveGathering;

  Future<String>? _creatorName;

  @override
  void didUpdateWidget(covariant ConfirmedGatheringPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gathering.id != gathering.id ||
        oldWidget.gathering.creatorId != gathering.creatorId) {
      _creatorName = null;
    }
  }

  Future<void> _leave(BuildContext context) async {
    if (!await confirmLeaveGathering(context) || !context.mounted) return;

    if (onLeaveGathering == null) {
      AppMessage.show(
        context,
        message: 'Connect the leave action to Home first.',
        type: MessageType.error,
      );
      return;
    }

    try {
      await onLeaveGathering!(gathering);
      if (context.mounted) Navigator.pop(context, true);
    } catch (_) {
      if (context.mounted) {
        AppMessage.show(
          context,
          message: 'Could not leave gathering.',
          type: MessageType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // This value represents a calendar date, not an exact meeting time.
    // Keep its date components without converting midnight UTC to local time.
    final date = gathering.selectedDate ?? gathering.dateTime;

    // The winning period is stored separately from the date.
    // Never infer a meeting time from the date's placeholder midnight value.
    final period = normalizeTimePeriod(gathering.selectedTimePeriod);
    final timeLabel = period ?? 'Time period not available';

    final local = MaterialLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          children: [
            GatheringHeader(onLeave: () => _leave(context)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FutureBuilder<String>(
                    future: _creatorName ??= getGatheringCreatorName(
                      gatheringId: gathering.id,
                      creatorId: gathering.creatorId,
                    ),
                    builder: (context, snapshot) => Text(
                      'Created by ${snapshot.data ?? (snapshot.hasError ? 'Name unavailable' : 'Loading...')}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    gathering.title,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  if (date != null)
                    Text('${local.formatMediumDate(date)} · $timeLabel'),
                  if (gathering.place != null) Text(gathering.place!),
                  const SizedBox(height: 14),
                  GatheringAttendanceCard(
                    count: gathering.attendingCount,
                    subtitle: 'View attendees',
                    onTap: () => openAttendance(
                      context,
                      gathering.attendeeNames,
                      gatheringId: gathering.id,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gather Date & Time',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          date == null
                              ? 'Not confirmed'
                              : local.formatFullDate(date),
                        ),
                        if (date != null) Text(timeLabel),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gather Place',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(gathering.place ?? 'Place not provided'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
