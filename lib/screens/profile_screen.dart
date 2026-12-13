import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _courseCtrl = TextEditingController();
  final _availCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final uid = FirebaseAuth.instance.currentUser!.uid;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    if (doc.exists) {
      _courseCtrl.text = doc.data()?['courses'] ?? '';
      _availCtrl.text = doc.data()?['availability'] ?? '';
      _contactCtrl.text = doc.data()?['contactPrefs'] ?? '';
    }
    setState(() => _isLoading = false);
  }

  Future<void> _save() async {
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'email': FirebaseAuth.instance.currentUser!.email,
      'courses': _courseCtrl.text,
      'availability': _availCtrl.text,
      'contactPrefs': _contactCtrl.text,
    }, SetOptions(merge: true));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved!')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _courseCtrl,
              decoration: const InputDecoration(
                labelText: 'My Courses (e.g., CSC 4360)',
              ),
            ),
            TextField(
              controller: _availCtrl,
              decoration: const InputDecoration(
                labelText: 'Weekly Availability (e.g., Mon 2-4pm)',
              ),
            ),
            TextField(
              controller: _contactCtrl,
              decoration: const InputDecoration(
                labelText: 'Contact Preferences (e.g., Discord)',
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _save, child: const Text('Save Profile')),
            const SizedBox(height: 40),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => FirebaseAuth.instance.signOut(),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
