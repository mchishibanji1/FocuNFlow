import 'package:flutter/material.dart';

class MessagesScreen extends StatelessWidget {
  final String groupId;
  const MessagesScreen({super.key, required this.groupId});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: Center(child: Text('Chat for $groupId will go here')),
    );
  }
}
