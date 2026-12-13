import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class SharedFocusTimerScreen extends StatefulWidget {
  const SharedFocusTimerScreen({super.key, required this.groupId});

  final String groupId;

  @override
  State<SharedFocusTimerScreen> createState() => _SharedFocusTimerScreenState();
}

class _SharedFocusTimerScreenState extends State<SharedFocusTimerScreen> {
  static const _duration = Duration(minutes: 25);
  late final _ref = FirebaseFirestore.instance
      .collection('groups')
      .doc(widget.groupId)
      .collection('focus')
      .doc('shared');
  late final _stream = _ref.snapshots(includeMetadataChanges: true);
  Timer? _ticker;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  int _remaining(Map<String, dynamic>? data) {
    if (data == null) return _duration.inMilliseconds;
    final remaining = data['remainingMs'] as int;
    final updatedAt = data['updatedAt'] as Timestamp?;
    if (data['running'] != true || updatedAt == null) return remaining;
    final elapsed = DateTime.now().difference(updatedAt.toDate()).inMilliseconds;
    return max(0, remaining - max(0, elapsed));
  }

  Future<void> _update({
    required Map<String, dynamic>? visible,
    required bool running,
    required bool restart,
  }) async {
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final current = (await transaction.get(_ref)).data();
        if (current?['updatedAt'] != visible?['updatedAt'] ||
            current?['running'] != visible?['running']) {
          throw StateError('Another member changed the timer. Try again.');
        }
        final remaining = restart ? _duration.inMilliseconds : _remaining(current);
        if (remaining <= 0) {
          throw StateError('This timer finished. Start a new timer.');
        }
        transaction.set(_ref, {
          'running': running,
          'remainingMs': remaining,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on StateError catch (error) {
      _showError('${error.message}');
    } on FirebaseException catch (error) {
      _showError('Could not update the timer (${error.code}).');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shared Focus Timer')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load the timer. Check group access.'),
            );
          }
          final document = snapshot.data;
          if (document == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = document.data();
          final remaining = _remaining(data);
          final seconds = (remaining + 999) ~/ 1000;
          final time = '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
              '${(seconds % 60).toString().padLeft(2, '0')}';
          final restart = data == null || remaining == 0;
          final running = !restart && data?['running'] == true;
          final cached = document.metadata.isFromCache;
          final disabled = cached || _saving || document.metadata.hasPendingWrites;
          final action = restart ? 'Start' : (running ? 'Pause' : 'Resume');
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: Theme.of(context).textTheme.displayLarge),
                const SizedBox(height: 12),
                if (cached) const Text('Reconnecting to the shared timer…'),
                FilledButton(
                  onPressed: disabled
                      ? null
                      : () => _update(
                            visible: data,
                            running: !running,
                            restart: restart,
                          ),
                  child: Text(action),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
