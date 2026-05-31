import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:myhalaqat/core/network/sync_manager.dart';
import 'package:myhalaqat/core/notifiers/app_notifiers.dart';
import 'package:myhalaqat/core/widgets/custom_shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myhalaqat/core/database/database_helper.dart';

// الخدمات
import 'package:myhalaqat/features/circles/services/circle_service.dart';
import 'package:myhalaqat/features/circles/services/course_service.dart';
import 'package:myhalaqat/features/students/services/student_service.dart';
import 'package:myhalaqat/features/reports/services/reports_service.dart';

// الشاشات
import 'package:myhalaqat/features/attendance/screens/attendance_screen.dart';
import 'package:myhalaqat/features/students/screens/batch_memorization_screen.dart';
import 'package:myhalaqat/features/saber/screens/create_saber_request_screen.dart';
import 'package:myhalaqat/features/records/screens/records_dashboard_screen.dart';
import 'package:myhalaqat/features/circles/screens/circle_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final CircleService _circleService = CircleService();
  final StudentService _studentService = StudentService();
  final ReportsService _reportsService = ReportsService();
  final CourseService _courseService = CourseService();

  bool _isLoading = true;
  String _teacherName = '';
  List<dynamic> _courses = [];
  dynamic _selectedCourseObj;
  List<dynamic> _circles = [];
  dynamic _selectedCircle;
  dynamic _selectedCourse;

  String _syncStatus = 'connected';
  int _pendingCount = 0;
  StreamSubscription? _connectivitySubscription;

  // --- متغيرات البيانات الحقيقية ---
  int _statStudents = 0;
  int _statAttendance = 0;
  int _statMemo = 0;
  int _statQuiz = 0;
  List<Map<String, dynamic>> _realActivities = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    _listenToConnectivity();
    pendingCountNotifier.addListener(_onPendingChanged);
  }

  void _onPendingChanged() {
    _checkPendingCount();
  }

  void _listenToConnectivity() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      final isConnected = !results.contains(ConnectivityResult.none);
      setState(() {
        _syncStatus = isConnected ? 'connected' : 'offline';
      });
      if (isConnected) {
        _checkPendingCount();
        SyncManager.instance.syncAll().then((result) {
          if (result.hasFailed) {
            if (mounted) {
              setState(() => _syncStatus = 'error');
            }
          }
        });
      }
    });
    _checkPendingCount();
  }

  Future<void> _checkPendingCount() async {
    final db = DatabaseHelper.instance;
    final att = await db.queryWhere(
      'pending_attendance',
      'sync_status = ? OR sync_status = ?',
      ['pending', 'sending'],
    );
    final mem = await db.queryWhere(
      'pending_memorizations',
      'sync_status = ? OR sync_status = ?',
      ['pending', 'sending'],
    );
    final quiz = await db.queryWhere(
      'pending_quiz_requests',
      'sync_status = ? OR sync_status = ?',
      ['pending', 'sending'],
    );
    final total = att.length + mem.length + quiz.length;
    if (mounted) {
      setState(() {
        _pendingCount = total;
        if (_syncStatus != 'offline') {
          _syncStatus = total > 0 ? 'pending' : 'connected';
        }
      });
    }
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    pendingCountNotifier.removeListener(_onPendingChanged);
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('teacher_name') ?? 'يا معلم';

    final circlesData = await _circleService.getMyCircles();
    final coursesData = await _courseService.getMyCourses();
    if (mounted) {
      setState(() {
        _teacherName = name;
        _circles = circlesData;
        if (_circles.isNotEmpty) {
          _selectedCircle = _circles[0];
          _selectedCourse = _selectedCircle['course_title'] ?? 'الدورة الصيفية';
        }
        _courses = coursesData;
        if (_courses.isNotEmpty) {
          _selectedCourseObj = _courses[0];
        }
      });

      if (_circles.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('last_circle_id', _circles[0]['id']);
      }

      // جلب البيانات الحقيقية للحلقة المحددة
      if (_selectedCircle != null) {
        await _loadRealDashboardData(_selectedCircle['id']);
      } else {
        setState(() => _isLoading = false);
      }
    }
  }

  // دالة ذكية لجلب الإحصائيات الحقيقية والنشاطات الأخيرة
  Future<void> _loadRealDashboardData(int circleId) async {
    try {
      // 1. حساب عدد الطلاب الفعلي من الكاش
      final students = await _studentService.getStudentsByCircle(circleId);

      // 2. جلب إحصائيات السيرفر (إن وجدت)
      final stats = await _reportsService.getCircleStats(circleId);

      // 3. جلب العمليات المحلية الحديثة (آخر النشاطات)
      final db = DatabaseHelper.instance;
      final pendingAtt = await db.queryWhere(
        'pending_attendance',
        'circle_id = ?',
        [circleId],
      );
      final pendingMem = await db.queryAll(
        'pending_memorizations',
      ); // فلترة إضافية حسب الطالب إن لزم الأمر
      final pendingQuiz = await db.queryAll('pending_quiz_requests');

      List<Map<String, dynamic>> activities = [];

      // تحويل سجلات الحضور لنشاطات
      for (var att in pendingAtt.reversed.take(2)) {
        final student = students.firstWhere(
          (s) => s['id'] == att['enrollment_id'],
          orElse: () => {'student_name': 'طالب'},
        );
        activities.add({
          'name': student['student_name'] ?? 'طالب',
          'action': att['status'] == 'present'
              ? 'حضور'
              : (att['status'] == 'absent' ? 'غياب' : 'استئذان'),
          'icon': Icons.fact_check,
          'color': att['status'] == 'present' ? Colors.green : Colors.red,
          'date': 'الآن (محلي ⏳)',
        });
      }

      // تحويل سجلات الحفظ لنشاطات
      for (var mem in pendingMem.reversed.take(2)) {
        activities.add({
          'name': 'طالب', // يمكن جلب الاسم من الكاش لاحقاً
          'action': 'حفظ ${mem['surah_name']}',
          'icon': Icons.menu_book,
          'color': Colors.orange,
          'date': 'الآن (محلي ⏳)',
        });
      }

      // تحويل سجلات السبر لنشاطات
      for (var quiz in pendingQuiz.reversed.take(1)) {
        activities.add({
          'name': 'طالب',
          'action': 'طلب سبر (جزء ${quiz['quran_part_id']})',
          'icon': Icons.workspace_premium,
          'color': Colors.blue,
          'date': 'الآن (محلي ⏳)',
        });
      }

      if (mounted) {
        await _checkPendingCount();
        setState(() {
          _statStudents = students.length;
          // دمج الأرقام المحلية مع أرقام السيرفر لإظهار الإحصائيات
          _statAttendance =
              (stats?['attendance_count'] ?? 0) + pendingAtt.length;
          _statMemo = (stats?['memorization_count'] ?? 0) + pendingMem.length;
          _statQuiz = (stats?['quiz_count'] ?? 0) + pendingQuiz.length;

          _realActivities = activities;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading dashboard data: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'الرئيسية',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 4,
              itemBuilder: (context, index) => const Padding(
                padding: EdgeInsets.only(bottom: 16.0),
                child: CustomShimmer(height: 100), // يظهر بطاقات رمادية تلمع
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSyncStatusBar(),

                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSelectors(),
                          const SizedBox(height: 24),

                          _buildActionButtons(),
                          const SizedBox(height: 24),
                          const Divider(thickness: 1),
                          const SizedBox(height: 12),

                          // --- 4. آخر النشاطات (بيانات حقيقية) ---
                          const Text(
                            'آخر النشاطات:',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildRecentActivities(),
                          const SizedBox(height: 12),
                          const Divider(thickness: 1),
                          const SizedBox(height: 12),

                          // --- 5. إحصائيات سريعة (بيانات حقيقية) ---
                          const Text(
                            'إحصائيات الحلقة:',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildQuickStats(),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSyncStatusBar() {
    Color bgColor;
    Color textColor;
    IconData icon;
    String message;

    switch (_syncStatus) {
      case 'offline':
        bgColor = Colors.red.withOpacity(0.1);
        textColor = Colors.red;
        icon = Icons.cloud_off;
        message = 'غير متصل — البيانات محفوظة محلياً';
        break;
      case 'pending':
        bgColor = Colors.orange.withOpacity(0.1);
        textColor = Colors.orange.shade700;
        icon = Icons.upload;
        message = '$_pendingCount تغييرات تنتظر الإرسال';
        break;
      case 'syncing':
        bgColor = Colors.blue.withOpacity(0.1);
        textColor = Colors.blue;
        icon = Icons.sync;
        message = 'جاري المزامنة...';
        break;
      case 'error':
        bgColor = Colors.orange.withOpacity(0.1);
        textColor = Colors.orange.shade700;
        icon = Icons.warning_amber_rounded;
        message = 'فشلت المزامنة لبعض العناصر — اضغط للمحاولة';
        break;
      default:
        bgColor = Colors.green.withOpacity(0.1);
        textColor = Colors.green;
        icon = Icons.check_circle;
        message = 'متصل — جميع البيانات متزامنة';
    }

    return GestureDetector(
      onTap: _syncStatus == 'error'
          ? () async {
              // إعادة تعيين الفاشلة وإعادة المحاولة
              final db = DatabaseHelper.instance;
              await db.update(
                'pending_attendance',
                {'sync_status': 'pending', 'retry_count': 0},
                'sync_status = ?',
                ['failed'],
              );
              await db.update(
                'pending_memorizations',
                {'sync_status': 'pending', 'retry_count': 0},
                'sync_status = ?',
                ['failed'],
              );
              await db.update(
                'pending_quiz_requests',
                {'sync_status': 'pending', 'retry_count': 0},
                'sync_status = ?',
                ['failed'],
              );
              setState(() => _syncStatus = 'connected');
              SyncManager.instance.syncAll();
            }
          : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        color: bgColor,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: textColor, size: 16),
            const SizedBox(width: 8),
            Text(
              message,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectors() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book, color: Colors.green, size: 20),
              const SizedBox(width: 12),
              const Text(
                'الدورة:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<dynamic>(
                    isExpanded: true,
                    value: _selectedCourseObj,
                    hint: const Text('اختر الدورة'),
                    items: _courses.map((dynamic course) {
                      return DropdownMenuItem<dynamic>(
                        value: course,
                        child: Text(
                          course['title'] ?? 'بدون اسم',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      );
                    }).toList(),
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedCourseObj = newValue;
                        });
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          Row(
            children: [
              const Icon(Icons.group_work, color: Colors.red, size: 20),
              const SizedBox(width: 12),
              const Text(
                'الحلقة:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<dynamic>(
                    isExpanded: true,
                    value: _selectedCircle,
                    hint: const Text('اختر الحلقة'),
                    items: _circles.map((dynamic circle) {
                      return DropdownMenuItem<dynamic>(
                        value: circle,
                        child: Text(
                          circle['name'] ?? 'بدون اسم',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      );
                    }).toList(),
                    onChanged: (newValue) async {
                      if (newValue != null) {
                        setState(() {
                          _selectedCircle = newValue;
                          _selectedCourse =
                              newValue['course_title'] ?? 'الدورة الصيفية';
                          _isLoading = true;
                        });
                        // حفظ الحلقة المختارة للمزامنة
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt('last_circle_id', newValue['id']);
                        _loadRealDashboardData(newValue['id']);
                      }
                    },
                  ),
                ),
              ),
              if (_selectedCircle != null)
                IconButton(
                  icon: Icon(
                    Icons.analytics,
                    color: Theme.of(context).primaryColor,
                  ),
                  tooltip: 'سجلات الحلقة',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CircleDetailsScreen(
                          circleId: _selectedCircle['id'],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.5,
      children: [
        _buildActionButton('حضور / غياب', Icons.fact_check, Colors.green, () {
          if (_selectedCircle != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AttendanceScreen(
                  circleId: _selectedCircle['id'],
                  circleName: _selectedCircle['name'],
                ),
              ),
            ).then((_) => _loadRealDashboardData(_selectedCircle['id']));
          }
        }),
        _buildActionButton('حفظ دفعة', Icons.edit_note, Colors.orange, () {
          if (_selectedCircle != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BatchMemorizationScreen(
                  circleId: _selectedCircle['id'],
                  circleName: _selectedCircle['name'],
                ),
              ),
            ).then((_) => _loadRealDashboardData(_selectedCircle['id']));
          }
        }),
        _buildActionButton(
          'طلب سبر',
          Icons.description_outlined,
          Colors.grey.shade700,
          () {
            if (_selectedCircle != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      CreateSaberRequestScreen(circleId: _selectedCircle['id']),
                ),
              ).then((_) => _loadRealDashboardData(_selectedCircle['id']));
            }
          },
        ),
        _buildActionButton(
          'سجل طالب',
          Icons.person_search,
          Colors.blue.shade700,
          () {
            if (_selectedCircle != null) {
              _showStudentSearchSheet(
                context,
                _selectedCircle['id'],
                _selectedCircle['name'],
                _selectedCourse,
              );
            }
          },
        ),
      ],
    );
  }

  Widget _buildActionButton(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: color, size: 20),
      label: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: Colors.black87,
        ),
      ),
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: Colors.grey.shade300),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }

  void _showStudentSearchSheet(
    BuildContext context,
    int circleId,
    String circleName,
    String courseTitle,
  ) {
    String searchQuery = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  // المؤشر العلوي للسحب
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    height: 5,
                    width: 50,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const Text(
                    'البحث عن طالب',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),

                  // شريط البحث
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: TextField(
                      autofocus: true,
                      onChanged: (val) =>
                          setSheetState(() => searchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'اكتب اسم الطالب للبحث السريع...',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),

                  // قائمة الطلاب (مباشرة من الكاش المحلي)
                  Expanded(
                    child: FutureBuilder<List<dynamic>>(
                      future: _studentService.getStudentsByCircle(circleId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (!snapshot.hasData || snapshot.data!.isEmpty) {
                          return const Center(
                            child: Text('لا يوجد طلاب مسجلين في هذه الحلقة'),
                          );
                        }

                        final allStudents = snapshot.data!;
                        final filtered = allStudents
                            .where(
                              (s) => (s['student_name'] ?? '')
                                  .toString()
                                  .toLowerCase()
                                  .contains(searchQuery.toLowerCase()),
                            )
                            .toList();

                        if (filtered.isEmpty) {
                          return const Center(
                            child: Text('لم يتم العثور على طالب بهذا الاسم'),
                          );
                        }

                        return ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final student = filtered[index];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).primaryColor.withOpacity(0.1),
                                child: Icon(
                                  Icons.person,
                                  color: Theme.of(context).primaryColor,
                                ),
                              ),
                              title: Text(
                                student['student_name'] ?? 'بدون اسم',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(circleName),
                              trailing: const Icon(
                                Icons.arrow_forward_ios,
                                size: 14,
                              ),
                              onTap: () {
                                Navigator.pop(sheetContext); // إغلاق النافذة
                                // الانتقال للسجل الأكاديمي الشامل
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        RecordsDashboardScreen(
                                          studentId: student['student'] ?? 0,
                                          studentName:
                                              student['student_name'] ??
                                              'بدون اسم',
                                          enrollmentId: student['id'],
                                          courseId: student['course_id'] ?? 0,
                                        ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ودجت النشاطات أصبح يقرأ من القائمة الحقيقية
  Widget _buildRecentActivities() {
    if (_realActivities.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'لا توجد نشاطات مسجلة اليوم.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return Column(
      children: _realActivities.map((activity) {
        return _buildActivityRow(
          activity['name'],
          activity['action'],
          activity['icon'],
          activity['color'],
          activity['date'],
        );
      }).toList(),
    );
  }

  Widget _buildActivityRow(
    String name,
    String action,
    IconData icon,
    Color iconColor,
    String date,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          const Text(
            '•',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Text(
            date,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(width: 12),
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(action, style: const TextStyle(fontSize: 14))),
          Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // الإحصائيات أصبحت تعرض المتغيرات الحقيقية
  Widget _buildQuickStats() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildStatItem('طالب', '$_statStudents', Icons.people, Colors.black87),
        _buildStatItem(
          'حضور',
          '$_statAttendance',
          Icons.check_box,
          Colors.green,
        ),
        _buildStatItem('حفظ', '$_statMemo', Icons.edit, Colors.orange),
        _buildStatItem('سبر', '$_statQuiz', Icons.bar_chart, Colors.blue),
      ],
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color iconColor,
  ) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
        ),
      ],
    );
  }
}
