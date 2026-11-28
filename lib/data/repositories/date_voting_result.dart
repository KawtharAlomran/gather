import '../../models/gathering_model.dart';
import '../../models/vote_model.dart';

class VotingTie implements Exception {
  final Map<String, String> options;
  const VotingTie(this.options);
}

class DateVotingResult {
  final DateOptionModel winner;
  final List<String> participantIds;
  const DateVotingResult(this.winner, this.participantIds);
}

DateVotingResult calculateDateVotingResult({
  required List<DateOptionModel> options,
  required Iterable<Vote> votes,
  required Set<String> participantIds,
  required Set<String> acceptedInviteeIds,
  required String creatorId,
  String? tieChoiceId,
}) {
  final optionIds = options.where((option) => option.timePeriod != null).map((option) => option.id).toSet();
  final byUser = <String, String>{};
  for (final vote in votes) {
    if (vote.targetType == 'datetime' &&
        participantIds.contains(vote.userId) &&
        (vote.userId == creatorId ||
            acceptedInviteeIds.contains(vote.userId)) &&
        optionIds.contains(vote.targetId)) {
      byUser[vote.userId] = vote.targetId;
    }
  }
  if (byUser.isEmpty) {
    throw StateError(
      'At least one valid date vote is needed before ending voting.',
    );
  }
  final counts = <String, int>{};
  for (final id in byUser.values) {
    counts[id] = (counts[id] ?? 0) + 1;
  }
  final highest = counts.values.reduce((a, b) => a > b ? a : b);
  final tied = options.where((o) => counts[o.id] == highest).toList();
  final preferred = byUser[creatorId];
  final winnerId = tied.length == 1 ? tied.first.id
      : tied.any((o) => o.id == preferred) ? preferred
      : tieChoiceId;
  if (!tied.any((o) => o.id == winnerId)) {
    throw VotingTie({for (final o in tied) o.id: o.label});
  }
  return DateVotingResult(tied.firstWhere((o) => o.id == winnerId),
      {creatorId, ...byUser.keys}.toList());
}
