import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AdminHome extends StatefulWidget {
  final String? complexFilter; // ✅ добавили
  const AdminHome({super.key, this.complexFilter});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --- Статусы ---
  String _statusRu(String s) {
    switch (s) {
      case 'new':
        return 'Новая';
      case 'in_progress':
        return 'В работе';
      case 'done':
        return 'Завершена';
      case 'rejected':
        return 'Отказ';
      default:
        return s;
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'new':
        return Colors.orange;
      case 'in_progress':
        return Colors.blue;
      case 'done':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // --- Даты ---
  String _fmtDt(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final yyyy = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$dd.$mm.$yyyy $hh:$mi';
  }

  DateTime? _extractDate(Map<String, dynamic> data) {
    final ms = data['createdAtMs'];
    if (ms is int) return DateTime.fromMillisecondsSinceEpoch(ms);

    final ts = data['createdAt'];
    if (ts is Timestamp) return ts.toDate();

    final local = data['createdAtLocal'];
    if (local is String) return DateTime.tryParse(local);

    return null;
  }

  String _formatDuration(int ms) {
    if (ms <= 0) return 'сразу';
    final duration = Duration(milliseconds: ms);
    if (duration.inDays > 0) return '${duration.inDays} дн. ${duration.inHours % 24} ч.';
    if (duration.inHours > 0) return '${duration.inHours} ч. ${duration.inMinutes % 60} мин.';
    return '${duration.inMinutes} мин.';
  }

  // --- Этапы ---
  List<Map<String, dynamic>> _readSteps(Map<String, dynamic> data) {
    final raw = (data['workSteps'] as List?) ?? [];
    final list = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    list.sort((a, b) => (a['atMs'] ?? 0).compareTo(b['atMs'] ?? 0));
    return list;
  }

  String _lastStepTitle(Map<String, dynamic> data) {
    final steps = _readSteps(data);
    if (steps.isEmpty) return '—';
    return (steps.last['title'] ?? '—').toString();
  }

  Future<void> _addStep(String requestId, String title, String note) async {
    await FirebaseFirestore.instance.collection('requests').doc(requestId).update({
      'workSteps': FieldValue.arrayUnion([
        {
          'title': title,
          'note': note,
          'atMs': DateTime.now().millisecondsSinceEpoch,
          'by': FirebaseAuth.instance.currentUser?.uid ?? '',
        }
      ]),
      'status': 'in_progress',
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
    });
  }

  Future<void> _finishRequest(String requestId) async {
    await FirebaseFirestore.instance.collection('requests').doc(requestId).update({
      'status': 'done',
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
      'workSteps': FieldValue.arrayUnion([
        {
          'title': 'Заявка выполнена',
          'note': 'Работы завершены',
          'atMs': DateTime.now().millisecondsSinceEpoch,
          'by': FirebaseAuth.instance.currentUser?.uid ?? '',
        }
      ]),
    });
  }

  // ✅ Удаление заявки
  Future<void> _deleteRequest(String requestId) async {
    await FirebaseFirestore.instance.collection('requests').doc(requestId).delete();
  }

  // --- Диалог добавления этапа ---
  void _openAddStepDialog(String requestId, String currentStatus) {
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Добавить этап'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Название этапа',
                hintText: 'Напр.: Позвонили рабочим',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Комментарий (не обязательно)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: currentStatus == 'done'
                ? null
                : () async {
                    final title = titleCtrl.text.trim();
                    final note = noteCtrl.text.trim();
                    if (title.isEmpty) return;

                    await _addStep(requestId, title, note);
                    if (mounted) Navigator.pop(ctx);
                  },
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
  }

  // --- Редактирование этапа ---
  void _editStep(String requestId, Map<String, dynamic> step, int stepIndex) {
    final titleCtrl = TextEditingController(text: step['title']?.toString() ?? '');
    final noteCtrl = TextEditingController(text: step['note']?.toString() ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Редактировать этап'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Название этапа'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Комментарий'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = titleCtrl.text.trim();
              final note = noteCtrl.text.trim();
              if (title.isEmpty) return;

              final doc = await FirebaseFirestore.instance.collection('requests').doc(requestId).get();
              final data = doc.data() as Map<String, dynamic>;
              final stepsRaw = (data['workSteps'] as List?) ?? [];
              final steps = stepsRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
                ..sort((a, b) => (a['atMs'] ?? 0).compareTo(b['atMs'] ?? 0));

              if (stepIndex >= 0 && stepIndex < steps.length) {
                steps[stepIndex]['title'] = title;
                steps[stepIndex]['note'] = note;
                steps[stepIndex]['editedAtMs'] = DateTime.now().millisecondsSinceEpoch;

                await FirebaseFirestore.instance.collection('requests').doc(requestId).update({
                  'workSteps': steps,
                  'updatedAt': FieldValue.serverTimestamp(),
                });
              }

              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  // --- Удаление этапа ---
  void _deleteStep(String requestId, Map<String, dynamic> step) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить этап?'),
        content: Text('Удалить "${step['title']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await FirebaseFirestore.instance.collection('requests').doc(requestId).update({
                'workSteps': FieldValue.arrayRemove([step]),
                'updatedAt': FieldValue.serverTimestamp(),
              });
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
  }

  // --- UI ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: const Text('Заявки', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () => FirebaseAuth.instance.signOut(),
          )
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorSize: TabBarIndicatorSize.label,
          indicatorColor: Colors.blue,
          labelColor: Colors.blue,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'Новые'),
            Tab(text: 'В работе'),
            Tab(text: 'Завершенные'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRequestList('new'),
          _buildRequestList('in_progress'),
          _buildRequestList('done'),
        ],
      ),
    );
  }

  Widget _buildRequestList(String? statusFilter) {
    Query query = FirebaseFirestore.instance.collection('requests');

    // ✅ фильтр по комплексу
    if (widget.complexFilter != null && widget.complexFilter!.trim().isNotEmpty) {
      query = query.where('complexName', isEqualTo: widget.complexFilter);
    }

    if (statusFilter != null) {
      query = query.where('status', isEqualTo: statusFilter);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Ошибка: ${snap.error}'));
        }

        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox_rounded, size: 80, color: Colors.grey[200]),
                const SizedBox(height: 16),
                Text('Заявок нет', style: TextStyle(color: Colors.grey[400], fontSize: 18)),
              ],
            ),
          );
        }

        // сортировка: новые сверху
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

          return getMs(bd).compareTo(getMs(ad));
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

  Widget _buildRequestCard(String docId, Map<String, dynamic> data) {
    final status = (data['status'] ?? 'new').toString();
    final complex = (data['complexName'] ?? '—').toString();
    final breakdown = (data['breakdown'] ?? '').toString();
    final phone = (data['phone'] ?? '').toString();
    final lastStep = _lastStepTitle(data);

    final dt = _extractDate(data);
    final dateStr = dt == null ? '—' : _fmtDt(dt);

    return GestureDetector(
      onTap: () => _showDetailsSheet(docId),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: _statusColor(status).withOpacity(0.12),
              child: Icon(Icons.assignment_rounded, color: _statusColor(status)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    complex,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  if (breakdown.isNotEmpty)
                    Text(
                      breakdown,
                      style: TextStyle(color: Colors.grey[700], fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'Этап: $lastStep',
                    style: TextStyle(color: Colors.grey[700], fontSize: 12, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(phone, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _statusRu(status),
                  style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(dateStr, style: TextStyle(color: Colors.grey[400], fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Детали заявки ---
  void _showDetailsSheet(String requestId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.55,
        expand: false,
        builder: (context, scrollController) => StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('requests').doc(requestId).snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return Center(child: Text('Ошибка: ${snap.error}'));

            final data = (snap.data!.data() as Map<String, dynamic>?) ?? {};
            final status = (data['status'] ?? 'new').toString();

            final complex = (data['complexName'] ?? '—').toString();
            final breakdown = (data['breakdown'] ?? '—').toString();
            final comment = (data['comment'] ?? '').toString();
            final phone = (data['phone'] ?? '').toString();

            final createdAt = _extractDate(data);
            final createdAtStr = createdAt == null ? '—' : _fmtDt(createdAt);

            final steps = _readSteps(data);

            // общее время решения
            String totalTimeLabel = '';
            if (status == 'done' && steps.isNotEmpty && createdAt != null) {
              final endMs = (steps.last['atMs'] ?? DateTime.now().millisecondsSinceEpoch) as int;
              totalTimeLabel = _formatDuration(endMs - createdAt.millisecondsSinceEpoch);
            }

            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Детали заявки', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 12),

                  _infoSection('ЗАЯВКА', [
                    _infoRow('Статус', _statusRu(status)),
                    _infoRow('Создано', createdAtStr),
                    _infoRow('Комплекс', complex),
                    _infoRow('Поломка', breakdown),
                    if (comment.isNotEmpty) _infoRow('Комментарий', comment),
                    if (phone.isNotEmpty) _infoRow('Телефон', phone),
                  ]),

                  if (totalTimeLabel.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.green.shade600,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.green.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                          const SizedBox(width: 12),
                          Text(
                            'Решено за $totalTimeLabel',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  const Text(
                    'ХРОНОЛОГИЯ РАБОТ',
                    style: TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(height: 14),

                  if (steps.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Text(
                        'Этапов пока нет. Добавь первый этап ниже 👇',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    _adminTimeline(steps: steps, createdAt: createdAt, requestId: requestId, status: status),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: status == 'done' ? null : () => _openAddStepDialog(requestId, status),
                          icon: const Icon(Icons.add),
                          label: const Text('Добавить этап'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                          onPressed: status == 'done'
                              ? null
                              : () async {
                                  await _finishRequest(requestId);
                                  if (mounted) Navigator.pop(context);
                                },
                          icon: const Icon(Icons.check_circle),
                          label: const Text('Завершить'),
                        ),
                      ),
                    ],
                  ),

                  // ✅ ДОБАВИЛ: удалить заявку полностью
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Удалить заявку?'),
                            content: const Text('Заявка будет удалена полностью. Отменить нельзя.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Отмена'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Удалить'),
                              ),
                            ],
                          ),
                        );

                        if (ok == true) {
                          await _deleteRequest(requestId);
                          if (context.mounted) Navigator.pop(context); // закрыть bottom sheet
                        }
                      },
                      icon: const Icon(Icons.delete_forever),
                      label: const Text('Удалить заявку'),
                    ),
                  ),

                  const SizedBox(height: 10),

                  if (status == 'done')
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await FirebaseFirestore.instance.collection('requests').doc(requestId).update({
                            'status': 'in_progress',
                            'updatedAt': FieldValue.serverTimestamp(),
                            'updatedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
                            'workSteps': FieldValue.arrayUnion([
                              {
                                'title': 'Возвращено в работу',
                                'note': '',
                                'atMs': DateTime.now().millisecondsSinceEpoch,
                                'by': FirebaseAuth.instance.currentUser?.uid ?? '',
                              }
                            ]),
                          });
                        },
                        icon: const Icon(Icons.replay),
                        label: const Text('Вернуть в работу'),
                      ),
                    ),

                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // --- Красивый таймлайн как у смотрителя + редактирование ---
  Widget _adminTimeline({
    required List<Map<String, dynamic>> steps,
    required DateTime? createdAt,
    required String requestId,
    required String status,
  }) {
    return Column(
      children: List.generate(steps.length, (index) {
        final s = steps[index];
        final title = (s['title'] ?? '—').toString();
        final note = (s['note'] ?? '').toString();
        final atMs = (s['atMs'] ?? 0) as int;

        final time = _fmtDt(DateTime.fromMillisecondsSinceEpoch(atMs));

        String diffLabel = '';
        if (index == 0 && createdAt != null) {
          diffLabel = 'Через ${_formatDuration(atMs - createdAt.millisecondsSinceEpoch)} после создания';
        } else if (index > 0) {
          final prevMs = (steps[index - 1]['atMs'] ?? 0) as int;
          diffLabel = '+ ${_formatDuration(atMs - prevMs)} с пред. этапа';
        }

        final isLast = index == steps.length - 1;

        return IntrinsicHeight(
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Column(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.blue, width: 3),
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(width: 2, color: Colors.grey.shade300),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                            ),
                            Text(
                              time.split(' ').last,
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 10),

                            // редактирование только если не done
                            if (status != 'done') ...[
                              InkWell(
                                onTap: () => _editStep(requestId, s, index),
                                child: Icon(Icons.edit, size: 18, color: Colors.blue[700]),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () => _deleteStep(requestId, s),
                                child: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                              ),
                            ],
                          ],
                        ),
                        if (note.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(note, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                        ],
                        if (diffLabel.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.blueGrey.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              diffLabel,
                              style: TextStyle(
                                color: Colors.blueGrey.shade700,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _infoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 12)),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text('$label:', style: const TextStyle(color: Colors.black54))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
