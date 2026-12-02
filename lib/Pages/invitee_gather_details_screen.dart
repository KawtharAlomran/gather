// Displays gathering details for invited participants.
// Allows invitees to select their preferred date,
// view attendance, and leave the gathering.

import 'dart:async';
import 'time_preference_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../shared_widgets/app_button.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../models/vote_model.dart';
import '../data/repositories/vote_repository.dart';
import '../data/repositories/preference_repository.dart';
import '../data/repositories/gather_repository.dart';

import '../models/gathering_model.dart';
import '../shared_widgets/app_card.dart';
import '../shared_widgets/selected_date_time_card.dart';
import '../shared_widgets/app_message.dart';
import '../shared_widgets/gathering_detail_widgets.dart';

class InviteeGatheringPage extends StatefulWidget {
  final GatheringModel gathering;
  // Kept for compatibility with existing navigation callers.
  final VoidCallback onPlaceVoting;
  final Future<void> Function(GatheringModel)? onLeaveGathering;
  final List<String> attendeeNames;
  final VoidCallback? onViewAttendance;

  const InviteeGatheringPage({
    super.key,
    required this.gathering,
    required this.onPlaceVoting,
    this.onLeaveGathering,
    this.attendeeNames = const [],
    this.onViewAttendance,
  });

  @override
  State<InviteeGatheringPage> createState() => _InviteeGatheringPageState();
}

class _InviteeGatheringPageState extends State<InviteeGatheringPage> {
  final _repository = VoteRepository();
  late Stream<List<Vote>> _votes;
  late Stream<List<DateOptionModel>> _dateOptions;
  bool _saving = false;
  bool _preferencesLoading = true;
  bool _preferencesCompleted = false;
  bool _preferencesError = false;
  String? _preferencesUserId;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _preferencesSubscription;

  bool get _hasPreferences =>
      !_preferencesLoading &&
      !_preferencesError &&
      _preferencesCompleted &&
      _preferencesUserId == FirebaseAuth.instance.currentUser?.uid;
  late GatheringModel _gathering;
  Future<String>? _creatorName;
  Future<String> get _creatorNameFuture => _creatorName ??=
      getGatheringCreatorName(
        gatheringId: widget.gathering.id,
        creatorId: widget.gathering.creatorId,
      );
  bool _excluded = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _gatheringSubscription;

  @override
  void initState() {
    super.initState();
    _gathering = widget.gathering;
    _creatorName = getGatheringCreatorName(
      gatheringId: _gathering.id,
      creatorId: _gathering.creatorId,
    );
    _watchPreferences();
    _dateOptions = watchDateOptions(widget.gathering);
    _votes = _repository.watchVotes(
      widget.gathering.id,
      targetType: 'datetime',
    );
    _gatheringSubscription = FirebaseFirestore.instance
        .collection('gatherings')
        .doc(widget.gathering.id)
        .snapshots()
        .listen(
          (snapshot) {
            if (!mounted || !snapshot.exists) return;
            setState(() {
              final previous = _gathering;
              _gathering = GatheringModel.fromJson({
                ...snapshot.data()!,
                'id': snapshot.id,
              });
              if (previous.participantIds.join(',') != _gathering.participantIds.join(',')) {
                _dateOptions = watchDateOptions(_gathering);
              }
              final uid = FirebaseAuth.instance.currentUser?.uid;
              _excluded =
                  uid == null || !_gathering.participantIds.contains(uid);
            });
          },
          onError: (Object error) {
            debugPrint('Could not watch voting status: $error');
          },
        );
  }

  @override
  void dispose() {
    _gatheringSubscription?.cancel();
    _preferencesSubscription?.cancel();
    super.dispose();
  }

  void _watchPreferences() {
    _preferencesSubscription?.cancel();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _preferencesUserId = uid;
    _preferencesCompleted = false;
    _preferencesError = false;
    _preferencesLoading = uid != null;
    if (uid == null) return;

    _preferencesSubscription = FirebaseFirestore.instance
        .collection('preferences')
        .doc('${widget.gathering.id}_$uid')
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      if (!mounted) return;
      setState(() {
        _preferencesLoading = false;
        _preferencesError = false;
        _preferencesCompleted = snapshot.data()?['isCompleted'] == true &&
            !snapshot.metadata.hasPendingWrites;
      });
    }, onError: (Object error) {
      debugPrint('Could not watch preferences: $error');
      if (!mounted) return;
      setState(() {
        _preferencesLoading = false;
        _preferencesCompleted = false;
        _preferencesError = true;
      });
    });
  }

  // Verify the gathering-specific saved record again before a voting action.
  Future<bool> _checkSavedPreferences(String userId) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('preferences')
        .doc('${widget.gathering.id}_$userId')
        .get(const GetOptions(source: Source.server));
    if (!mounted || FirebaseAuth.instance.currentUser?.uid != userId) {
      return false;
    }
    final completed = snapshot.data()?['isCompleted'] == true &&
        !snapshot.metadata.hasPendingWrites;
    setState(() {
      _preferencesUserId = userId;
      _preferencesLoading = false;
      _preferencesError = false;
      _preferencesCompleted = completed;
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
    if (_saving || _excluded || user == null || !_hasPreferences) return;
    setState(() => _saving = true);
    try {
      if (!await _checkSavedPreferences(user.uid)) return;
      if (!mounted || _excluded || !_gathering.votingEnded ||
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
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveVote(String? id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (_saving || _excluded || _gathering.votingEnded) return;
    if (user == null) {
      AppMessage.show(
        context,
        message: 'Please sign in first.',
        type: MessageType.error,
      );
      return;
    }
    if (id != null && !_hasPreferences) {
      AppMessage.show(
        context,
        message: 'Please save your preferences before voting.',
        type: MessageType.error,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      if (id != null && !await _checkSavedPreferences(user.uid)) return;
      if (!mounted || _excluded || _gathering.votingEnded ||
          FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      if (id == null) {
        await _repository.deleteVote(
          gatheringId: widget.gathering.id,
          userId: user.uid,
          targetId: '',
          targetType: 'datetime',
        );
      } else {
        await _repository.saveVote(
          gatheringId: widget.gathering.id,
          userId: user.uid,
          targetId: id,
          targetType: 'datetime',
        );
      }
      if (!mounted) return;
      AppMessage.show(
        context,
        message: id == null
            ? 'Your vote has been removed.'
            : 'Your date preference has been saved.',
      );
    } catch (error) {
      debugPrint('Vote write failed: $error');
      if (mounted)
        AppMessage.show(
          context,
          message: 'Could not update vote: $error',
          type: MessageType.error,
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildVoting(GatheringModel gathering) {
    return StreamBuilder<List<DateOptionModel>>(
      stream: _dateOptions,
      builder: (context, dates) {
        if (dates.hasError)
          return Text('Could not load date preferences: ${dates.error}');
        if (!dates.hasData)
          return const Center(child: CircularProgressIndicator());
        final available = dates.data!;
        if (available.isEmpty)
          return const Text('No date preferences available yet.');
        return StreamBuilder<List<Vote>>(
          stream: _votes,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return Text('Could not load votes: ${snapshot.error}');
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final uid = FirebaseAuth.instance.currentUser?.uid;
            final counts = <String, int>{};
            String? savedOption;
            final validIds = available.map((o) => o.id).toSet();
            for (final vote in snapshot.data!) {
              if (!validIds.contains(vote.targetId) ||
                  !gathering.participantIds.contains(vote.userId))
                continue;
              counts.update(vote.targetId, (n) => n + 1, ifAbsent: () => 1);
              if (vote.userId == uid) savedOption = vote.targetId;
            }
            final options = available
                .map(
                  (o) => DateOptionModel(
                    id: o.id,
                    label: o.label,
                    dateTime: o.dateTime,
                    votes: counts[o.id] ?? 0,
                  ),
                )
                .toList();
            final canInteract = !_saving && !_excluded &&
                !gathering.votingEnded && uid != null;
            final enabled = canInteract && _hasPreferences;
            return AppCard(
              child: Column(
                children: [
                  Row(children: [
                    const Expanded(child: Text('Vote: Best Date')),
                    Text('Votes cast: ${counts.values.fold<int>(0, (a, b) => a + b)}'),
                  ]),
                  for (final option in options)
                    RadioListTile<String>(
                      value: option.id,
                      groupValue: savedOption,
                      title: Text(option.label),
                      secondary: Text('Votes: ${option.votes}'),
                      onChanged: enabled ? _saveVote : null,
                    ),
                  if (savedOption != null && !gathering.votingEnded)
                    TextButton(
                      onPressed: canInteract ? () => _saveVote(null) : null,
                      child: const Text('Remove my vote'),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _editPreferences() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
      TimePreferenceScreen.fromGatheringModel(gathering: _gathering, returnToDetails: true)));
    if (!mounted) return;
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
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        AppMessage.show(
          context,
          message: 'Could not leave the gathering. Please try again.',
          type: MessageType.error,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gathering = _gathering;
    final date = gathering.dateTime?.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final isPlanning =
        gathering.status != 'confirmed' && gathering.dateTime == null;

    if (_excluded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gathering closed')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'You are no longer participating in this gathering. '
              'When date voting ends, only invitees who accepted and voted remain.',
            ),
          ),
        ),
      );
    }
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
                  FutureBuilder<String>(
                    future: _creatorNameFuture,
                    builder: (context, snapshot) {
                      return Text(
                        'Created by ${snapshot.data ?? (snapshot.hasError ? 'Name unavailable' : 'Loading...')}',
                        style: theme.textTheme.bodySmall,
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(gathering.title, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 18),
                  GatheringAttendanceCard(
                    count: gathering.attendingCount,
                    subtitle: isPlanning
                        ? (gathering.votingEnded
                              ? 'Date voting ended'
                              : 'Planning continues')
                        : 'View attendees',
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
                  if (isPlanning &&
                      (!gathering.votingEnded || !_hasPreferences)) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Your Preferences',
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(
                            _preferencesLoading
                                ? 'Checking your saved preferences...'
                                : _preferencesError
                                    ? 'Could not check your preferences. Retry before voting.'
                                    : _hasPreferences
                                        ? 'Preferences saved. You can now vote.'
                                        : 'Save your preferences first to unlock voting.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _saving ? null : _editPreferences,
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
                              onPressed: _saving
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
                  else if (isPlanning)
                    _buildVoting(gathering)
                  else
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Gather Date & Time'),
                          if (date != null) ...[
                            Text(localizations.formatFullDate(date)),
                            Text(
                              localizations.formatTimeOfDay(
                                TimeOfDay.fromDateTime(date),
                              ),
                            ),
                          ] else
                            const Text(
                              'Date and time have not been confirmed.',
                            ),
                        ],
                      ),
                    ),
                  if (!isPlanning && gathering.place != null) Text(gathering.place!),
                  if (isPlanning &&
                      gathering.votingEnded &&
                      gathering.selectedDate != null) ...[
                    const SizedBox(height: 22),
                    AbsorbPointer(
                      absorbing: _saving || !_hasPreferences,
                      child: Opacity(
                        opacity: !_saving && _hasPreferences ? 1.0 : 0.5,
                        child: AppButton(
                          text: 'Place voting',
                          onPressed: _openPlaceVoting,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
