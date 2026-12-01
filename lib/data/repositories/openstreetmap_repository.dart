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

  String _buildQuery({
    required double latitude,
    required double longitude,
    required int radius,
    required List<String> activityTypes,
  }) {
    final tags = <String>{};

    for (final activity in activityTypes) {
      final activityTag = activityTags[activity];

      if (activityTag != null) {
        tags.addAll(activityTag);
      }
    }

    // Fallback if no activity matches the mapping.
    if (tags.isEmpty) {
      tags.add('amenity=restaurant');
    }

    final filters = tags.map((tag) {
      final parts = tag.split('=');
      final key = parts[0];
      final value = parts[1];

      return '''
node["$key"="$value"](around:$radius,$latitude,$longitude);
way["$key"="$value"](around:$radius,$latitude,$longitude);
relation["$key"="$value"](around:$radius,$latitude,$longitude);
''';
    }).join('\n');

    return '''
[out:json][timeout:25];
(
  $filters
);
out center tags;
''';
  }

  Future<List<Place>> searchNearbyPlaces({
    required double latitude,
    required double longitude,
    required List<String> activityTypes,
  }) async {
    final query = _buildQuery(
      latitude: latitude,
      longitude: longitude,
      radius: 1000,
      activityTypes: activityTypes,
    );

    final uri = Uri.https(
      'overpass.kumi.systems',
      '/api/interpreter',
      {'data': query},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'GatherApp/1.0',
      },
    ).timeout(const Duration(seconds: 60));

    debugPrint('Status code: ${response.statusCode}');

    if (response.statusCode != 200) {
      throw Exception(
        'OpenStreetMap error: ${response.statusCode}',
      );
    }

    final json = jsonDecode(response.body);
    final elements = List<dynamic>.from(json['elements'] ?? []);

    return elements.map<Place>(_convertToPlace).toList();
  }

  Future<List<Place>> searchNearbyPlacesFromBackup({
    required double latitude,
    required double longitude,
    required List<String> activityTypes,
  }) async {
    final query = _buildQuery(
      latitude: latitude,
      longitude: longitude,
      radius: 3000,
      activityTypes: activityTypes,
    );

    final uri = Uri.https(
      'overpass-api.de',
      '/api/interpreter',
      {'data': query},
    );

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'GatherApp/1.0',
      },
    ).timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      throw Exception(
        'Backup OpenStreetMap error: ${response.statusCode}',
      );
    }

    final json = jsonDecode(response.body);
    final elements = List<dynamic>.from(json['elements'] ?? []);

    return elements.map<Place>(_convertToPlace).toList();
  }

  Place _convertToPlace(dynamic item) {
    final tags = Map<String, dynamic>.from(
      item['tags'] ?? {},
    );

    final center = item['center'] ?? item;

    final category = _getCategory(tags);

    return Place(
      placeId: item['id'].toString(),
      name: tags['name:en'] ?? tags['name'] ?? 'Unnamed place',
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
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}