import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class RoomMapScreen extends StatefulWidget {
  const RoomMapScreen({super.key});

  @override
  State<RoomMapScreen> createState() => _RoomMapScreenState();
}

class _RoomMapScreenState extends State<RoomMapScreen> {
  int _minCap = 0;
  String? _amenity;
  bool _feedEnabled = true;

  @override
  void initState() {
    super.initState();
    _initRemoteConfig();
  }

  Future<void> _initRemoteConfig() async {
    final remoteConfig = FirebaseRemoteConfig.instance;
    try {
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: Duration.zero,
        ),
      );
      await remoteConfig.setDefaults(const {'occupancy_feed_enabled': true});
      await remoteConfig.fetchAndActivate();
      if (!mounted) return;
      setState(() {
        _feedEnabled = remoteConfig.getBool('occupancy_feed_enabled');
      });
    } catch (e) {
      debugPrint('Remote Config error: $e');
    }
  }

  void _openRoomDetails(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoomDetailsScreen(roomId: doc.id, room: doc.data()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Room Map')),
      body: Column(
        children: [
          if (!_feedEnabled)
            Container(
              width: double.infinity,
              color: Colors.orange,
              padding: const EdgeInsets.all(8),
              child: const Text(
                'Occupancy feed is currently disabled.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 8,
              children: [
                DropdownButton<int>(
                  value: _minCap,
                  items: const [0, 5, 10, 15]
                      .map(
                        (v) =>
                            DropdownMenuItem(value: v, child: Text('Cap ≥ $v')),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _minCap = v ?? 0;
                    });
                  },
                ),
                DropdownButton<String?>(
                  value: _amenity,
                  hint: const Text('Amenity'),
                  items: const [null, 'outlets', 'whiteboard', 'monitor']
                      .map(
                        (a) => DropdownMenuItem<String?>(
                          value: a,
                          child: Text(a ?? 'Any'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _amenity = v;
                    });
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('rooms')
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return _errorView(
                    'Unable to load rooms.',
                    snap.error.toString(),
                  );
                }
                if (snap.connectionState == ConnectionState.waiting &&
                    !snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snap.hasData || snap.data!.docs.isEmpty) {
                  return const Center(child: Text('No rooms available.'));
                }

                final docs = snap.data!.docs.where((d) {
                  final m = d.data();
                  final capacity = (m['capacity'] as num?)?.toInt() ?? 0;
                  if (capacity < _minCap) return false;
                  if (_amenity != null) {
                    final amenities = m['amenities'] as List<dynamic>? ?? [];
                    if (!amenities.contains(_amenity)) return false;
                  }
                  return true;
                }).toList();

                if (docs.isEmpty) {
                  return const Center(
                    child: Text('No rooms match your filters.'),
                  );
                }

                // Build markers, skipping rooms without valid lat/lng.
                final markers = <Marker>[];
                for (final d in docs) {
                  final m = d.data();
                  final lat = (m['lat'] as num?)?.toDouble();
                  final lng = (m['lng'] as num?)?.toDouble();
                  if (lat == null || lng == null) {
                    debugPrint(
                      'Skipping marker for room "${m['name']}" — missing lat/lng',
                    );
                    continue;
                  }
                  markers.add(
                    Marker(
                      point: LatLng(lat, lng),
                      width: 48,
                      height: 48,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openRoomDetails(context, d),
                        child: const Icon(
                          Icons.location_on,
                          color: Colors.indigo,
                          size: 40,
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    SizedBox(
                      height: 300,
                      child: FlutterMap(
                        options: const MapOptions(
                          initialCenter: LatLng(33.7528, -84.3856),
                          initialZoom: 15,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'focusnflow',
                          ),
                          MarkerLayer(markers: markers),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: docs.map((d) {
                          final m = d.data();
                          final capacity =
                              (m['capacity'] as num?)?.toInt() ?? 0;
                          final occupiedSeats =
                              (m['occupiedSeats'] as num?)?.toInt() ?? 0;
                          final updated = (m['lastUpdated'] as Timestamp?)
                              ?.toDate();
                          final stale =
                              updated == null ||
                              DateTime.now().difference(updated).inMinutes > 30;
                          final status = stale
                              ? 'STALE'
                              : (occupiedSeats >= capacity ? 'FULL' : 'OPEN');

                          return ListTile(
                            leading: const Icon(
                              Icons.meeting_room,
                              color: Colors.indigo,
                            ),
                            title: Text(m['name'] ?? 'Unknown'),
                            subtitle: Text(
                              '${m['building'] ?? 'Unknown building'}'
                              ' • $occupiedSeats/$capacity'
                              ' • $status',
                            ),
                            trailing: Text(
                              updated == null
                                  ? 'Unknown'
                                  : 'Updated ${updated.toLocal()}'
                                        .split('.')
                                        .first,
                              style: const TextStyle(fontSize: 11),
                            ),
                            onTap: () => _openRoomDetails(context, d),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorView(String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class RoomDetailsScreen extends StatefulWidget {
  const RoomDetailsScreen({
    super.key,
    required this.roomId,
    required this.room,
  });

  final String roomId;
  final Map<String, dynamic> room;

  @override
  State<RoomDetailsScreen> createState() => _RoomDetailsScreenState();
}

class _RoomDetailsScreenState extends State<RoomDetailsScreen> {
  bool _booking = false;

  Future<void> _bookRoom() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnack('You must be signed in to book a room.');
      return;
    }

    setState(() => _booking = true);
    try {
      // 1. Reload the user to get the latest emailVerified status
      await user.reload();
      if (!user.emailVerified) {
        _showSnack('Please verify your email address before booking.');
        return;
      }

      // 2. Force refresh the ID token so Firestore sees email_verified: true
      await user.getIdToken(true);

      // 3. Prepare times and write to Firestore
      final now = DateTime.now();
      final start = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
      ).add(const Duration(hours: 1));
      final end = start.add(const Duration(hours: 1));

      await FirebaseFirestore.instance.collection('bookings').add({
        'roomId': widget.roomId,
        'roomName': widget.room['name'] ?? 'Unknown',
        'userId': user.uid,
        'userEmail': user.email,
        'startTime': Timestamp.fromDate(start),
        'endTime': Timestamp.fromDate(end),
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      _showSnack('Booked: ${start.toLocal()} → ${end.toLocal()}');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Booking failed: $e');
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.room;
    final capacity = (m['capacity'] as num?)?.toInt() ?? 0;
    final occupied = (m['occupiedSeats'] as num?)?.toInt() ?? 0;
    final amenities =
        (m['amenities'] as List<dynamic>?)?.cast<String>() ?? const <String>[];

    return Scaffold(
      appBar: AppBar(title: Text(m['name'] ?? 'Room')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            m['name'] ?? 'Unknown',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Text('Building: ${m['building'] ?? 'Unknown'}'),
          const SizedBox(height: 4),
          Text('Occupancy: $occupied / $capacity seats'),
          if (amenities.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Amenities: ${amenities.join(', ')}'),
          ],
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _booking ? null : _bookRoom,
            icon: _booking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.event_available),
            label: Text(_booking ? 'Booking…' : 'Book Room (next hour)'),
          ),
        ],
      ),
    );
  }
}
