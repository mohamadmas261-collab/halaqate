import 'package:flutter/material.dart';
import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:myhalaqat/features/students/services/student_service.dart';
import 'package:myhalaqat/features/saber/services/saber_service.dart';
import 'package:myhalaqat/features/saber/screens/saber_requests_screen.dart';

class CreateSaberRequestScreen extends StatefulWidget {
  final int circleId;
  
  const CreateSaberRequestScreen({Key? key, required this.circleId}) : super(key: key);

  @override
  State<CreateSaberRequestScreen> createState() => _CreateSaberRequestScreenState();
}

class _CreateSaberRequestScreenState extends State<CreateSaberRequestScreen> {
  final StudentService _studentService = StudentService();
  final SaberService _saberService = SaberService();
  final TextEditingController _notesController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  
  List<dynamic> _students = [];
  List<dynamic> _previousRequests = [];
  
  int? _selectedStudentId;
  int? _selectedPart;
  String _quizType = 'new'; // 'new' or 'review'

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    // جلب طلاب الحلقة الحالية
    final students = await _studentService.getStudentsByCircle(widget.circleId);
    // جلب الطلبات السابقة لعرضها بالأسفل
    final requests = await _saberService.getMySaberRequests();
    
    if (mounted) {
      setState(() {
        _students = students;
        // أخذ آخر 5 طلبات فقط كمعاينة سريعة
        _previousRequests = requests.take(5).toList();
        _isLoading = false;
      });
    }
  }

  Future<void> _submitRequest() async {
    if (_selectedStudentId == null || _selectedPart == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرجاء اختيار الطالب والجزء أولاً'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    
    bool isSuccess = await _saberService.createSaberRequest(
      enrollmentId: _selectedStudentId!,
      quranPart: _selectedPart!,
      quizType: _quizType,
      teacherNotes: _notesController.text.trim(),
    );

    setState(() => _isSubmitting = false);

    if (mounted) {
      if (isSuccess) {
        AwesomeDialog(
          context: context,
          dialogType: DialogType.success,
          animType: AnimType.bottomSlide,
          title: 'تم إرسال الطلب',
          desc: 'تم حفظ طلب السبر محلياً وسيتم إرساله للإدارة بصمت.',
          btnOkText: 'حسناً',
          btnOkColor: Theme.of(context).primaryColor,
          btnOkOnPress: () {
            setState(() {
              _selectedStudentId = null;
              _selectedPart = null;
              _notesController.clear();
            });
            _fetchData(); // تحديث القائمة السفلية
          },
        ).show();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء حفظ الطلب.'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('طلب سبر', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- نموذج الطلب (Form) ---
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. اختيار الطالب
                          _buildDropdownRow(
                            title: 'الطالب *',
                            hint: 'اختر الطالب',
                            value: _selectedStudentId,
                            items: _students.map((s) => DropdownMenuItem<int>(
                              value: s['id'],
                              child: Text(s['student_name'] ?? 'بدون اسم'),
                            )).toList(),
                            onChanged: (val) => setState(() => _selectedStudentId = val),
                          ),
                          const SizedBox(height: 16),
                          
                          // 2. اختيار الجزء
                          _buildDropdownRow(
                            title: 'الجزء *',
                            hint: 'اختر الجزء',
                            value: _selectedPart,
                            items: List.generate(30, (i) => DropdownMenuItem<int>(
                              value: i + 1,
                              child: Text('الجزء ${i + 1}'),
                            )),
                            onChanged: (val) => setState(() => _selectedPart = val),
                          ),
                          const SizedBox(height: 16),

                          // 3. النوع
                          Row(
                            children: [
                              const SizedBox(width: 80, child: Text('النوع *', style: TextStyle(fontWeight: FontWeight.bold))),
                              ChoiceChip(
                                label: const Text('جديد'),
                                selected: _quizType == 'new',
                                selectedColor: Colors.green.withOpacity(0.2),
                                onSelected: (val) => setState(() => _quizType = 'new'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('مراجعة'),
                                selected: _quizType == 'review',
                                selectedColor: Colors.blue.withOpacity(0.2),
                                onSelected: (val) => setState(() => _quizType = 'review'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // 4. ملاحظات
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(width: 80, child: Padding(
                                padding: EdgeInsets.only(top: 12),
                                child: Text('ملاحظات', style: TextStyle(fontWeight: FontWeight.bold)),
                              )),
                              Expanded(
                                child: TextField(
                                  controller: _notesController,
                                  decoration: InputDecoration(
                                    hintText: 'ملاحظات إضافية...',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  ),
                                  maxLines: 2,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // 5. زر الإرسال
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isSubmitting ? null : _submitRequest,
                              icon: _isSubmitting ? const CircularProgressIndicator(color: Colors.white) : const Icon(Icons.cloud_upload),
                              label: const Text('إرسال الطلب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                backgroundColor: Theme.of(context).primaryColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // --- طلباتي السابقة ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('طلباتي السابقة:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SaberRequestsScreen())),
                        child: const Text('عرض الكل'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  
                  if (_previousRequests.isEmpty)
                    const Center(child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text('لا توجد طلبات سابقة', style: TextStyle(color: Colors.grey)),
                    ))
                  else
                    ..._previousRequests.map((req) {
                      final bool isLocal = req['is_local'] == true;
                      final bool isCompleted = req['status'] == 'completed';
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          leading: isLocal 
                            ? const Icon(Icons.hourglass_empty, color: Colors.orange) 
                            : Icon(isCompleted ? Icons.check_circle : Icons.timer, color: isCompleted ? Colors.green : Colors.blue),
                          title: Text('${req['student_name'] ?? 'بدون اسم'} - ${req['part_name'] ?? 'الجزء'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(isLocal ? 'بانتظار الرفع...' : (isCompleted ? 'تم إنجاز السبر' : 'قيد المراجعة')),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SaberRequestsScreen())),
                        ),
                      );
                    }).toList(),
                ],
              ),
            ),
    );
  }

  Widget _buildDropdownRow({required String title, required String hint, required int? value, required List<DropdownMenuItem<int>> items, required void Function(int?) onChanged}) {
    return Row(
      children: [
        SizedBox(width: 80, child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                hint: Text(hint, style: TextStyle(color: Colors.grey.shade500)),
                value: value,
                items: items,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ],
    );
  }
}