import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Добавили импорт Auth
import 'package:flutter/material.dart';
import '../client/admin_home.dart'; 

class AdminStartScreen extends StatelessWidget {
  const AdminStartScreen({super.key});

  // Функция выхода
  void _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    // Обычно после этого StreamBuilder в main.dart сам перекинет на экран логина
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF202124),
        title: const Text('Комплексы', style: TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: true,
        // ДОБАВИЛИ КНОПКУ ВЫХОДА ТУТ
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () => _showLogoutDialog(context),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'client')
            .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return Center(child: Text('Ошибка: ${snap.error}'));

          final docs = snap.data?.docs ?? [];
          final complexes = <String>{};
          for (final d in docs) {
            final data = (d.data() as Map<String, dynamic>?) ?? {};
            final name = (data['complexName'] ?? '').toString().trim();
            if (name.isNotEmpty) complexes.add(name);
          }

          final list = complexes.toList()..sort();
          if (list.isEmpty) return _buildEmptyState();

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (context, i) => _ComplexCard(complexName: list[i]),
          );
        },
      ),
    );
  }

  // Диалог подтверждения выхода
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Выход'),
        content: const Text('Вы уверены, что хотите выйти из системы?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _logout(context);
            },
            child: const Text('Выйти', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.apartment_rounded, size: 84, color: Colors.grey[200]),
          const SizedBox(height: 16),
          Text('Комплексов пока нет', style: TextStyle(color: Colors.grey[500], fontSize: 16)),
        ],
      ),
    );
  }
}

// Виджет карточки оставляем без изменений (как в предыдущем ответе)
class _ComplexCard extends StatelessWidget {
  final String complexName;
  const _ComplexCard({required this.complexName});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('requests')
          .where('complexName', isEqualTo: complexName)
          .snapshots(),
      builder: (context, snap) {
        int n = 0; int p = 0; int d = 0;

        if (snap.hasData) {
          for (final doc in snap.data!.docs) {
            final s = doc['status'] ?? 'new';
            if (s == 'new') n++;
            else if (s == 'in_progress') p++;
            else if (s == 'done') d++;
          }
        }

        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AdminHome(complexFilter: complexName)),
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.apartment_rounded, color: Colors.blue.shade700, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(complexName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          _statChip('Новых: $n', Colors.orange, n > 0),
                          _statChip('В работе: $p', Colors.blue, p > 0),
                          _statChip('Готово: $d', Colors.green, d > 0),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.black26),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statChip(String text, Color color, bool hasData) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: hasData ? color.withOpacity(0.1) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: hasData ? color.withOpacity(0.8) : Colors.grey.shade400,
        ),
      ),
    );
  }
}