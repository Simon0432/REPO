import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class EditRequestScreen extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> initial;

  const EditRequestScreen({
    super.key,
    required this.requestId,
    required this.initial,
  });

  @override
  State<EditRequestScreen> createState() => _EditRequestScreenState();
}

class _EditRequestScreenState extends State<EditRequestScreen> {
  late final TextEditingController phoneCtrl;

  late final TextEditingController complexCtrl;   // ❌ НЕ редактируем
  late final TextEditingController breakdownCtrl; // ✅ редактируем
  late final TextEditingController commentCtrl;   // ✅ редактируем

  bool loading = false;
  String error = '';

  @override
  void initState() {
    super.initState();

    phoneCtrl = TextEditingController(text: (widget.initial['phone'] ?? '').toString());

    complexCtrl = TextEditingController(text: (widget.initial['complexName'] ?? '').toString());
    breakdownCtrl = TextEditingController(text: (widget.initial['breakdown'] ?? '').toString());
    commentCtrl = TextEditingController(text: (widget.initial['comment'] ?? '').toString());
  }

  @override
  void dispose() {
    phoneCtrl.dispose();
    complexCtrl.dispose();
    breakdownCtrl.dispose();
    commentCtrl.dispose();
    super.dispose();
  }

  String _statusRu(String s) {
    switch (s) {
      case 'new':
        return 'Новая';
      case 'in_progress':
        return 'В работе';
      case 'done':
        return 'Готово';
      case 'rejected':
        return 'Отказ';
      default:
        return s;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'done':
        return Colors.green;
      case 'in_progress':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  String _formatDate(dynamic createdAt) {
    try {
      if (createdAt is Timestamp) {
        final dt = createdAt.toDate();
        final dd = dt.day.toString().padLeft(2, '0');
        final mm = dt.month.toString().padLeft(2, '0');
        final yyyy = dt.year.toString();
        final hh = dt.hour.toString().padLeft(2, '0');
        final min = dt.minute.toString().padLeft(2, '0');
        return '$dd.$mm.$yyyy  $hh:$min';
      }
      if (createdAt is String && createdAt.isNotEmpty) {
        final dt = DateTime.tryParse(createdAt);
        if (dt != null) {
          final dd = dt.day.toString().padLeft(2, '0');
          final mm = dt.month.toString().padLeft(2, '0');
          final yyyy = dt.year.toString();
          final hh = dt.hour.toString().padLeft(2, '0');
          final min = dt.minute.toString().padLeft(2, '0');
          return '$dd.$mm.$yyyy  $hh:$min';
        }
      }
    } catch (_) {}
    return '—';
  }

  Future<void> save() async {
    setState(() {
      error = '';
      loading = true;
    });

    final breakdown = breakdownCtrl.text.trim();
    if (breakdown.isEmpty) {
      setState(() {
        loading = false;
        error = 'Заполните поле "Поломка"';
      });
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('requests').doc(widget.requestId).update({
        // ❌ complexName не трогаем
        'breakdown': breakdown,
        'comment': commentCtrl.text.trim(),
        'editedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = 'Ошибка сохранения: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('requests').doc(widget.requestId).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('ЗАЯВКА')),
            body: Center(child: Text('Ошибка: ${snap.error}')),
          );
        }
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final data = (snap.data!.data() as Map<String, dynamic>?) ?? widget.initial;

        final status = (data['status'] ?? 'new').toString();
        final canEdit = status != 'done' && status != 'rejected';

        final createdAtLabel = _formatDate(data['createdAt'] ?? data['createdAtLocal']);

        // обновляем поля, но комплекс не редактируем
        if (!loading) {
          final cx = (data['complexName'] ?? '').toString();
          final br = (data['breakdown'] ?? '').toString();
          final cm = (data['comment'] ?? '').toString();
          final ph = (data['phone'] ?? '').toString();

          if (complexCtrl.text != cx) complexCtrl.text = cx;
          if (breakdownCtrl.text != br) breakdownCtrl.text = br;
          if (commentCtrl.text.isEmpty && cm.isNotEmpty) commentCtrl.text = cm;
          if (phoneCtrl.text != ph) phoneCtrl.text = ph;
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            title: const Text('ЗАЯВКА', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            centerTitle: true,
            elevation: 0,
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF202124),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatusHeader(status, createdAtLabel),
                if (!canEdit) _buildStatusLockBanner(status),

                const SizedBox(height: 16),
                _buildSectionLabel('ДАННЫЕ'),
                _buildCard(
                  child: Column(
                    children: [
                      _buildInfoRow(Icons.apartment_rounded, 'Комплекс', complexCtrl.text),
                      const Divider(height: 24),
                      _buildInfoRow(Icons.phone_android_outlined, 'Телефон', phoneCtrl.text),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                _buildSectionLabel('ПОЛОМКА'),
                _buildCard(
                  child: _buildEditableField(
                    breakdownCtrl,
                    'Название поломки',
                    Icons.build_circle_outlined,
                    enabled: canEdit && !loading,
                    maxLines: 2,
                  ),
                ),

                const SizedBox(height: 24),
                _buildSectionLabel('КОММЕНТАРИЙ'),
                _buildCommentField(canEdit && !loading),

                if (error.isNotEmpty) _buildErrorLabel(),

                const SizedBox(height: 24),
                if (canEdit) _buildSaveButton(),

                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- UI ---

  Widget _buildStatusHeader(String status, String createdAtLabel) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _statusRu(status).toUpperCase(),
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Создано: $createdAtLabel',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF1A73E8)),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.bold)),
            Text(value.isEmpty ? '—' : value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }

  Widget _buildEditableField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    required bool enabled,
    int maxLines = 1,
  }) {
    return TextField(
      controller: ctrl,
      enabled: enabled,
      maxLines: maxLines,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, size: 20, color: const Color(0xFF1A73E8)),
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildCommentField(bool enabled) {
    return TextField(
      controller: commentCtrl,
      maxLines: 3,
      enabled: enabled,
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        hintText: 'Введите комментарий...',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
      ),
    );
  }

  Widget _buildStatusLockBanner(String status) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_person_rounded, color: Colors.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Заявка в статусе "${_statusRu(status)}". Изменения больше не принимаются.',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1A73E8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
        onPressed: loading ? null : save,
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Text('СОХРАНИТЬ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildErrorLabel() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(error, style: const TextStyle(color: Colors.red, fontSize: 13)),
    );
  }
}
