import 'package:flutter/material.dart';
import 'package:myhalaqat/core/database/database_helper.dart';
import 'package:myhalaqat/core/network/sync_manager.dart';
import 'package:myhalaqat/core/notifiers/app_notifiers.dart';
import 'package:myhalaqat/core/widgets/custom_snackbar.dart';
import 'package:myhalaqat/features/students/services/student_service.dart';
import 'package:myhalaqat/core/widgets/custom_button.dart';

class AttendanceScreen extends StatefulWidget {
  final int circleId;
  final String circleName;

  const AttendanceScreen({
    Key? key,
    required this.circleId,
    required this.circleName,
  }) : super(key: key);

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final StudentService _studentService = StudentService();

  bool _isLoading = true;
  bool _isSaving = false;
  List<dynamic> _students = [];

  // حفظ حالة كل طالب: Map<student_id, status>
  // status: 'present', 'absent', 'excused'
  final Map<int, String> _statuses = {};

  String _selectedDate = DateTime.now().toIso8601String().split('T')[0];

  @override
  void initState() {
    super.initState();
    _fetchStudents();
  }

  Future<void> _fetchStudents() async {
    setState(() => _isLoading = true);
    // سيتم جلب الطلاب من الـ API حالياً، ولاحقاً من الكاش المحلي
    final data = await _studentService.getStudentsByCircle(widget.circleId);
    if (mounted) {
      setState(() {
        _students = data;
        // تعيين الحالة الافتراضية فارغة أو 'present'
        for (var student in _students) {
          _statuses[student['id']] = '';
        }
        _isLoading = false;
      });
    }
  }

  // تحديد الكل
  void _markAll(String status) {
    setState(() {
      for (var student in _students) {
        _statuses[student['id']] = status;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'حضور/غياب - ${widget.circleName}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // --- شريط المزامنة الوهمي والتاريخ ---
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      Row(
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(),
                      // --- أزرار تحديد الكل ---
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'تحديد الكل:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Row(
                            children: [
                              _buildBulkButton(
                                Icons.check,
                                Colors.green,
                                () => _markAll('present'),
                              ),
                              const SizedBox(width: 8),
                              _buildBulkButton(
                                Icons.close,
                                Colors.red,
                                () => _markAll('absent'),
                              ),
                              const SizedBox(width: 8),
                              _buildBulkButton(
                                Icons.pause,
                                Colors.orange,
                                () => _markAll('excused'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // --- قائمة الطلاب ---
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _students.length,
                    itemBuilder: (context, index) {
                      final student = _students[index];
                      final sId = student['id'];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Text(
                                '${index + 1}.',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  student['student_name'] ?? 'بدون اسم',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  _buildStatusButton(
                                    sId,
                                    'present',
                                    Icons.check,
                                    Colors.green,
                                  ),
                                  const SizedBox(width: 4),
                                  _buildStatusButton(
                                    sId,
                                    'absent',
                                    Icons.close,
                                    Colors.red,
                                  ),
                                  const SizedBox(width: 4),
                                  _buildStatusButton(
                                    sId,
                                    'excused',
                                    Icons.pause,
                                    Colors.orange,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _isLoading ? null : _buildBottomBar(),
    );
  }

  Widget _buildBulkButton(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildStatusButton(
    int studentId,
    String status,
    IconData icon,
    Color color,
  ) {
    final isSelected = _statuses[studentId] == status;
    return InkWell(
      onTap: () => setState(() => _statuses[studentId] = status),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color : Colors.grey.shade300),
        ),
        child: Icon(
          icon,
          color: isSelected ? Colors.white : Colors.grey.shade400,
          size: 20,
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
            text: 'حفظ الحضور',
            isLoading: _isSaving,
            onPressed: _saveAttendance,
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

  Future<void> _saveAttendance() async {
    int unmarkedCount = _statuses.values.where((s) => s.isEmpty).length;
    if (unmarkedCount > 0) {
      CustomSnackbar.show(
        context,
        message: 'يرجى تحديد حالة جميع الطلاب ($unmarkedCount متبقي)',
        color: Colors.orange,
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    setState(() => _isSaving = true);

    final db = DatabaseHelper.instance;
    int savedCount = 0;

    // حفظ كل طالب في جدول المعلقات (Pending)
    for (var entry in _statuses.entries) {
      if (entry.value.isNotEmpty) {
        await db.insert('pending_attendance', {
          'enrollment_id': entry.key,
          'date': _selectedDate,
          'status': entry.value,
          'circle_id': widget.circleId,
          'created_at': DateTime.now().toIso8601String(),
        });
        savedCount++;
      }
    }

    SyncManager.instance.syncAll();
    pendingCountNotifier.value += savedCount;
    setState(() => _isSaving = false);

    if (mounted) {
      CustomSnackbar.show(
        context,
        message: 'تم حفظ $savedCount سجل محلياً بنجاح (قيد المزامنة)',
        color: Colors.green,
        icon: Icons.check_circle,
      );
      Navigator.pop(context);
    }
  }
}
