import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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
    await remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: Duration.zero,
      ),
    );
    await remoteConfig.setDefaults(const {"occupancy_feed_enabled": true});
    await remoteConfig.fetchAndActivate();
    setState(() {
      _feedEnabled = remoteConfig.getBool('occupancy_feed_enabled');
    });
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
                  items: const [0, 4, 6, 8]
                      .map(
                        (v) =>
                            DropdownMenuItem(value: v, child: Text('Cap ≥ $v')),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _minCap = v ?? 0),
                ),
                DropdownButton<String?>(
                  value: _amenity,
                  hint: const Text('Amenity'),
                  items: const [null, 'outlets', 'whiteboard', 'monitor']
                      .map(
                        (a) =>
                            DropdownMenuItem(value: a, child: Text(a ?? 'Any')),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _amenity = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('rooms')
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snap.data!.docs.where((d) {
                  final m = d.data() as Map<String, dynamic>;
                  if ((m['capacity'] as int) < _minCap) return false;
                  // Safe check for amenities
                  if (_amenity != null) {
                    final amenities = m['amenities'] as List? ?? [];
                    if (!amenities.contains(_amenity)) return false;
                  }
                  return true;
                }).toList();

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
                          MarkerLayer(
                            markers: docs.map((d) {
                              final m = d.data() as Map<String, dynamic>;
                              return Marker(
                                point: LatLng(m['lat'], m['lng']),
                                width: 40,
                                height: 40,
                                child: const Icon(
                                  Icons.location_on,
                                  color: Colors.indigo,
                                  size: 36,
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: docs.map((d) {
                          final m = d.data() as Map<String, dynamic>;
                          final updated = (m['lastUpdated'] as Timestamp?)
                              ?.toDate();
                          final stale =
                              updated == null ||
                              DateTime.now().difference(updated).inMinutes > 30;
                          final status = stale
                              ? 'STALE'
                              : (m['occupiedSeats'] >= m['capacity']
                                    ? 'FULL'
                                    : 'OPEN');

                          return ListTile(
                            title: Text(m['name'] ?? 'Unknown'),
                            subtitle: Text(
                              '${m['building']} • ${m['occupiedSeats']}/${m['capacity']} • $status',
                            ),
                            trailing: Text(
                              updated == null
                                  ? 'unknown'
                                  : 'updated ${updated.toLocal()}'
                                        .split('.')
                                        .first,
                            ),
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
}
