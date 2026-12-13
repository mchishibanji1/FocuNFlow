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

  Future<void> _revise(QueryDocumentSnapshot<Map<String, dynamic>> shown) async {
    final proposal = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _SessionProposalDialog(
        existingTitle: shown['title'] as String,
        existingStart: (shown['start'] as Timestamp).toDate(),
      ),
    );
    if (proposal == null || !mounted) return;
    await _run(() => _db.runTransaction((tx) async {
      final current = (await tx.get(shown.reference)).data();
      if (current == null ||
          current['ownerUid'] != _uid ||
          current['revision'] != shown['revision']) {
        throw StateError('This proposal changed. Open the latest version.');
      }
      if (!(current['start'] as Timestamp).toDate().isAfter(DateTime.now())) {
        throw StateError('A session that already started cannot be revised.');
      }
      if (proposal['start'] == current['start']) {
        throw StateError('Choose a different start time.');
      }
      tx.update(shown.reference, {
        ...proposal,
        'revision': (current['revision'] as int) + 1,
      });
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
    final priorResponse = bookings?['${widget.groupId}:${doc.id}'] as Map?;
    final revision = doc['revision'] as int;
    final accepted = priorResponse?['revision'] == revision;
    final upcoming = start.isAfter(DateTime.now());
    final labels = MaterialLocalizations.of(context);
    return ListTile(
      title: Text(doc['title'] as String),
      subtitle: Text(
        '${labels.formatMediumDate(start)} · '
        '${TimeOfDay.fromDateTime(start).format(context)}–'
        '${TimeOfDay.fromDateTime(end).format(context)}'
        '${revision > 1 ? '\nTime updated · Revision $revision' : ''}'
        '${priorResponse != null && !accepted ? '\nAccept the new time again.' : ''}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (accepted)
            const Text('Accepted')
          else
            TextButton(
              onPressed: _busy || !upcoming ? null : () => _accept(doc),
              child: const Text('Accept'),
            ),
          if (doc['ownerUid'] == _uid && upcoming)
            IconButton(
              tooltip: 'Change session time',
              onPressed: _busy ? null : () => _revise(doc),
              icon: const Icon(Icons.edit_calendar_outlined),
            ),
        ],
      ),
    );
  }
}

class _SessionProposalDialog extends StatefulWidget {
  const _SessionProposalDialog({this.existingTitle, this.existingStart});

  final String? existingTitle;
  final DateTime? existingStart;

  @override
  State<_SessionProposalDialog> createState() => _SessionProposalDialogState();
}

class _SessionProposalDialogState extends State<_SessionProposalDialog> {
  late final _title = TextEditingController(text: widget.existingTitle);
  late DateTime? _start = widget.existingStart;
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
      title: Text(widget.existingStart == null
          ? 'Propose a 45-minute session'
          : 'Change session time'),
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
        FilledButton(onPressed: _save, child: Text(widget.existingStart == null ? 'Propose' : 'Save')),
      ],
    );
  }
}
