import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../planner/study_scheduler.dart';

const _tasks = 'plannerTasks';
const _blocks = 'plannerAvailability';

int _day(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

String _date(int day) => DateTime.fromMillisecondsSinceEpoch(
      day * Duration.millisecondsPerDay,
      isUtc: true,
    ).toIso8601String().split('T').first;

String _time(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class StudyPlannerScreen extends StatelessWidget {
  const StudyPlannerScreen({super.key});

  Future<void> _write(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> profile,
    String field,
    Map<String, dynamic> entry, {
    bool remove = false,
  }) async {
    try {
      await profile.set({
        field: remove
            ? FieldValue.arrayRemove([entry])
            : FieldValue.arrayUnion([entry]),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save planner changes (${error.code}).')),
        );
      }
    }
  }

  Future<void> _add(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> profile, {
    required bool task,
  }) async {
    final entry = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _PlannerEntryDialog(task: task),
    );
    if (entry != null && context.mounted) {
      await _write(context, profile, task ? _tasks : _blocks, entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Center(child: Text('Sign in to use the study planner.'));
    }
    final profile = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return Scaffold(
      appBar: AppBar(title: const Text('Study Planner')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: profile.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load your study planner.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!.data() ?? {};
          final taskEntries = (data[_tasks] as List? ?? []).cast<Map<String, dynamic>>();
          final blockEntries = (data[_blocks] as List? ?? []).cast<Map<String, dynamic>>();
          final tasks = taskEntries.map((entry) => (
                title: entry['title'] as String,
                due: entry['due'] as int,
                minutes: entry['minutes'] as int,
              )).toList();
          final blocks = blockEntries.map((entry) => (
                day: entry['day'] as int,
                start: entry['start'] as int,
                end: entry['end'] as int,
              )).toList();
          final now = DateTime.now();
          final today = _day(now);
          final currentMinute = now.hour * 60 + now.minute;
          final upcoming = [
            for (final block in blocks)
              if (block.day > today ||
                  (block.day == today && block.end > currentMinute))
                (
                  day: block.day,
                  start: block.day == today && block.start < currentMinute
                      ? currentMinute
                      : block.start,
                  end: block.end,
                ),
          ];
          final balanced = buildStudyPlan(tasks, upcoming, balanced: true);
          final baseline = buildStudyPlan(tasks, upcoming, balanced: false);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OutlinedButton(
                onPressed: () => _add(context, profile, task: true),
                child: const Text('Add assignment'),
              ),
              for (var i = 0; i < tasks.length; i++)
                ListTile(
                  title: Text(tasks[i].title),
                  subtitle: Text(
                    '${_date(tasks[i].due ~/ 1440)} at ${_time(tasks[i].due % 1440)}'
                    ' · ${tasks[i].minutes} min',
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove assignment',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _write(context, profile, _tasks, taskEntries[i], remove: true),
                  ),
                ),
              OutlinedButton(
                onPressed: () => _add(context, profile, task: false),
                child: const Text('Add availability'),
              ),
              for (var i = 0; i < blocks.length; i++)
                ListTile(
                  title: Text(_date(blocks[i].day)),
                  subtitle: Text('${_time(blocks[i].start)}–${_time(blocks[i].end)}'),
                  trailing: IconButton(
                    tooltip: 'Remove availability',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _write(context, profile, _blocks, blockEntries[i], remove: true),
                  ),
                ),
              if (tasks.isEmpty || upcoming.isEmpty)
                Text(tasks.isEmpty
                    ? 'Add an assignment to see a study plan.'
                    : 'Add a future study availability block.'),
              _PlanSummary(label: 'Balanced', plan: balanced),
              _PlanSummary(label: 'Deadline First', plan: baseline),
            ],
          );
        },
      ),
    );
  }
}

class _PlanSummary extends StatelessWidget {
  const _PlanSummary({required this.label, required this.plan});

  final String label;
  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      initiallyExpanded: label == 'Balanced',
      title: Text(label),
      subtitle: Text('Workload spread: ${plan.spread} min · '
          'Unscheduled: ${plan.unscheduled.length} task(s), ${plan.unscheduledMinutes} min'),
      children: [
        for (final session in plan.sessions)
          ListTile(
            title: Text(session.title),
            subtitle: Text('${_date(session.day)} · '
                '${_time(session.start)}–${_time(session.end)}'),
          ),
        for (final task in plan.unscheduled)
          ListTile(title: Text('${task.title} · ${task.minutes} min unscheduled')),
      ],
    );
  }
}

class _PlannerEntryDialog extends StatefulWidget {
  const _PlannerEntryDialog({required this.task});

  final bool task;

  @override
  State<_PlannerEntryDialog> createState() => _PlannerEntryDialogState();
}

class _PlannerEntryDialogState extends State<_PlannerEntryDialog> {
  final _form = GlobalKey<FormState>();
  var _dateValue = DateTime.now();
  var _start = const TimeOfDay(hour: 14, minute: 0);
  var _end = const TimeOfDay(hour: 15, minute: 0);
  var _title = '';
  var _minutes = 30;
  String? _error;

  int _minute(TimeOfDay time) => time.hour * 60 + time.minute;

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    return AlertDialog(
      title: Text(task ? 'Add assignment' : 'Add availability'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (task) ...[
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Assignment title'),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Enter a title.' : null,
                  onSaved: (value) => _title = value!.trim(),
                ),
                TextFormField(
                  initialValue: '30',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Estimated minutes'),
                  validator: (value) =>
                      (int.tryParse(value ?? '') ?? 0) < 1 ? 'Enter positive minutes.' : null,
                  onSaved: (value) => _minutes = int.parse(value!),
                ),
              ],
              TextButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: _dateValue,
                    firstDate: DateUtils.dateOnly(now),
                    lastDate: DateTime(now.year + 2, 12, 31),
                  );
                  if (selected != null && mounted) {
                    setState(() => _dateValue = selected);
                  }
                },
                child: Text(_date(_day(_dateValue))),
              ),
              if (!task)
                TextButton(
                  onPressed: () => _pickTime(start: true),
                  child: Text('Start: ${_start.format(context)}'),
                ),
              TextButton(
                onPressed: () => _pickTime(start: false),
                child: Text('${task ? 'Deadline' : 'End'}: ${_end.format(context)}'),
              ),
              if (_error != null) Text(_error!),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }

  Future<void> _pickTime({required bool start}) async {
    final selected = await showTimePicker(context: context, initialTime: start ? _start : _end);
    if (selected == null || !mounted) return;
    setState(() {
      if (start) {
        _start = selected;
      } else {
        _end = selected;
      }
      _error = null;
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    final day = _day(_dateValue);
    final end = _minute(_end);
    if (!widget.task && _minute(_start) >= end) {
      setState(() => _error = 'End time must be after start time.');
      return;
    }
    if (widget.task) {
      Navigator.pop(context, {'title': _title, 'due': day * 1440 + end, 'minutes': _minutes});
    } else {
      Navigator.pop(context, {'day': day, 'start': _minute(_start), 'end': end});
    }
  }
}
