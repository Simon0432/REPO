import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_screen.dart';
import 'screens/client/client_home.dart';
import 'screens/watcher/watcher_home.dart';
import 'screens/admin/admin_start_screen.dart';

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  Future<String> _getRole(String uid) async {
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    return (doc.data()?['role'] as String?) ?? 'client';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        final user = snap.data;

        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (user == null) {
          return const AuthScreen();
        }

        return FutureBuilder<String>(
          future: _getRole(user.uid),
          builder: (context, roleSnap) {
            if (roleSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final role = roleSnap.data ?? 'client';

            if (role == 'admin') return const AdminStartScreen(); // ✅ тут
            if (role == 'watcher') return const WatcherHome();

            return const ClientHome();
          },
        );
      },
    );
  }
}
