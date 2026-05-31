import 'package:flutter/material.dart';
import 'package:myhalaqat/features/attendance/services/attendance_service.dart';

class CircleAttendanceRecordScreen extends StatefulWidget {
  final int circleId;
  final String circleName;

  const CircleAttendanceRecordScreen({
    Key? key,
    required this.circleId,
    required this.circleName,
  }) : super(key: key);

  @override
  State<CircleAttendanceRecordScreen> createState() => _CircleAttendanceRecordScreenState();
}

class _CircleAttendanceRecordScreenState extends State<CircleAttendanceRecordScreen> {
  final AttendanceService _attendanceService = AttendanceService();
  bool _isLoading = true;
  List<dynamic> _records = [];
  String _selectedDate = ''; // فارغ يعني عرض الكل

  @override
  void initState() {
    super.initState();
    _fetchRecords();
  }

  Future<void> _fetchRecords() async {
    setState(() => _isLoading = true);
    final data = await _attendanceService.getCircleAttendanceRecord(
      widget.circleId, 
      date: _selectedDate.isEmpty ? null : _selectedDate
    );
    if (mounted) {
      setState(() {
        _records = data;
        _isLoading = false;
      });
    }
  }

  // دالة اختيار التاريخ للفلترة
  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked.toIso8601String().split('T')[0];
      });
      _fetchRecords();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text('سجل حضور: ${widget.circleName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        elevation: 0,
        actions: [
          if (_selectedDate.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear, color: Colors.white),
              tooltip: 'إلغاء الفلتر',
              onPressed: () {
                setState(() => _selectedDate = '');
                _fetchRecords();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // --- شريط الفلترة ---
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('فلترة بالتاريخ:', style: TextStyle(fontWeight: FontWeight.bold)),
                OutlinedButton.icon(
                  onPressed: () => _selectDate(context),
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(_selectedDate.isEmpty ? 'عرض الكل' : _selectedDate),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _selectedDate.isEmpty ? Colors.grey.shade700 : Theme.of(context).primaryColor,
                  ),
                ),
              ],
            ),
          ),
          
          // --- قائمة السجلات ---
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _fetchRecords,
                    child: _records.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _records.length,
                            itemBuilder: (context, index) {
                              final record = _records[index];
                              return _buildRecordCard(record);
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(Map<String, dynamic> record) {
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (record['status']) {
      case 'present':
        statusColor = Colors.green;
        statusText = 'حاضر';
        statusIcon = Icons.check_circle;
        break;
      case 'absent':
        statusColor = Colors.red;
        statusText = 'غائب';
        statusIcon = Icons.cancel;
        break;
      case 'excused':
        statusColor = Colors.orange;
        statusText = 'مستأذن';
        statusIcon = Icons.pause_circle_filled;
        break;
      default:
        statusColor = Colors.grey;
        statusText = 'غير محدد';
        statusIcon = Icons.help;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: statusColor.withOpacity(0.1),
          child: Icon(statusIcon, color: statusColor),
        ),
        title: Text(record['student_name'] ?? 'بدون اسم', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('التاريخ: ${record['date']}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            statusText,
            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fact_check_outlined, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            _selectedDate.isEmpty 
              ? 'لا توجد سجلات حضور لهذه الحلقة' 
              : 'لا توجد سجلات في هذا التاريخ',
            style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
          ),
        ],
      ),
    );
  }
}