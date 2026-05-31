import 'package:flutter/material.dart';
import 'package:myhalaqat/features/circles/services/circle_service.dart';

// 1. استيراد شاشات السجلات الجديدة التي قمنا بإنشائها
import 'package:myhalaqat/features/attendance/screens/circle_attendance_record_screen.dart';
import 'package:myhalaqat/features/students/screens/circle_memorization_record_screen.dart';

class CircleDetailsScreen extends StatefulWidget {
  final int circleId;
  const CircleDetailsScreen({Key? key, required this.circleId}) : super(key: key);

  @override
  State<CircleDetailsScreen> createState() => _CircleDetailsScreenState();
}

class _CircleDetailsScreenState extends State<CircleDetailsScreen> {
  final CircleService _circleService = CircleService();
  Map<String, dynamic>? _circleData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCircleDetails();
  }

  Future<void> _fetchCircleDetails() async {
    final data = await _circleService.getCircleDetails(widget.circleId);
    if (mounted) {
      setState(() {
        _circleData = data;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل الحلقة', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _circleData == null
              ? const Center(child: Text('حدث خطأ في تحميل بيانات الحلقة', style: TextStyle(color: Colors.red)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // --- بطاقة هيدر الحلقة ---
                      Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Theme.of(context).primaryColor, Colors.green.shade700],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.group_work, size: 60, color: Colors.white),
                              const SizedBox(height: 16),
                              Text(
                                _circleData!['name'] ?? 'بدون اسم',
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                                child: Text(
                                  'رقم الحلقة: ${_circleData!['id']}',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      // --- قسم سجلات الحلقة (الربط الجديد حسب المخطط) ---
                      const Text('سجلات وإدارة الحلقة 📊', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          // زر فتح سجل حضور الحلقة
                          Expanded(
                            child: _buildActionCard(
                              title: 'سجل الحضور',
                              icon: Icons.fact_check,
                              color: Colors.green,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => CircleAttendanceRecordScreen(
                                      circleId: widget.circleId,
                                      circleName: _circleData!['name'] ?? 'الحلقة',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          // زر فتح سجل حفظ وتسميع الحلقة
                          Expanded(
                            child: _buildActionCard(
                              title: 'سجل الحفظ',
                              icon: Icons.menu_book,
                              color: Colors.orange,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => CircleMemorizationRecordScreen(
                                      circleId: widget.circleId,
                                      circleName: _circleData!['name'] ?? 'الحلقة',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // --- المعلومات الأساسية ---
                      const Text('المعلومات الأساسية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      _buildDetailTile(context, title: 'الدورة', value: _circleData!['course_title'] ?? 'غير محدد', icon: Icons.school, color: Colors.blue),
                      _buildDetailTile(context, title: 'المعلم المشرف', value: _circleData!['teacher_name'] ?? 'غير محدد', icon: Icons.person, color: Colors.orange),
                      _buildDetailTile(context, title: 'تاريخ الإنشاء', value: _circleData!['created_at']?.toString().substring(0, 10) ?? 'غير محدد', icon: Icons.date_range, color: Colors.purple),
                      const SizedBox(height: 16),
                      
                      // --- ملاحظات الإدارة ---
                      const Text('ملاحظات الإدارة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.notes, color: Colors.grey.shade600),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _circleData!['notes']?.toString().isNotEmpty == true ? _circleData!['notes'] : 'لا توجد ملاحظات مسجلة لهذه الحلقة.',
                                style: TextStyle(color: Colors.grey.shade800, height: 1.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildDetailTile(BuildContext context, {required String title, required String value, required IconData icon, required Color color}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: color.withOpacity(0.1), child: Icon(icon, color: color)),
        title: Text(title, style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
        subtitle: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
      ),
    );
  }

  // ودجت مخصص لبناء أزرار السجلات المربعة بشكل أنيق ومتناسق مع هوية التطبيق
  Widget _buildActionCard({required String title, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: Column(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.1),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}