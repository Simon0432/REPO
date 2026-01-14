import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'edit_request_screen.dart';

class ClientHome extends StatefulWidget {
  const ClientHome({super.key});

  @override
  State<ClientHome> createState() => _ClientHomeState();
}

class _ClientHomeState extends State<ClientHome> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Профиль
  final phoneCtrl = TextEditingController();
  final complexCtrl = TextEditingController();

  // Заявка
  final breakdownCtrl = TextEditingController();
  final commentCtrl = TextEditingController();

  bool loading = false;
  String error = '';

  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _tabController = TabController(length: 2, vsync: this);
    _loadProfile();
  }

  @override
  void dispose() {
    _tabController.dispose();
    phoneCtrl.dispose();
    complexCtrl.dispose();
    breakdownCtrl.dispose();
    commentCtrl.dispose();
    super.dispose();
  }

  // Загружаем профиль users/{uid} -> phone, complexName
  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (!doc.exists) return;

      final data = doc.data() as Map<String, dynamic>;
      if (!mounted) return;

      setState(() {
        phoneCtrl.text = (data['phone'] ?? '').toString();
        // ✅ если комплекс уже есть — подставим
        final c = (data['complexName'] ?? '').toString();
        if (complexCtrl.text.trim().isEmpty) {
          complexCtrl.text = c;
        }
      });
    } catch (_) {
      // можно игнорировать
    }
  }

  String _formatNow(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final yyyy = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd.$mm.$yyyy  $hh:$min';
  }

  Future<void> submitRequest() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // если профиль не успел
    if (phoneCtrl.text.trim().isEmpty) {
      await _loadProfile();
    }

    final complexName = complexCtrl.text.trim();
    final breakdown = breakdownCtrl.text.trim();
    final comment = commentCtrl.text.trim();

    if (complexName.isEmpty || breakdown.isEmpty) {
      setState(() => error = 'Заполните "Название комплекса" и "Поломка"');
      return;
    }

    setState(() {
      loading = true;
      error = '';
    });

    try {
      final now = DateTime.now();

      await FirebaseFirestore.instance.collection('requests').add({
        'clientId': user.uid,
        'clientEmail': user.email ?? '',
        'phone': phoneCtrl.text.trim(),

        'complexName': complexName,
        'breakdown': breakdown,
        'comment': comment,

        'status': 'new',
        'createdAt': FieldValue.serverTimestamp(),
        'createdAtLocal': now.toIso8601String(),
        'createdAtMs': now.millisecondsSinceEpoch, // ✅ для стабильной сортировки
      });

      if (!mounted) return;
      setState(() {
        breakdownCtrl.clear();
        commentCtrl.clear();
        _now = DateTime.now();
      });

      _tabController.animateTo(1);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Заявки', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.grey),
            onPressed: () => FirebaseAuth.instance.signOut(),
          )
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blueAccent,
          indicatorSize: TabBarIndicatorSize.label,
          labelColor: Colors.blueAccent,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'Новая'),
            Tab(text: 'Мои заказы'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFormTab(),
          _buildListTab(),
        ],
      ),
    );
  }

  Widget _buildFormTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCard(
            title: 'Профиль',
            child: Column(
              children: [
                _buildField(
  complexCtrl,
  'Название комплекса',
  Icons.apartment_rounded,
  readOnly: true, // ✅ нельзя редактировать
),
                const SizedBox(height: 12),
                _buildField(phoneCtrl, 'Телефон', Icons.phone_outlined, type: TextInputType.phone, readOnly: true),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildCard(
            title: 'Заявка',
            child: Column(
              children: [
                _buildField(breakdownCtrl, 'Поломка', Icons.build_circle_outlined, maxLines: 2),
                const SizedBox(height: 12),
                TextField(
                  readOnly: true,
                  controller: TextEditingController(text: _formatNow(_now)),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.schedule_rounded, size: 20, color: Colors.blueAccent),
                    labelText: 'Дата/время',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildField(commentCtrl, 'Комментарий', Icons.edit_note_rounded, maxLines: 2),

          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
            ),

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: loading ? null : submitRequest,
              child: loading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('ОТПРАВИТЬ', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTab() {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return const Center(child: Text('Нет пользователя'));

  return StreamBuilder<QuerySnapshot>(
    stream: FirebaseFirestore.instance
        .collection('requests')
        .where('clientId', isEqualTo: user.uid)
        .snapshots(),
    builder: (context, snap) {
      if (snap.hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Ошибка: ${snap.error}'),
          ),
        );
      }

      if (snap.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }

      final docs = snap.data?.docs ?? [];
      if (docs.isEmpty) return const Center(child: Text('Нет заявок'));

      // ✅ сортировка внутри приложения: новые сверху
      docs.sort((a, b) {
        final ad = a.data() as Map<String, dynamic>;
        final bd = b.data() as Map<String, dynamic>;

        int getMs(Map<String, dynamic> d) {
          final ms = d['createdAtMs'];
          if (ms is int) return ms;

          final ts = d['createdAt'];
          if (ts is Timestamp) return ts.toDate().millisecondsSinceEpoch;

          final local = d['createdAtLocal'];
          if (local is String) {
            final dt = DateTime.tryParse(local);
            if (dt != null) return dt.millisecondsSinceEpoch;
          }

          return 0;
        }

        return getMs(bd).compareTo(getMs(ad)); // DESC
      });

      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: docs.length,
        itemBuilder: (context, i) {
          final doc = docs[i];
          final data = doc.data() as Map<String, dynamic>;
          return _buildRequestCard(doc.id, data);
        },
      );
    },
  );
}


  // --- UI helpers ---

  Widget _buildCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.blueGrey[300],
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    TextInputType type = TextInputType.text,
    int maxLines = 1,
    bool readOnly = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      maxLines: maxLines,
      readOnly: readOnly,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, size: 20, color: Colors.blueAccent),
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildRequestCard(String id, Map<String, dynamic> data) {
    final status = (data['status'] ?? 'new').toString();
    final complex = (data['complexName'] ?? 'Заявка').toString();
    final breakdown = (data['breakdown'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        title: Text(complex, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (breakdown.isNotEmpty) Text(breakdown),
              const SizedBox(height: 8),
              _statusBadge(status),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => EditRequestScreen(requestId: id, initial: data)),
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color color = Colors.blue;
    if (status == 'done') color = Colors.green;
    if (status == 'in_progress') color = Colors.orange;
    if (status == 'rejected') color = Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}
