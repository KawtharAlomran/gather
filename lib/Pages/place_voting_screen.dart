import '../data/repositories/date_voting_result.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gather/models/place_model.dart';
import 'package:gather/shared_widgets/app_card.dart';
import 'package:gather/shared_widgets/app_button.dart';
import '../data/repositories/openstreetmap_repository.dart';
import '../data/repositories/vote_repository.dart';
import '../data/repositories/preference_repository.dart';
import '../data/services/location_service.dart';
import '../data/repositories/place_repository.dart';

class PlaceVotingScreen extends StatefulWidget {
  final String gatheringId;

  const PlaceVotingScreen({super.key, required this.gatheringId});

  @override
  State<PlaceVotingScreen> createState() => _PlaceVotingScreenState();
}

class _PlaceVotingScreenState extends State<PlaceVotingScreen> {
  bool isLoading = true;
  String? errorMessage;

  final FirebasePlaceRepository placeRepository = FirebasePlaceRepository();

  final OpenStreetMapRepository searchRepository = OpenStreetMapRepository();

  final VoteRepository voteRepository = VoteRepository();

  final PreferenceRepository preferenceRepository =
      FirebasePreferenceRepository();

  final LocationService locationService = LocationService();

  List<Place> places = [];
  Set<String> votedPlaceIds = {};
  bool _savingPlaceVote = false;
  bool _endingPlaceVoting = false;
  bool _isCreator = false;
  bool _closed = false;

  String? get userId => FirebaseAuth.instance.currentUser?.uid;

  String get gatheringId => widget.gatheringId;

  @override
  void initState() {
    super.initState();
    loadPlaces();
    loadUserVote();
  }

  Future<void> loadPlaces() async {
    try {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });

      final access = await FirebaseFirestore.instance
          .collection('gatherings')
          .doc(gatheringId)
          .get();
      final accessData = access.data();
      if (accessData == null) throw StateError('Gathering not found.');
      _isCreator = accessData['creatorId'] == userId;
      _closed = accessData['status'] == 'confirmed';
      if (!(List<String>.from(accessData['participantIds'] ?? []))
          .contains(userId)) {
        throw StateError('You are no longer participating in this gathering.');
      }
      if (accessData['votingEnded'] != true) {
        throw StateError('Place voting starts after date voting ends.');
      }
      // First, load places already saved for this gathering.
      var loadedPlaces = await placeRepository.getPlacesForGathering(
        gatheringId,
      );

      final hasAppPlaces = loadedPlaces.any((place) => place.source == 'app');

      if (!_closed) {
        final document = await FirebaseFirestore.instance
            .collection('gatherings')
            .doc(gatheringId)
            .get();

        final data = document.data();

        if (data == null) {
          throw Exception('Gathering not found.');
        }

        final activityTypes = List<String>.from(
          data['activityTypes'] ?? data['activities'] ?? [],
        );

        final participantIds = List<String>.from(
          data['participantIds'] ?? [],
        );

        // Always load user-suggested places.
        final userSuggestedPlaces = await _loadUserSuggestedPlaces();

        debugPrint(
          'Suggested places count: ${userSuggestedPlaces.length}',
        );

        List<Place> appPlaces = [];

        // Search OpenStreetMap only if app places are not already saved.
        if (!hasAppPlaces) {
          final locations =
              await preferenceRepository.getParticipantLocations(
            participantIds,
            gatheringId: gatheringId,
          );

          if (locations.isNotEmpty) {
            final center =
                locationService.calculateGroupCenter(locations);

            try {
              appPlaces = await searchRepository.searchNearbyPlaces(
                latitude: center['latitude']!,
                longitude: center['longitude']!,
                activityTypes: activityTypes,
              );
            } catch (error) {
              debugPrint('First map server failed: $error');

            try {
              appPlaces = await searchRepository.searchNearbyPlaces(
                latitude: center['latitude']!,
                longitude: center['longitude']!,
                activityTypes: activityTypes,
              );

              // Use the backup server if the first server returns no places.
              if (appPlaces.isEmpty) {
                debugPrint(
                  'No places returned from the first server. '
                  'Trying the backup server.',
                );

                appPlaces =
                    await searchRepository.searchNearbyPlacesFromBackup(
                  latitude: center['latitude']!,
                  longitude: center['longitude']!,
                  activityTypes: activityTypes,
                );
              }
            } catch (error) {
              debugPrint('First map server failed: $error');

              try {
                appPlaces =
                    await searchRepository.searchNearbyPlacesFromBackup(
                  latitude: center['latitude']!,
                  longitude: center['longitude']!,
                  activityTypes: activityTypes,
                );
              } catch (backupError) {
                debugPrint('Backup map server failed: $backupError');

                // Continue with suggested places.
                appPlaces = [];
              }
            }
            }
          }
        }

        // Add both saved places, suggested places, and OSM places.
        loadedPlaces = [
          ...loadedPlaces,
          ...userSuggestedPlaces,
          ...appPlaces,
        ];

        debugPrint(
        'Final places count: ${loadedPlaces.length}',
      );

      for (final place in loadedPlaces) {
        debugPrint(
          'Final place: ${place.name}, '
          'source: ${place.source}',
        );
      }

        // Remove duplicate places.
        final uniquePlaces = <String, Place>{};

        for (final place in loadedPlaces) {
          uniquePlaces[place.placeId] = place;
        }

        loadedPlaces = uniquePlaces.values.toList();

        if (loadedPlaces.isEmpty) {
          throw StateError(
            'No places are available yet. Please add a suggested location.',
          );
        }

        await placeRepository.savePlacesForGathering(
          gatheringId,
          loadedPlaces,
        );
      }

      if (!mounted) return;

      setState(() {
        places = loadedPlaces;
        isLoading = false;

        if (places.isEmpty) {
          errorMessage = 'Sorry no places were found nearby. Try another activity or add a suggested location.';
        }
      });
    } catch (error) {
      debugPrint('Error loading places: $error');

      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = error.toString();
      });
    }
  }

  Future<List<Place>> _loadUserSuggestedPlaces() async {
    final suggestions = <Place>[];

    // Preferences are saved in the top-level collection with a
    // gathering-specific document ID, for example:
    // preferences/{gatheringId}_{userId}.
    final snapshot = await FirebaseFirestore.instance
        .collection('preferences')
        .where('gatheringId', isEqualTo: gatheringId)
        .get();

    debugPrint(
      'Preference documents found: ${snapshot.docs.length}',
    );

    for (final document in snapshot.docs) {
      final data = document.data();

      // Suggested places come only from the locations entered in the user's
      // preferences. Do not use the user's saved latitude/longitude here.
      final suggestedLocations = List<String>.from(
        data['suggestedLocations'] ?? const [],
      );
      if (suggestedLocations.isEmpty) continue;

      final userId = data['userId']?.toString();
      final userSnapshot = userId == null
          ? null
          : await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();
      final userData = userSnapshot?.data();
      final firstName = (userData?['firstName'] ?? '').toString().trim();
      final displayName = (userData?['displayName'] ?? '').toString().trim();
      final name = firstName.isNotEmpty
          ? firstName
          : (displayName.isNotEmpty ? displayName.split(' ').first : 'User');

      for (var index = 0; index < suggestedLocations.length; index++) {
        final location = suggestedLocations[index].trim();
        if (location.isEmpty) continue;

        suggestions.add(
          Place(
            placeId: 'user_${document.id}_$index',
            name: '$name suggested location',
            category: 'Suggested place',
            address: location,
            // These are not used to determine the suggested location.
            latitude: 0,
            longitude: 0,
            source: 'user',
          ),
        );

        debugPrint('Added suggested place: $name suggested location - $location');
      }
    }

    debugPrint(
      'Total suggested places: ${suggestions.length}',
    );

    return suggestions;
  }

  Future<void> vote(String placeId) async {
    if (_savingPlaceVote || _closed || _endingPlaceVoting) return;

    final currentUserId = userId;

    if (currentUserId == null) return;

    final isRemovingVote = votedPlaceIds.contains(placeId);

    setState(() {
      _savingPlaceVote = true;

      if (isRemovingVote) {
        votedPlaceIds.remove(placeId);
      } else {
        votedPlaceIds.add(placeId);
      }
    });

    try {
      if (isRemovingVote) {
        await voteRepository.deleteVote(
          gatheringId: gatheringId,
          userId: currentUserId,
          targetId: placeId,
          targetType: 'place',
        );
      } else {
        await voteRepository.saveVote(
          gatheringId: gatheringId,
          userId: currentUserId,
          targetId: placeId,
          targetType: 'place',
        );
      }
    } catch (error) {
      debugPrint('Error saving place vote: $error');

      if (!mounted) return;

      setState(() {
        if (isRemovingVote) {
          votedPlaceIds.add(placeId);
        } else {
          votedPlaceIds.remove(placeId);
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save your vote.')),
      );
    } finally {
      if (mounted) {
        setState(() => _savingPlaceVote = false);
      }
    }
  }

  Future<void> loadUserVote() async {
    final currentUserId = userId;

    if (currentUserId == null) return;

    try {
      final votes = await voteRepository.getVotes(
        gatheringId,
        targetType: 'place',
      );

      final userVotes = votes.where(
        (vote) => vote.userId == currentUserId,
      );

      if (!mounted) return;

      setState(() {
        votedPlaceIds = userVotes.map((vote) => vote.targetId).toSet();
      });

      debugPrint(
        'Loaded voted places: $votedPlaceIds',
      );
    } catch (error) {
      debugPrint('Error loading user votes: $error');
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

  Future<void> _endPlaceVoting() async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('End place voting?'),
      content: const Text('The winning place will be saved and the gathering confirmed. All current participants remain included.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('End Voting'))],
    ));
    if (confirmed != true || !mounted || _endingPlaceVoting) return;
    setState(() => _endingPlaceVoting = true);
    try {
      await _resolveTie((choice) => voteRepository.endPlaceVoting(gatheringId, tieChoiceId: choice));
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _endingPlaceVoting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Place Voting',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [if (_isCreator && !_closed)
          PopupMenuButton<String>(
            enabled: !isLoading && !_savingPlaceVote && !_endingPlaceVoting,
            onSelected: (_) => _endPlaceVoting(),
            itemBuilder: (_) => const [PopupMenuItem(value: 'end', child: Text('End Voting'))],
          )],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recommended for Group',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : errorMessage != null
                  ? Center(
                      child: Text(errorMessage!, textAlign: TextAlign.center),
                    )
                  : ListView.separated(
                      itemCount: places.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return buildPlaceCard(places[index]);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildPlaceCard(Place place) {
    final isVoted = votedPlaceIds.contains(place.placeId);

    final colors = Theme.of(context).colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                child: Icon(Icons.restaurant, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  place.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: place.source == 'user'
                  ? Colors.orange.shade100
                  : Colors.blue.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              place.source == 'user'
                  ? 'Suggested by a user'
                  : 'Recommended by the app',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: place.source == 'user'
                    ? Colors.orange.shade900
                    : Colors.blue.shade900,
              ),
            ),
          ),

          const SizedBox(height: 12),

          _infoRow(Icons.category_outlined, place.category),

          _infoRow(
            Icons.location_on_outlined,
            place.address.isNotEmpty ? place.address : 'Address unavailable',
          ),

          if (place.source != 'user')
            _infoRow(
              Icons.map_outlined,
              '${place.latitude.toStringAsFixed(5)}, '
              '${place.longitude.toStringAsFixed(5)}',
            ),

          if (place.cuisine != null && place.cuisine!.isNotEmpty)
            _infoRow(Icons.restaurant_menu, place.cuisine!),

          if (place.openingHours != null && place.openingHours!.isNotEmpty)
            _infoRow(Icons.access_time, place.openingHours!),

          if (place.phone != null && place.phone!.isNotEmpty)
            _infoRow(Icons.phone_outlined, place.phone!),

          if (place.website != null && place.website!.isNotEmpty)
            _infoRow(Icons.language, place.website!),

          if (place.outdoorSeating)
            _infoRow(Icons.deck_outlined, 'Outdoor seating available'),

          const SizedBox(height: 12),

          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              text: isVoted ? 'Voted' : 'Vote',
              fullWidth: false,
              backgroundColor: isVoted ? colors.primary : colors.secondary,
              onPressed: _savingPlaceVote || _closed || _endingPlaceVoting ? null : () => vote(place.placeId),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: Colors.grey.shade700)),
          ),
        ],
      ),
    );
  }
}