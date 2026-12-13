import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'group_details_screen.dart';

class CourseGroupsScreen extends StatelessWidget {
  const CourseGroupsScreen({super.key});

  Future<void> _join(String groupId, BuildContext context) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ref = FirebaseFirestore.instance.collection('groups').doc(groupId);

    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final members = List<String>.from(snap['memberIds'] as List);
        final capacity = snap['capacity'] as int;

        if (members.contains(uid)) return;
        if (members.length >= capacity) throw 'Group is full';

        members.add(uid);
        tx.update(ref, {'memberIds': members});
      });
    } catch (e) {
      if (context.mounted) {
        // THIS IS THE NEW POPUP CODE
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Cannot Join'),
            content: Text('$e'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Course Groups')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('groups').snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            children: snap.data!.docs.map((d) {
              final m = d.data() as Map<String, dynamic>;
              final members = (m['memberIds'] as List).length;
              return ListTile(
                title: Text(m['courseId'] ?? ''),
                subtitle: Text(
                  '${m['name']} • $members/${m['capacity']} members',
                ),
                trailing: ElevatedButton(
                  onPressed: () => _join(d.id, context),
                  child: const Text('Join'),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GroupDetailsScreen(groupId: d.id),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
