import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class WatcherRequestDetailsScreen extends StatelessWidget {
  final String requestId;

  const WatcherRequestDetailsScreen({super.key, required this.requestId});

  // --- Вспомогательные методы форматирования ---

  String _statusRu(String s) {
    switch (s) {
      case 'new': return 'Новая';
      case 'in_progress': return 'В работе';
      case 'done': return 'Завершена';
      case 'rejected': return 'Отказ';
      default: return s;
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'new': return Colors.orange;
      case 'in_progress': return Colors.blue;
      case 'done': return Colors.green;
      case 'rejected': return Colors.red;
      default: return Colors.grey;
    }
  }

  DateTime? _extractDate(Map<String, dynamic> data) {
    final ms = data['createdAtMs'];
    if (ms is int) return DateTime.fromMillisecondsSinceEpoch(ms);
    final ts = data['createdAt'];
    if (ts is Timestamp) return ts.toDate();
    return null;
  }

  String _fmtDt(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final yyyy = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$dd.$mm.$yyyy $hh:$mi';
  }

  String _formatDuration(int ms) {
    if (ms <= 0) return 'сразу';
    final duration = Duration(milliseconds: ms);
    if (duration.inDays > 0) return '${duration.inDays} дн. ${duration.inHours % 24} ч.';
    if (duration.inHours > 0) return '${duration.inHours} ч. ${duration.inMinutes % 60} мин.';
    return '${duration.inMinutes} мин.';
  }

  List<Map<String, dynamic>> _readSteps(Map<String, dynamic> data) {
    final raw = (data['workSteps'] as List?) ?? [];
    final list = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    list.sort((a, b) => (a['atMs'] ?? 0).compareTo(b['atMs'] ?? 0));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF202124),
        title: const Text('Детали заявки', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('requests').doc(requestId).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          
          final data = (snap.data!.data() as Map<String, dynamic>?) ?? {};
          final status = (data['status'] ?? 'new').toString();
          final dt = _extractDate(data);
          final steps = _readSteps(data);

          // Расчет общего времени выполнения
          String totalTimeLabel = '';
          if (status == 'done' && steps.isNotEmpty && dt != null) {
            final endMs = steps.last['atMs'] ?? DateTime.now().millisecondsSinceEpoch;
            totalTimeLabel = _formatDuration(endMs - dt.millisecondsSinceEpoch);
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statusHeader(status, dt == null ? '—' : _fmtDt(dt)),
                
                if (totalTimeLabel.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _totalTimeBadge(totalTimeLabel),
                ],

                const SizedBox(height: 20),
                _sectionLabel('ИНФОРМАЦИЯ'),
                _card(
                  Column(
                    children: [
                      _infoRow(Icons.apartment_rounded, 'Комплекс', (data['complexName'] ?? '—').toString()),
                      const Divider(height: 24),
                      _infoRow(Icons.build_circle_outlined, 'Поломка', (data['breakdown'] ?? '—').toString()),
                      if ((data['phone'] ?? '').toString().isNotEmpty) ...[
                        const Divider(height: 24),
                        _infoRow(Icons.phone_android_outlined, 'Телефон', data['phone']),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                _sectionLabel('ХРОНОЛОГИЯ РАБОТ'),
                const SizedBox(height: 16),

                if (steps.isEmpty)
                  _emptySteps()
                else
                  ...List.generate(steps.length, (index) {
                    final s = steps[index];
                    final atMs = s['atMs'] ?? 0;
                    
                    String diffLabel = '';
                    if (index == 0 && dt != null) {
                      diffLabel = 'Через ${_formatDuration(atMs - dt.millisecondsSinceEpoch)} после создания';
                    } else if (index > 0) {
                      final prevMs = steps[index - 1]['atMs'] ?? 0;
                      diffLabel = '+ ${_formatDuration(atMs - prevMs)} с пред. этапа';
                    }

                    return _timelineStep(
                      title: (s['title'] ?? '—').toString(),
                      note: (s['note'] ?? '').toString(),
                      time: _fmtDt(DateTime.fromMillisecondsSinceEpoch(atMs)),
                      diff: diffLabel,
                      isLast: index == steps.length - 1,
                    );
                  }),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- Виджеты компонентов ---

  Widget _totalTimeBadge(String duration) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.shade600,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.green.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Text('Решено за $duration', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _timelineStep({required String title, required String note, required String time, required String diff, required bool isLast}) {
    return IntrinsicHeight(
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 12, height: 12,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: Colors.blue, width: 3)),
                ),
                if (!isLast) Expanded(child: Container(width: 2, color: Colors.grey.shade300)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text(time.split('  ').last, style: TextStyle(color: Colors.grey.shade500, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  if (note.isNotEmpty) Text(note, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.blueGrey.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Text(diff, style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // (Остальные ваши виджеты _statusHeader, _sectionLabel, _card, _infoRow, _emptySteps оставляем как были)
  
  Widget _statusHeader(String status, String createdAt) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade200)),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
            child: Text(_statusRu(status).toUpperCase(), style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('Создано: $createdAt', style: TextStyle(color: Colors.grey.shade700, fontSize: 12, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 0.5)),
  );

  Widget _card(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
    child: child,
  );

  Widget _infoRow(IconData icon, String label, String value) => Row(
    children: [
      Icon(icon, size: 20, color: const Color(0xFF1A73E8)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.bold)),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ])),
    ],
  );

  Widget _emptySteps() => Container(
    width: double.infinity, padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade200)),
    child: const Text('Этапов пока нет.', style: TextStyle(color: Colors.grey)),
  );
}