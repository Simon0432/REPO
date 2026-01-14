import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'complex_tasks_screen.dart';

class WatcherHome extends StatelessWidget {
  const WatcherHome({super.key});

  // Стрим для получения уникальных названий комплексов
  Stream<List<String>> _complexesStream() {
    return FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'client')
        .snapshots()
        .map((snap) {
      final set = <String>{};
      for (final d in snap.docs) {
        final name = (d.data()['complexName'] ?? '').toString().trim();
        if (name.isNotEmpty) set.add(name);
      }
      final list = set.toList();
      list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return list;
    });
  }

  // Стрим для общей статистики всех заявок в работе
  Stream<int> _totalInProgressStream() {
    return FirebaseFirestore.instance
        .collection('requests')
        .where('status', isEqualTo: 'in_progress')
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5), // Более мягкий фон
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: false,
        title: const Text('Смотритель', 
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -0.5)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Блок статистики (Дашборд)
          SliverToBoxAdapter(
            child: _buildStatisticsHeader(),
          ),
          
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Text('ЖИВ КОМПЛЕКСЫ', 
                style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.2)),
            ),
          ),

          // Список комплексов
          StreamBuilder<List<String>>(
  stream: _complexesStream(),
  builder: (context, snap) {
    // 1. Обработка загрузки (возвращаем Sliver)
    if (snap.connectionState == ConnectionState.waiting) {
      return const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // 2. Обработка ошибки базы (возвращаем Sliver)
    if (snap.hasError) {
      return SliverFillRemaining(
        child: Center(child: Text('Ошибка базы данных')),
      );
    }

    final complexes = snap.data ?? [];

    // 3. Если пусто (возвращаем Sliver)
    if (complexes.isEmpty) {
      return _buildEmptyState(); // Убедитесь, что эта функция возвращает SliverToBoxAdapter или SliverFillRemaining
    }

    // 4. Основной список (возвращаем SliverPadding)
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList( // ВНИМАНИЕ: здесь должно быть свойство 'sliver:', а не 'child:'
        delegate: SliverChildBuilderDelegate(
          (context, i) => _buildComplexCard(context, complexes[i]),
          childCount: complexes.length,
        ),
      ),
    );
  },
),
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
    );
  }

  // Виджет заголовка со статистикой
  Widget _buildStatisticsHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          // Карточка "В работе"
          Expanded(
            child: StreamBuilder<int>(
              stream: _totalInProgressStream(),
              builder: (context, snap) {
                final count = snap.data ?? 0;
                return _buildStatCard(
                  'В работе',
                  count.toString(),
                  Icons.pending_actions_rounded,
                  Colors.blueAccent,
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          // Карточка "Всего комплексов"
          Expanded(
            child: StreamBuilder<List<String>>(
              stream: _complexesStream(),
              builder: (context, snap) {
                final count = snap.data?.length ?? 0;
                return _buildStatCard(
                  'Объектов',
                  count.toString(),
                  Icons.domain_rounded,
                  Colors.orangeAccent,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildComplexCard(BuildContext context, String name) {
    return StreamBuilder<QuerySnapshot>(
      // Получаем ВСЕ заявки по конкретному комплексу
      stream: FirebaseFirestore.instance
          .collection('requests')
          .where('complexName', isEqualTo: name)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();

        final docs = snap.data!.docs;
        // Считаем разные статусы локально из полученного списка
        final activeTasks = docs.where((d) => d['status'] == 'in_progress').length;
        final doneTasks = docs.where((d) => d['status'] == 'done').length;

        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ComplexTasksScreen(complexName: name)),
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 50, height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Colors.blue.shade400, Colors.blue.shade700]),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.apartment_rounded, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          // Счетчик АКТИВНЫХ
                          _buildMiniStat(
                            icon: Icons.bolt,
                            count: activeTasks,
                            label: 'в работе',
                            activeColor: Colors.orange.shade700,
                          ),
                          const SizedBox(width: 12),
                          // Счетчик ВЫПОЛНЕННЫХ
                          _buildMiniStat(
                            icon: Icons.check_circle_outline_rounded,
                            count: doneTasks,
                            label: 'готово',
                            activeColor: Colors.green.shade700,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFD1D5DB), size: 14),
              ],
            ),
          ),
        );
      },
    );
  }

  // Вспомогательный виджет для отображения цифр статистики
  Widget _buildMiniStat({
    required IconData icon,
    required int count,
    required String label,
    required Color activeColor,
  }) {
    final bool hasData = count > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: hasData ? activeColor : Colors.grey[400]),
        const SizedBox(width: 4),
        Text(
          '$count',
          style: TextStyle(
            color: hasData ? Colors.black : Colors.grey[400],
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[500],
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return SliverFillRemaining(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.apartment_rounded, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text('Комплексов пока нет', style: TextStyle(color: Colors.grey, fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}