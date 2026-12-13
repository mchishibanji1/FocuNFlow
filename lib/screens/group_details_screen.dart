import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'messages_screen.dart';
import 'group_sessions_screen.dart';
import 'shared_focus_timer_screen.dart';

class GroupDetailsScreen extends StatelessWidget {
  final String groupId;
  const GroupDetailsScreen({super.key, required this.groupId});

  Future<void> _leaveGroup(BuildContext context) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance.collection('groups').doc(groupId).update({
      'memberIds': FieldValue.arrayRemove([uid]),
    });
    if (context.mounted) Navigator.pop(context); // Go back to groups list
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(groupId)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MessagesScreen(groupId: groupId),
                ),
              ),
              child: const Text('Open Messages'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => GroupSessionsScreen(groupId: groupId)),
              ),
              child: const Text('Open Sessions'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SharedFocusTimerScreen(groupId: groupId)),
              ),
              child: const Text('Shared Focus Timer'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _leaveGroup(context),
              child: const Text('Leave Group'),
            ),
          ],
        ),
      ),
    );
  }
}
