import 'dart:math';

typedef StudyTask = ({String title, int due, int minutes});
typedef StudyBlock = ({int day, int start, int end});
typedef StudySession = ({String title, int day, int start, int end});

class StudyPlan {
  StudyPlan(this.sessions, this.unscheduled, this.spread);

  final List<StudySession> sessions;
  final List<StudyTask> unscheduled;
  final int spread;

  int get unscheduledMinutes =>
      unscheduled.fold(0, (sum, task) => sum + task.minutes);
}

int _start(StudyBlock block) => block.day * 1440 + block.start;

int _available(StudyBlock block, StudyTask task) =>
    max(0, min(block.end, task.due - block.day * 1440) - block.start);

StudyPlan buildStudyPlan(
  List<StudyTask> tasks,
  List<StudyBlock> availability, {
  required bool balanced,
}) {
  final sorted = [...availability]
    ..sort((a, b) => _start(a).compareTo(_start(b)));
  final blocks = <StudyBlock>[];
  for (final block in sorted) {
    if (block.start >= block.end) continue;
    if (blocks.isNotEmpty &&
        blocks.last.day == block.day &&
        blocks.last.end >= block.start) {
      final previous = blocks.removeLast();
      blocks.add((
        day: previous.day,
        start: previous.start,
        end: max(previous.end, block.end),
      ));
    } else {
      blocks.add(block);
    }
  }

  final dailyMinutes = {for (final block in blocks) block.day: 0};
  final pending = [...tasks];
  final sessions = <StudySession>[];
  final unscheduled = <StudyTask>[];

  int slack(StudyTask task) =>
      blocks.fold(0, (sum, block) => sum + _available(block, task)) -
      task.minutes;

  while (pending.isNotEmpty) {
    pending.sort((a, b) {
      final priority = balanced ? slack(a).compareTo(slack(b)) : 0;
      return priority == 0 ? a.due.compareTo(b.due) : priority;
    });
    final task = pending.removeAt(0);
    var remaining = task.minutes;
    while (remaining > 0) {
      var selected = -1;
      for (var i = 0; i < blocks.length; i++) {
        final block = blocks[i];
        if (_available(block, task) <= 0) continue;
        if (selected == -1 ||
            (balanced &&
                dailyMinutes[block.day]! < dailyMinutes[blocks[selected].day]!)) {
          selected = i;
        }
      }
      if (selected == -1) break;
      final block = blocks[selected];
      final length = min(45, min(remaining, _available(block, task)));
      final end = block.start + length;
      sessions.add((title: task.title, day: block.day, start: block.start, end: end));
      blocks[selected] = (day: block.day, start: end, end: block.end);
      dailyMinutes[block.day] = dailyMinutes[block.day]! + length;
      remaining -= length;
    }
    if (remaining > 0) {
      unscheduled.add((title: task.title, due: task.due, minutes: remaining));
    }
  }
  sessions.sort((a, b) =>
      (a.day * 1440 + a.start).compareTo(b.day * 1440 + b.start));
  final totals = dailyMinutes.values;
  final spread = totals.isEmpty ? 0 : totals.reduce(max) - totals.reduce(min);
  return StudyPlan(sessions, unscheduled, spread);
}
