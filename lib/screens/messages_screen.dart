import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MessagesScreen extends StatefulWidget {
  final String groupId;
  const MessagesScreen({super.key, required this.groupId});
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _ctrl = TextEditingController();

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    // This ID ensures if we are offline, it retries with the SAME id and doesn't duplicate
    final id = '${uid}_${DateTime.now().microsecondsSinceEpoch}';
    _ctrl.clear();

    await FirebaseFirestore.instance
        .collection('groups')
        .doc(widget.groupId)
        .collection('messages')
        .doc(id)
        .set({
          'authorId': uid,
          'text': text,
          'createdAt': FieldValue.serverTimestamp(),
          'deleted': false,
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('groups')
                  .doc(widget.groupId)
                  .collection('messages')
                  .orderBy('createdAt')
                  .orderBy(FieldPath.documentId)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData)
                  return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs;
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final m = docs[i].data() as Map<String, dynamic>;
                    final deleted = m['deleted'] == true;
                    return ListTile(
                      title: Text(
                        deleted ? 'Message deleted' : (m['text'] ?? ''),
                      ),
                      subtitle: Text(m['authorId']),
                      trailing:
                          !deleted &&
                              m['authorId'] ==
                                  FirebaseAuth.instance.currentUser!.uid
                          ? IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () =>
                                  docs[i].reference.update({'deleted': true}),
                            )
                          : null,
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    decoration: const InputDecoration(hintText: 'Type message'),
                  ),
                ),
                IconButton(icon: const Icon(Icons.send), onPressed: _send),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
