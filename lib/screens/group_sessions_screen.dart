import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class GroupSessionsScreen extends StatefulWidget {
  const GroupSessionsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  State<GroupSessionsScreen> createState() => _GroupSessionsScreenState();
}

class _GroupSessionsScreenState extends State<GroupSessionsScreen> {
  final _db = FirebaseFirestore.instance;
  late final String _uid = FirebaseAuth.instance.currentUser!.uid;
  late final _group = _db.collection('groups').doc(widget.groupId);
  late final _profile = _db.collection('users').doc(_uid);
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on FirebaseException catch (error) {
      _message('Could not save session (${error.code}).');
    } on StateError catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _propose() async {
    final proposal = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _SessionProposalDialog(),
    );
    if (proposal == null || !mounted) return;
    await _run(() => _group.collection('sessions').doc().set({
      ...proposal,
      'ownerUid': _uid,
      'revision': 1,
    }));
  }

  Future<void> _accept(QueryDocumentSnapshot<Map<String, dynamic>> shown) async {
    await _run(() => _db.runTransaction((tx) async {
      final session = await tx.get(shown.reference);
      final profile = await tx.get(_profile);
      final data = session.data();
      if (data == null || data['revision'] != shown['revision']) {
        throw StateError('This proposal changed. Open the latest version.');
      }
      final start = (data['start'] as Timestamp).toDate();
      final end = (data['end'] as Timestamp).toDate();
      if (!start.isAfter(DateTime.now())) {
        throw StateError('This session has already started.');
      }

      final bookings = Map<String, dynamic>.from(
        profile.data()?['acceptedGroupSessions'] as Map? ?? {},
      );
      final key = '${widget.groupId}:${shown.id}';
      if (bookings[key]?['revision'] == data['revision']) return;
      for (final entry in bookings.entries) {
        if (entry.key == key) continue;
        final existing = entry.value as Map;
        final existingStart = (existing['start'] as Timestamp).toDate();
        final existingEnd = (existing['end'] as Timestamp).toDate();
        if (start.isBefore(existingEnd) && existingStart.isBefore(end)) {
          throw StateError('This session overlaps an accepted group session.');
        }
      }
      bookings[key] = {
        'start': data['start'],
        'end': data['end'],
        'revision': data['revision'],
      };
      tx.set(_profile, {'acceptedGroupSessions': bookings}, SetOptions(merge: true));
    }));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Group Sessions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _propose,
        icon: const Icon(Icons.add),
        label: const Text('Propose session'),
      ),
      body: StreamBuilder(
        stream: _profile.snapshots(),
        builder: (context, profile) {
          final bookings = profile.data?.data()?['acceptedGroupSessions'] as Map?;
          return StreamBuilder(
            stream: _group.collection('sessions').orderBy('start').snapshots(),
            builder: (context, sessions) {
              if (profile.hasError || sessions.hasError) {
                return const Center(child: Text('Could not load sessions. Check group membership and connection.'));
              }
              if (!sessions.hasData || !profile.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = sessions.data!.docs;
              if (docs.isEmpty) {
                return const Center(child: Text('No sessions proposed yet.'));
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                children: [
                  for (final doc in docs)
                    _sessionTile(context, doc, bookings),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _sessionTile(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    Map? bookings,
  ) {
    final start = (doc['start'] as Timestamp).toDate();
    final end = (doc['end'] as Timestamp).toDate();
    final accepted =
        bookings?['${widget.groupId}:${doc.id}']?['revision'] == doc['revision'];
    final labels = MaterialLocalizations.of(context);
    return ListTile(
      title: Text(doc['title'] as String),
      subtitle: Text(
        '${labels.formatMediumDate(start)} · '
        '${TimeOfDay.fromDateTime(start).format(context)}–'
        '${TimeOfDay.fromDateTime(end).format(context)}',
      ),
      trailing: accepted
          ? const Text('Accepted')
          : TextButton(
              onPressed: _busy || !start.isAfter(DateTime.now()) ? null : () => _accept(doc),
              child: const Text('Accept'),
            ),
    );
  }
}

class _SessionProposalDialog extends StatefulWidget {
  const _SessionProposalDialog();

  @override
  State<_SessionProposalDialog> createState() => _SessionProposalDialogState();
}

class _SessionProposalDialogState extends State<_SessionProposalDialog> {
  final _title = TextEditingController();
  DateTime? _start;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _start ?? now,
      firstDate: DateUtils.dateOnly(now),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start ?? now.add(const Duration(hours: 1))),
    );
    if (time != null && mounted) {
      setState(() => _start = DateTime(date.year, date.month, date.day, time.hour, time.minute));
    }
  }

  void _save() {
    final start = _start;
    final title = _title.text.trim();
    if (title.isEmpty || start == null || !start.isAfter(DateTime.now())) {
      setState(() => _error = 'Enter a title and a future start time.');
      return;
    }
    Navigator.pop(context, {
      'title': title,
      'start': Timestamp.fromDate(start),
      'end': Timestamp.fromDate(start.add(const Duration(minutes: 45))),
    });
  }

  @override
  Widget build(BuildContext context) {
    final start = _start;
    return AlertDialog(
      title: const Text('Propose a 45-minute session'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Session title'),
          ),
          TextButton(
            onPressed: _pickStart,
            child: Text(start == null
                ? 'Choose start'
                : '${MaterialLocalizations.of(context).formatMediumDate(start)} · '
                    '${TimeOfDay.fromDateTime(start).format(context)}'),
          ),
          if (_error != null) Text(_error!),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Propose')),
      ],
    );
  }
}
