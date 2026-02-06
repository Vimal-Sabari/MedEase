import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

const String mapboxAccessToken = '<Don\'t Copy Bruhh\!\!, Put your own key na>';

const String mapboxStyle = 'mapbox/streets-v11';

const Color textDark = Color(0xFF0F172A);
const Color textMedium = Color(0xFF6B7280);

class HospitalsScreen extends StatefulWidget {
  const HospitalsScreen({super.key});

  @override
  State<HospitalsScreen> createState() => _HospitalsScreenState();
}

class _HospitalsScreenState extends State<HospitalsScreen> {
  Position? _currentPosition;
  bool _loading = true;
  String? _error;
  List<_Hospital> _hospitals = [];

  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _initLocationAndFetch();
  }

  Future<void> _initLocationAndFetch() async {
    // This check ensures we don't call setState on a widget that is no longer in the tree.
    if (!mounted) return;

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        setState(() {
          _error =
          'Location permissions are denied. Please enable them in settings.';
          _loading = false;
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;
      setState(() {
        _currentPosition = pos;
      });

      await _fetchNearbyHospitals(pos.latitude, pos.longitude);
    } catch (e, st) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to get location or fetch hospitals: $e';
        _loading = false;
      });
      debugPrint('$st');
    }
  }

  Future<void> _fetchNearbyHospitals(double lat, double lon) async {
    if (!mounted) return;

    try {
      setState(() {
        _loading = true;
        _error = null;
      });

      // Overpass API query: Find hospitals within 5km of user location
      final overpassQuery =
      '''
[out:json][timeout:25];
(
  node["amenity"="hospital"](around:5000,$lat,$lon);
  way["amenity"="hospital"](around:5000,$lat,$lon);
  relation["amenity"="hospital"](around:5000,$lat,$lon);
);
out center;
''';

      final uri = Uri.parse('https://overpass-api.de/api/interpreter');

      final res = await http.post(uri, body: {'data': overpassQuery});

      if (res.statusCode != 200) {
        throw Exception('Overpass API error ${res.statusCode}: ${res.body}');
      }

      final body = json.decode(res.body) as Map<String, dynamic>;
      final List elements = body['elements'] ?? [];

      if (elements.isEmpty) {
        if (!mounted) return;
        setState(() {
          _hospitals = [];
          _loading = false;
          _error = 'No nearby hospitals found in your area.';
        });
        return;
      }

      const Distance distanceCalc = Distance();

      final hospitals = elements.map<_Hospital>((e) {
        double hLat;
        double hLon;

        // Nodes have lat/lon directly, ways/relations use center
        if (e['type'] == 'node') {
          hLat = (e['lat'] as num).toDouble();
          hLon = (e['lon'] as num).toDouble();
        } else {
          final center = e['center'];
          hLat = (center['lat'] as num).toDouble();
          hLon = (center['lon'] as num).toDouble();
        }

        final String name =
        (e['tags']?['name'] ?? 'Unnamed Hospital') as String;

        final meters = distanceCalc(LatLng(lat, lon), LatLng(hLat, hLon));
        final double miles = meters / 1609.344;

        return _Hospital(
          name: name,
          address: name, // Overpass doesn’t provide full address reliably
          latitude: hLat,
          longitude: hLon,
          distanceMeters: meters,
          distanceMiles: miles,
        );
      }).toList();

      hospitals.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));

      if (!mounted) return;
      setState(() {
        _hospitals = hospitals;
        _loading = false;
      });

      if (_currentPosition != null) {
        _mapController.move(
          LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          13,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error fetching hospitals: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openGoogleMapsDirections(
      double destLat,
      double destLon,
      String name,
      ) async {
    // 1. Try the Google Maps app directly
    final googleMapsAppUri = Uri.parse('google.navigation:q=$destLat,$destLon&mode=d');

    // 2. Fallback to browser if app cannot be opened
    final googleMapsWebUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$destLat,$destLon',
    );

    try {
      if (await canLaunchUrl(googleMapsAppUri)) {
        await launchUrl(googleMapsAppUri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback to web
        await launchUrl(googleMapsWebUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nearest Hospitals',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: textMedium,
              ),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                height: 220,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: _buildMapArea(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_loading) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.0),
                  child: CircularProgressIndicator(),
                ),
              ),
            ] else if (_error != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Column(
                  children: _hospitals.map((h) {
                    final distanceText =
                        '${h.distanceMiles.toStringAsFixed(1)} mi away';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: _buildHospitalCard(h, distanceText),
                    );
                  }).toList(),
                ),
              ),
              if (_hospitals.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.0),
                  child: Center(
                    child: Text(
                      'No nearby hospitals found.',
                      style: TextStyle(color: textMedium),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMapArea() {
    if (_currentPosition == null) {
      return const Center(
        child: Text('[Map is loading...]', style: TextStyle(color: textMedium)),
      );
    }

    final userLat = _currentPosition!.latitude;
    final userLon = _currentPosition!.longitude;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: LatLng(userLat, userLon),
        initialZoom: 13.0,
      ),
      children: [
        TileLayer(
          urlTemplate:
          'https://api.mapbox.com/styles/v1/{id}/tiles/{z}/{x}/{y}?access_token={accessToken}',
          additionalOptions: const {
            'accessToken': mapboxAccessToken,
            'id': mapboxStyle,
          },
        ),
        MarkerLayer(
          markers: [
            Marker(
              width: 48,
              height: 48,
              point: LatLng(userLat, userLon),
              child: const Icon(
                Icons.my_location,
                color: Colors.blue,
                size: 24,
              ),
            ),
            ..._hospitals.map(
                  (h) => Marker(
                width: 36,
                height: 36,
                point: LatLng(h.latitude, h.longitude),
                child: const Icon(
                  Icons.local_hospital,
                  color: Colors.red,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHospitalCard(_Hospital hospital, String distanceText) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hospital.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    distanceText,
                    style: const TextStyle(fontSize: 14, color: textMedium),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hospital.address,
                    style: const TextStyle(fontSize: 12, color: textMedium),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: () {
                _openGoogleMapsDirections(
                  hospital.latitude,
                  hospital.longitude,
                  hospital.name,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade50,
                foregroundColor: Colors.blue.shade600,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: const Text('Directions'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hospital {
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final double distanceMiles;

  _Hospital({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.distanceMiles,
  });
}
