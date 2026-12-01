import '../data/repositories/date_voting_result.dart';
// Displays gathering details for the creator.
// Allows the creator to manage date voting, view attendance,
// and update gathering preferences.

import 'dart:async';
import 'time_preference_screen.dart';

import 'package:flutter/material.dart';

import '../data/repositories/date_voting_repository.dart';
import '../shared_widgets/selected_date_time_card.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/vote_model.dart';
import '../data/repositories/vote_repository.dart';
import '../data/repositories/preference_repository.dart';

import '../models/gathering_model.dart';
import '../shared_widgets/app_button.dart';
import '../shared_widgets/app_card.dart';
import '../shared_widgets/app_message.dart';
import '../shared_widgets/gathering_detail_widgets.dart';

class CreatorGatheringPage extends StatefulWidget {
  final GatheringModel gathering;
  final VoidCallback onPlaceVoting;
  final VoidCallback onUpdatePreferences;
  final VoidCallback? onViewAttendance;
  final ValueChanged<GatheringModel>? onChanged;

  /// Parent must remove this gathering from its Home data source.
  final Future<void> Function(GatheringModel)? onLeaveGathering;

  /// Supply actual attendee names from your repository; count alone is insufficient.
  final List<String> attendeeNames;

  const CreatorGatheringPage({
    super.key,
    required this.gathering,
    required this.onPlaceVoting,
    required this.onUpdatePreferences,
    this.onViewAttendance,
    this.onChanged,
    this.onLeaveGathering,
    this.attendeeNames = const [],
  });

  @override
  State<CreatorGatheringPage> createState() => _CreatorGatheringPageState();
}

class _CreatorGatheringPageState extends State<CreatorGatheringPage> {
  final PreferenceRepository _preferenceRepository =
      FirebasePreferenceRepository();

  bool _preferencesComplete = false;
  bool _checkingPreferences = true;
  bool _preferencesError = false;
  String? _preferencesUserId;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _preferencesSubscription;

  bool get _hasPreferences =>
      !_checkingPreferences &&
      !_preferencesError &&
      _preferencesComplete &&
      _preferencesUserId == FirebaseAuth.instance.currentUser?.uid;

  final _voteRepository = VoteRepository();
  late Stream<List<Vote>> _votes;
  late Stream<List<DateOptionModel>> _dateOptions;
  bool _savingVote = false;
  bool _endingVoting = false;
  late GatheringModel _gathering;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _gatheringSubscription;

  @override
  void initState() {
    super.initState();
    _gathering = widget.gathering;
    _subscribeVotes();
    _watchGathering();
    _watchPreferences();
  }

  void _watchGathering() {
    _gatheringSubscription?.cancel();
    _gatheringSubscription = FirebaseFirestore.instance
        .collection('gatherings')
        .doc(_gathering.id)
        .snapshots()
        .listen(
          (snapshot) {
            if (!mounted || !snapshot.exists) return;
            setState(
              () {
              final previous = _gathering;
              _gathering = GatheringModel.fromJson({
                ...snapshot.data()!,
                'id': snapshot.id,
              });
              if (previous.participantIds.join(',') != _gathering.participantIds.join(',')) {
                _dateOptions = watchDateOptions(_gathering);
              }
              },
            );
          },
          onError: (Object error) {
            debugPrint('Could not watch gathering: $error');
          },
        );
  }

  @override
  void dispose() {
    _gatheringSubscription?.cancel();
    _preferencesSubscription?.cancel();
    super.dispose();
  }

  void _subscribeVotes() {
    _dateOptions = watchDateOptions(widget.gathering);
    _votes = _voteRepository.watchVotes(
      widget.gathering.id,
      targetType: 'datetime',
    );
  }

  void _watchPreferences() {
    _preferencesSubscription?.cancel();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final gatheringId = widget.gathering.id;
    _preferencesUserId = uid;
    _preferencesComplete = false;
    _preferencesError = false;
    _checkingPreferences = uid != null;
    if (uid == null) return;

    _preferencesSubscription = FirebaseFirestore.instance
        .collection('gatherings')
        .doc(gatheringId)
        .collection('preferences')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      if (!mounted || widget.gathering.id != gatheringId ||
          FirebaseAuth.instance.currentUser?.uid != uid) return;
      setState(() {
        _checkingPreferences = false;
        _preferencesError = false;
        _preferencesComplete = snapshot.data()?['isCompleted'] == true &&
            !snapshot.metadata.hasPendingWrites;
      });
    }, onError: (Object error) {
      debugPrint('Could not watch preferences: $error');
      if (!mounted || widget.gathering.id != gatheringId ||
          FirebaseAuth.instance.currentUser?.uid != uid) return;
      setState(() {
        _checkingPreferences = false;
        _preferencesComplete = false;
        _preferencesError = true;
      });
    });
  }

  // Verify the gathering-specific saved record again before a voting action.
  Future<bool> _checkSavedPreferences(String userId) async {
    final gatheringId = widget.gathering.id;
    final snapshot = await FirebaseFirestore.instance
        .collection('gatherings')
        .doc(gatheringId)
        .collection('preferences')
        .doc(userId)
        .get(const GetOptions(source: Source.server));
    if (!mounted || widget.gathering.id != gatheringId ||
        FirebaseAuth.instance.currentUser?.uid != userId) {
      return false;
    }
    final completed = snapshot.data()?['isCompleted'] == true &&
        !snapshot.metadata.hasPendingWrites;
    setState(() {
      _preferencesUserId = userId;
      _checkingPreferences = false;
      _preferencesError = false;
      _preferencesComplete = completed;
    });
    if (!completed) {
      AppMessage.show(
        context,
        message: 'Please save your preferences before voting.',
        type: MessageType.error,
      );
    }
    return completed;
  }

  Future<void> _openPlaceVoting() async {
    final user = FirebaseAuth.instance.currentUser;
    if (_savingVote || _endingVoting || user == null || !_hasPreferences) return;
    setState(() => _savingVote = true);
    try {
      if (!await _checkSavedPreferences(user.uid)) return;
      if (!mounted || _endingVoting || !_gathering.votingEnded ||
          _gathering.selectedDate == null) return;
      widget.onPlaceVoting();
    } catch (error) {
      debugPrint('Could not verify preferences: $error');
      if (mounted) {
        AppMessage.show(
          context,
          message: 'Could not verify your preferences. Please try again.',
          type: MessageType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _savingVote = false);
    }
  }

  @override
  void didUpdateWidget(covariant CreatorGatheringPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.gathering.id != widget.gathering.id) {
      _gathering = widget.gathering;
      _subscribeVotes();
      _watchGathering();
      _watchPreferences();
    }
  }

  Future<void> _changeVote(String? optionId) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null ||
        _savingVote ||
        _endingVoting ||
        _gathering.votingEnded) {
      return;
    }

    if (optionId != null && !_hasPreferences) {
      AppMessage.show(
        context,
        message: 'Please save your preferences before voting.',
        type: MessageType.error,
      );

      return;
    }

    setState(() => _savingVote = true);

    try {
      if (optionId != null && !await _checkSavedPreferences(user.uid)) return;
      if (!mounted || _endingVoting || _gathering.votingEnded ||
          FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      if (optionId == null) {
        await _voteRepository.deleteVote(
          gatheringId: widget.gathering.id,
          userId: user.uid,
          targetType: 'datetime',
        );
      } else {
        await _voteRepository.saveVote(
          gatheringId: widget.gathering.id,
          userId: user.uid,
          targetId: optionId,
          targetType: 'datetime',
        );
      }
    } catch (error) {
      debugPrint('Vote write failed: $error');

      if (mounted) {
        AppMessage.show(
          context,
          message: 'Could not update vote.',
          type: MessageType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingVote = false);
      }
    }
  }

  Future<T> _resolveTie<T>(Future<T> Function(String?) finish) async {
    String? choice;
    while (true) {
      try {
        return await finish(choice);
      } on VotingTie catch (tie) {
        if (!mounted) rethrow;
        choice = await showDialog<String>(context: context, builder: (context) => SimpleDialog(
          title: const Text('Choose between tied options'),
          children: [for (final option in tie.options.entries)
            SimpleDialogOption(onPressed: () => Navigator.pop(context, option.key), child: Text(option.value)),
            SimpleDialogOption(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
        ));
        if (choice == null || !mounted) throw StateError('Voting remains open.');
      }
    }
  }

  Future<void> _endVoting() async {
    if (_endingVoting ||
        _savingVote ||
        (_gathering.votingEnded && _gathering.selectedDate != null))
      return;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('End date and time voting?'),
      content: const Text('The winning date and time will be saved. Invitees who have not voted will be excluded.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('End Voting'))],
    ));
    if (confirmed != true || !mounted || _endingVoting) return;
    setState(() => _endingVoting = true);
    try {
      final updated = await _resolveTie((choice) => DateVotingRepository().endVoting(_gathering.id, tieChoiceId: choice));
      if (!mounted) return;
      setState(() => _gathering = updated);
      widget.onChanged?.call(updated);
      AppMessage.show(
        context,
        message: 'Date and time selected. Place voting is ready.',
      );
    } catch (error) {
      if (mounted) {
        AppMessage.show(
          context,
          message: 'Could not end voting: $error',
          type: MessageType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _endingVoting = false);
    }
  }

  Future<void> _editPreferences() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
      TimePreferenceScreen.fromGatheringModel(gathering: _gathering, returnToDetails: true)));
    if (!mounted) return;
    setState(_watchPreferences);
  }

  Future<void> _leave() async {
    if (!await confirmLeaveGathering(context) || !mounted) return;
    if (widget.onLeaveGathering == null) {
      AppMessage.show(
        context,
        message: 'Connect the leave action to your Home data source first.',
        type: MessageType.error,
      );
      return;
    }
    try {
      await widget.onLeaveGathering!(widget.gathering);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        AppMessage.show(
          context,
          message: 'Could not leave the gathering. Please try again.',
          type: MessageType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gathering = _gathering;
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          children: [
            GatheringHeader(onLeave: _leave),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Created by You', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Text(gathering.title, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 18),
                  GatheringAttendanceCard(
                    count: gathering.attendingCount,
                    subtitle: gathering.votingEnded
                        ? 'Date voting ended'
                        : 'Planning continues',
                    onTap:
                        widget.onViewAttendance ??
                        () => openAttendance(
                          context,
                          widget.attendeeNames.isNotEmpty
                              ? widget.attendeeNames
                              : gathering.attendeeNames,
                          gatheringId: gathering.id,
                        ),
                  ),
                  const SizedBox(height: 16),
                  if (gathering.status != 'confirmed' &&
                      gathering.dateTime == null &&
                      (!gathering.votingEnded || !_hasPreferences)) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Your Preferences',
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(
                            _checkingPreferences
                                ? 'Checking your saved preferences...'
                                : _preferencesError
                                    ? 'Could not check your preferences. Retry before voting.'
                                    : _hasPreferences
                                        ? 'Preferences saved. You can now vote.'
                                        : 'Save your preferences first to unlock voting.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: (_savingVote || _endingVoting) ? null : _editPreferences,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFFE5DC),
                              foregroundColor: const Color(0xFFC84D38),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: const Icon(Icons.tune),
                            label: Text(_hasPreferences
                                ? 'Edit Preferences'
                                : 'Set Preferences'),
                          ),
                          if (_preferencesError)
                            TextButton(
                              onPressed: (_savingVote || _endingVoting)
                                  ? null
                                  : () => setState(_watchPreferences),
                              child: const Text('Retry'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (gathering.votingEnded && gathering.selectedDate != null)
                    SelectedDateTimeCard(gathering: gathering)
                  else
                    AppCard(
                      child: StreamBuilder<List<DateOptionModel>>(
                        stream: _dateOptions,
                        builder: (context, dates) {
                          if (dates.hasError)
                            return Text(
                              'Could not load date preferences: ${dates.error}',
                            );
                          if (!dates.hasData)
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          final options = dates.data!;
                          if (options.isEmpty)
                            return const Text(
                              'No date preferences available yet.',
                            );
                          return StreamBuilder<List<Vote>>(
                            stream: _votes,
                            builder: (context, snapshot) {
                              if (snapshot.hasError) {
                                return const Text('Could not load votes.');
                              }
                              if (!snapshot.hasData) {
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              }
                              final uid =
                                  FirebaseAuth.instance.currentUser?.uid;
                              final counts = <String, int>{};
                              String? selected;
                              final optionIds = options
                                  .map((o) => o.id)
                                  .toSet();
                              for (final vote in snapshot.data!) {
                                if (!optionIds.contains(vote.targetId) ||
                                    !gathering.participantIds.contains(
                                      vote.userId,
                                    ))
                                  continue;
                                counts.update(
                                  vote.targetId,
                                  (n) => n + 1,
                                  ifAbsent: () => 1,
                                );
                                if (vote.userId == uid)
                                  selected = vote.targetId;
                              }
                              final total = counts.values.fold<int>(
                                0,
                                (a, b) => a + b,
                              );
                              final canInteract =
                                  uid != null &&
                                  !_savingVote &&
                                  !_endingVoting &&
                                  !gathering.votingEnded;
                              final canVote = canInteract && _hasPreferences;
                              return Column(
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Text('Vote: Best Date'),
                                      ),
                                      Text('Votes cast: $total'),
                                      PopupMenuButton<String>(
                                        enabled: total > 0 && !_savingVote && !_endingVoting,
                                        onSelected: (_) => _endVoting(),
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(value: 'end', child: Text('End Voting')),
                                        ],
                                      ),
                                    ],
                                  ),
                                  for (final option in options)
                                    RadioListTile<String>(
                                      value: option.id,
                                      groupValue: selected,
                                      title: Text(option.label),
                                      secondary: Text(
                                        'Votes: ${counts[option.id] ?? 0}',
                                      ),
                                      onChanged: canVote ? _changeVote : null,
                                    ),
                                  if (selected != null)
                                    TextButton(
                                      onPressed: canInteract
                                          ? () => _changeVote(null)
                                          : null,
                                      child: const Text('Remove my vote'),
                                    ),
                                  if (total == 0)
                                    const Text(
                                      'At least one date vote is needed to end voting.',
                                    ),
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 22),
                  if (gathering.status == 'confirmed')
                    Text(gathering.place ?? 'Place not specified')
                  else if (gathering.votingEnded && gathering.selectedDate != null)
                    AbsorbPointer(
                      absorbing: _savingVote || _endingVoting || !_hasPreferences,
                      child: Opacity(
                        opacity: !_savingVote && !_endingVoting && _hasPreferences
                            ? 1.0
                            : 0.5,
                        child: AppButton(
                          text: 'Place voting',
                          onPressed: _openPlaceVoting,
                        ),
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
