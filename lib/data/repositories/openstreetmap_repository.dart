import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/place_model.dart';

class OpenStreetMapRepository {
  // Names must match the activity names saved in Firestore.
  static const Map<String, List<String>> activityTags = {
    'Restaurant': ['amenity=restaurant'],
    'Cinema': ['amenity=cinema'],
    'Cafe': ['amenity=cafe'],
    'Park': ['leisure=park'],
    'Museum': ['tourism=museum'],
    'Shopping Mall': ['shop=mall'],
    'Bowling': ['leisure=bowling_alley'],
    'Gym': ['leisure=fitness_centre'],
  };

  Future<List<Place>> searchNearbyPlaces({
    required double latitude,
    required double longitude,
    required List<String> activityTypes,
  }) async {
    final results = <Place>[];

    for (final activity in activityTypes) {
      final tags = activityTags[activity] ?? ['amenity=restaurant'];

      final filters = tags.map((tag) {
        final parts = tag.split('=');
        final key = parts[0];
        final value = parts[1];

        return '''
node["$key"="$value"](around:1000,$latitude,$longitude);
way["$key"="$value"](around:1000,$latitude,$longitude);
relation["$key"="$value"](around:1000,$latitude,$longitude);
''';
      }).join('\n');

      final query = '''
[out:json][timeout:25];
(
  $filters
);
out center;
''';

      final uri = Uri.https(
        'ovp.dresel.systems',
        '/api-as/interpreter',
        {'data': query},
      );

      try {
        final response = await http
            .get(
              uri,
              headers: {
                'Accept': 'application/json',
                'User-Agent': 'GatherApp/1.0',
              },
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode != 200) {
          debugPrint(
            'OpenStreetMap error: ${response.statusCode}',
          );
          debugPrint(response.body);

          throw Exception(
            'OpenStreetMap request failed: ${response.statusCode}',
          );
        }

        final body = response.body.trim();

        if (!body.startsWith('{')) {
          debugPrint('OpenStreetMap returned non-JSON data:');
          debugPrint(body);

          throw const FormatException(
            'OpenStreetMap returned an invalid response.',
          );
        }

        final json = jsonDecode(body);
        final elements = List<dynamic>.from(
          json['elements'] ?? [],
        );

        results.addAll(
          elements
              .take(3)
              .map<Place>(_convertToPlace),
        );
      } catch (error) {
        debugPrint(
          'Could not load $activity places: $error',
        );

        // Allow PlaceVotingScreen to use the backup server.
        rethrow;
      }
    }

    return results;
  }

  Future<List<Place>> searchNearbyPlacesFromBackup({
    required double latitude,
    required double longitude,
    required List<String> activityTypes,
  }) async {
    final results = <Place>[];

    for (final activity in activityTypes) {
      final tags = activityTags[activity] ?? ['amenity=restaurant'];

      final filters = tags.map((tag) {
        final parts = tag.split('=');
        final key = parts[0];
        final value = parts[1];

        return '''
node["$key"="$value"](around:3000,$latitude,$longitude);
way["$key"="$value"](around:3000,$latitude,$longitude);
relation["$key"="$value"](around:3000,$latitude,$longitude);
''';
      }).join('\n');

      final query = '''
[out:json][timeout:25];
(
  $filters
);
out center;
''';

      final uri = Uri.https(
        'overpass.private.coffee',
        '/api/interpreter',
        {'data': query},
      );

      final response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'User-Agent': 'GatherApp/1.0',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        debugPrint(
          'Backup OpenStreetMap error: '
          '${response.statusCode}',
        );
        debugPrint(response.body);

        throw Exception(
          'Backup OpenStreetMap request failed: '
          '${response.statusCode}',
        );
      }

      final body = response.body.trim();

      if (!body.startsWith('{')) {
        debugPrint(
          'Backup server returned non-JSON data:',
        );
        debugPrint(body);

        throw const FormatException(
          'Backup OpenStreetMap server returned '
          'an invalid response.',
        );
      }

      final json = jsonDecode(body);
      final elements = List<dynamic>.from(
        json['elements'] ?? [],
      );

      results.addAll(
        elements
            .take(3)
            .map<Place>(_convertToPlace),
      );
    }

    return results;
  }

  Place _convertToPlace(dynamic item) {
    final tags = Map<String, dynamic>.from(
      item['tags'] ?? {},
    );

    final center = item['center'] ?? item;
    final category = _getCategory(tags);

    return Place(
      placeId: item['id'].toString(),
      name: tags['name:en'] ??
          tags['name'] ??
          'Unnamed place',
      category: category,
      address: [
        tags['addr:housenumber'],
        tags['addr:street'],
        tags['addr:city'],
      ].whereType<String>().join(', '),
      cuisine: tags['cuisine'],
      openingHours: tags['opening_hours'],
      phone: tags['phone'],
      website: tags['website'],
      latitude: (center['lat'] as num?)?.toDouble() ?? 0.0,
      longitude: (center['lon'] as num?)?.toDouble() ?? 0.0,
      outdoorSeating: tags['outdoor_seating'] == 'yes',
      source: 'app',
    );
  }

  String _getCategory(Map<String, dynamic> tags) {
    if (tags['amenity'] != null) {
      return _formatCategory(tags['amenity'].toString());
    }

    if (tags['leisure'] != null) {
      return _formatCategory(tags['leisure'].toString());
    }

    if (tags['tourism'] != null) {
      return _formatCategory(tags['tourism'].toString());
    }

    if (tags['shop'] != null) {
      return _formatCategory(tags['shop'].toString());
    }

    return 'Place';
  }

  String _formatCategory(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}'
                  '${word.substring(1)}',
        )
        .join(' ');
  }
}