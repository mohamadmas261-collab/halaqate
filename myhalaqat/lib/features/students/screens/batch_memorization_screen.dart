import 'package:flutter/material.dart';
import 'package:myhalaqat/core/database/database_helper.dart';
import 'package:myhalaqat/core/network/sync_manager.dart';
import 'package:myhalaqat/core/notifiers/app_notifiers.dart';
import 'package:myhalaqat/core/widgets/custom_snackbar.dart';
import 'package:myhalaqat/features/students/services/student_service.dart';
import 'package:myhalaqat/core/widgets/custom_button.dart';

// كلاس مساعد لتخزين بيانات كل استمارة تسميع
class MemorizationEntry {
  int? enrollmentId;
  int? surahId;
  String? surahName;
  TextEditingController fromAyahCtrl = TextEditingController();
  TextEditingController toAyahCtrl = TextEditingController();
  String type = 'new'; // 'new', 'review'
  String result = 'excellent'; // 'excellent', 'good', 'redo'

  void dispose() {
    fromAyahCtrl.dispose();
    toAyahCtrl.dispose();
  }
}

class BatchMemorizationScreen extends StatefulWidget {
  final int circleId;
  final String circleName;

  const BatchMemorizationScreen({
    Key? key,
    required this.circleId,
    required this.circleName,
  }) : super(key: key);

  @override
  State<BatchMemorizationScreen> createState() =>
      _BatchMemorizationScreenState();
}

class _BatchMemorizationScreenState extends State<BatchMemorizationScreen> {
  final StudentService _studentService = StudentService();

  bool _isLoading = true;
  bool _isSaving = false;
  List<dynamic> _students = [];

  String _selectedDate = DateTime.now().toIso8601String().split('T')[0];

  // قائمة استمارات التسميع (نبدأ باستمارة واحدة فارغة)
  final List<MemorizationEntry> _entries = [];

  final List<String> _quranSurahs = [
    "الفاتحة",
    "البقرة",
    "آل عمران",
    "النساء",
    "المائدة",
    "الأنعام",
    "الأعراف",
    "الأنفال",
    "التوبة",
    "يونس",
    "هود",
    "يوسف",
    "الرعد",
    "إبراهيم",
    "الحجر",
    "النحل",
    "الإسراء",
    "الكهف",
    "مريم",
    "طه",
    // يمكن استكمال باقي السور هنا كما في الكود السابق
    "الأنبياء",
    "الحج",
    "المؤمنون",
    "النور",
    "الفرقان",
    "الشعراء",
    "النمل",
    "القصص",
    "العنكبوت",
    "الروم",
  ];

  @override
  void initState() {
    super.initState();
    _entries.add(MemorizationEntry()); // إضافة أول طالب تلقائياً
    _fetchStudents();
  }

  @override
  void dispose() {
    for (var entry in _entries) {
      entry.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchStudents() async {
    setState(() => _isLoading = true);
    final data = await _studentService.getStudentsByCircle(widget.circleId);
    if (mounted) {
      setState(() {
        _students = data;
        _isLoading = false;
      });
    }
  }

  void _addEntry() {
    setState(() {
      _entries.add(MemorizationEntry());
    });
  }

  void _removeEntry(int index) {
    setState(() {
      _entries[index].dispose();
      _entries.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'حفظ - ${widget.circleName}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // --- شريط التاريخ والمزامنة ---
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'متصل',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.parse(_selectedDate),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setState(
                              () => _selectedDate = picked
                                  .toIso8601String()
                                  .split('T')[0],
                            );
                          }
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(_selectedDate),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ],
                  ),
                ),

                // --- قائمة استمارات التسميع ---
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _entries.length,
                    itemBuilder: (context, index) {
                      return _buildMemorizationCard(_entries[index], index);
                    },
                  ),
                ),

                // --- زر إضافة طالب آخر ---
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: TextButton.icon(
                    onPressed: _addEntry,
                    icon: const Icon(Icons.add),
                    label: const Text(
                      'إضافة طالب آخر للحفظ +',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _isLoading ? null : _buildBottomBar(),
    );
  }

  Widget _buildMemorizationCard(MemorizationEntry entry, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'الطالب *',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                if (_entries.length > 1)
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.red, size: 20),
                    onPressed: () => _removeEntry(index),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // قائمة اختيار الطالب
            DropdownButtonFormField<int>(
              isExpanded: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12),
              ),
              hint: const Text('اختر الطالب'),
              value: entry.enrollmentId,
              items: _students.map((s) {
                return DropdownMenuItem<int>(
                  value: s['id'],
                  child: Text(s['student_name'] ?? 'بدون اسم'),
                );
              }).toList(),
              onChanged: (val) => setState(() => entry.enrollmentId = val),
            ),
            const SizedBox(height: 12),

            // السورة والآيات
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                    hint: const Text('السورة *'),
                    value: entry.surahId,
                    items: List.generate(_quranSurahs.length, (i) {
                      return DropdownMenuItem<int>(
                        value: i + 1,
                        child: Text('${i + 1}. ${_quranSurahs[i]}'),
                      );
                    }),
                    onChanged: (val) {
                      setState(() {
                        entry.surahId = val;
                        entry.surahName = _quranSurahs[(val ?? 1) - 1];
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: entry.fromAyahCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'من آية',
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: entry.toAyahCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'إلى آية',
                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // النوع (جديد / مراجعة)
            Row(
              children: [
                const Text(
                  'النوع: ',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ChoiceChip(
                  label: const Text('جديد'),
                  selected: entry.type == 'new',
                  selectedColor: Colors.blue.withOpacity(0.2),
                  onSelected: (val) => setState(() => entry.type = 'new'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('مراجعة'),
                  selected: entry.type == 'review',
                  selectedColor: Colors.blue.withOpacity(0.2),
                  onSelected: (val) => setState(() => entry.type = 'review'),
                ),
              ],
            ),

            // النتيجة (ممتاز / جيد / إعادة)
            Row(
              children: [
                const Text(
                  'النتيجة: ',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ChoiceChip(
                  label: const Text('ممتاز'),
                  selected: entry.result == 'excellent',
                  selectedColor: Colors.green.withOpacity(0.2),
                  onSelected: (val) =>
                      setState(() => entry.result = 'excellent'),
                ),
                const SizedBox(width: 4),
                ChoiceChip(
                  label: const Text('جيد'),
                  selected: entry.result == 'good',
                  selectedColor: Colors.orange.withOpacity(0.2),
                  onSelected: (val) => setState(() => entry.result = 'good'),
                ),
                const SizedBox(width: 4),
                ChoiceChip(
                  label: const Text('إعادة'),
                  selected: entry.result == 'redo',
                  selectedColor: Colors.red.withOpacity(0.2),
                  onSelected: (val) => setState(() => entry.result = 'redo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomButton(
            text: 'حفظ الكل (${_entries.length} طلاب)',
            isLoading: _isSaving,
            onPressed: _saveBatchMemorizations,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.offline_bolt, color: Colors.amber.shade700, size: 16),
              const SizedBox(width: 4),
              Text(
                'يتم الحفظ محلياً والمزامنة تلقائياً',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _saveBatchMemorizations() async {
    // تحقق من صحة البيانات
    for (var entry in _entries) {
      if (entry.enrollmentId == null ||
          entry.surahId == null ||
          entry.fromAyahCtrl.text.isEmpty ||
          entry.toAyahCtrl.text.isEmpty) {
        CustomSnackbar.show(
          context,
          message: 'الرجاء إكمال جميع الحقول الإلزامية لكل الطلاب',
          color: Colors.orange,
          icon: Icons.error_outline,
        );
        ;
        return;
      }
    }

    setState(() => _isSaving = true);

    final db = DatabaseHelper.instance;

    // حفظ كل استمارة في جدول المعلقات (Pending)
    for (var entry in _entries) {
      await db.insert('pending_memorizations', {
        'enrollment_id': entry.enrollmentId,
        'surah_id': entry.surahId,
        'surah_name': entry.surahName,
        'from_ayah': int.tryParse(entry.fromAyahCtrl.text) ?? 1,
        'to_ayah': int.tryParse(entry.toAyahCtrl.text) ?? 1,
        'type': entry.type,
        'result': entry.result,
        'date': _selectedDate,
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    // تشغيل المزامنة الصامتة
    SyncManager.instance.syncAll();
    pendingCountNotifier.value += _entries.length;
    setState(() => _isSaving = false);

    if (mounted) {
      CustomSnackbar.show(
        context,
        message: 'تم حفظ ${_entries.length} سجلات تسميع بنجاح',
        color: Colors.green,
        icon: Icons.check_circle,
      );
      Navigator.pop(context);
    }
  }
}
