import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import 'api_client.dart';

// كلاس مساعد لمعرفة نتيجة المزامنة
class SyncResult {
  int successCount = 0;
  int failCount = 0;
  int failedCount = 0;
  bool get hasPending => failCount > 0;
  bool get hasFailed => failedCount > 0;
}

class SyncManager {
  static final SyncManager instance = SyncManager._init();
  final Dio _dio = ApiClient().dio;
  final DatabaseHelper _db = DatabaseHelper.instance;

  Timer? _periodicTimer;
  bool _isSyncing = false;
  static const int MAX_RETRIES = 5;

  SyncManager._init() {
    // 1. الاستماع لتغيرات الشبكة الفورية
    Connectivity().onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      if (!results.contains(ConnectivityResult.none)) {
        syncAll();
      }
    });

    // 2. مزامنة دورية صامتة كل 30 ثانية (حسب المخطط)
    _periodicTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      final results = await Connectivity().checkConnectivity();
      if (!results.contains(ConnectivityResult.none)) {
        await _retryFailedWithBackoff();
        syncAll();
      }
    });
  }

  // الدالة الرئيسية التي تشغل كل عمليات المزامنة
  Future<SyncResult> syncAll() async {
    final result = SyncResult();
    if (_isSyncing) return result; // منع التداخل إذا كانت المزامنة تعمل بالفعل
    _isSyncing = true;

    try {
      await _syncAttendance(result);
      await _syncMemorizations(result);
      await _syncQuizRequests(result);

      // إذا نجحت أي مزامنة، نسحب أحدث البيانات من السيرفر لتحديث الكاش المحلي
      if (result.successCount > 0) {
        await fetchLatestData();
      }
    } catch (e) {
      print('🚨 خطأ عام في محرك المزامنة: $e');
    } finally {
      _isSyncing = false;
    }
    return result;
  }

  Future<void> _retryFailedWithBackoff() async {
    final tables = [
      'pending_attendance',
      'pending_memorizations',
      'pending_quiz_requests',
    ];

    for (final table in tables) {
      final failed = await _db.queryWhere(table, 'sync_status = ?', ['failed']);

      for (final item in failed) {
        final retryCount = item['retry_count'] as int;
        final createdAt =
            DateTime.tryParse(item['created_at'] ?? '') ?? DateTime.now();
        final waitSeconds = _backoffSeconds(retryCount);
        final nextRetry = createdAt.add(Duration(seconds: waitSeconds));

        // إذا حان وقت إعادة المحاولة
        if (DateTime.now().isAfter(nextRetry)) {
          await _db.update(
            table,
            {'sync_status': 'pending'},
            'id = ?',
            [item['id']],
          );
        }
      }
    }
  }

  int _backoffSeconds(int retryCount) {
    // 5, 25, 125, 625, 3125 ثانية
    return (5 * _pow(5, retryCount)).clamp(5, 3125).toInt();
  }

  double _pow(int base, int exp) {
    double result = 1;
    for (int i = 0; i < exp; i++) {
      result *= base;
    }
    return result;
  }

  // ==========================================
  // 1. مزامنة الحضور المعلق (بنظام الدفعات Batch)
  // ==========================================
  Future<void> _syncAttendance(SyncResult result) async {
    final pending = await _db.queryWhere(
      'pending_attendance',
      'sync_status = ? AND retry_count < ?',
      ['pending', MAX_RETRIES],
    );

    if (pending.isEmpty) return;

    final groups = _groupBy(pending, (e) => '${e['date']}_${e['circle_id']}');

    for (final group in groups.values) {
      final ids = group.map((e) => e['id']).toList();
      final placeholders = List.filled(ids.length, '?').join(',');

      await _db.update(
        'pending_attendance',
        {'sync_status': 'sending'},
        'id IN ($placeholders)',
        ids,
      );

      try {
        final records = group
            .map(
              (e) => {'enrollment': e['enrollment_id'], 'status': e['status']},
            )
            .toList();

        await _dio.post(
          '/api/attendance/batch/',
          data: {
            'circle': group.first['circle_id'],
            'date': group.first['date'],
            'records': records,
          },
        );

        await _db.update(
          'pending_attendance',
          {'sync_status': 'synced'},
          'id IN ($placeholders)',
          ids,
        );
        result.successCount += group.length;
      } catch (e) {
        final newRetryCount = (group.first['retry_count'] as int) + 1;
        final newStatus = newRetryCount >= MAX_RETRIES ? 'failed' : 'pending';
        await _db.update(
          'pending_attendance',
          {'sync_status': newStatus, 'retry_count': newRetryCount},
          'id IN ($placeholders)',
          ids,
        );
        result.failCount += group.length;
        if (newStatus == 'failed') result.failedCount += group.length;
      }
    }
  }

  // ==========================================
  // 2. مزامنة الحفظ المعلق (بنظام الدفعات Batch)
  // ==========================================
  Future<void> _syncMemorizations(SyncResult result) async {
    final pending = await _db.queryWhere(
      'pending_memorizations',
      'sync_status = ? AND retry_count < ?',
      ['pending', MAX_RETRIES],
    );

    if (pending.isEmpty) return;

    // التجميع حسب التاريخ لتكوين الدفعة
    final groups = _groupBy(pending, (e) => '${e['date']}');

    for (final group in groups.values) {
      final ids = group.map((e) => e['id']).toList();
      final placeholders = List.filled(ids.length, '?').join(',');

      await _db.update(
        'pending_memorizations',
        {'sync_status': 'sending'},
        'id IN ($placeholders)',
        ids,
      );

      try {
        final records = group
            .map(
              (e) => {
                'enrollment': e['enrollment_id'],
                'surah': e['surah_id'],
                'from_ayah': e['from_ayah'],
                'to_ayah': e['to_ayah'],
                'type': e['type'],
                'result': e['result'],
                'date': e['date'],
              },
            )
            .toList();

        await _dio.post(
          '/api/memorizations/batch/',
          data: {'records': records},
        );

        await _db.update(
          'pending_memorizations',
          {'sync_status': 'synced'},
          'id IN ($placeholders)',
          ids,
        );
        result.successCount += group.length;
      } catch (e) {
        final newRetryCount = (group.first['retry_count'] as int) + 1;
        final newStatus = newRetryCount >= MAX_RETRIES ? 'failed' : 'pending';
        await _db.update(
          'pending_memorizations',
          {'sync_status': newStatus, 'retry_count': newRetryCount},
          'id IN ($placeholders)',
          ids,
        );
        result.failCount += group.length;
        if (newStatus == 'failed') result.failedCount += group.length;
      }
    }
  }

  // ==========================================
  // 3. مزامنة طلبات السبر (فردية)
  // ==========================================
  Future<void> _syncQuizRequests(SyncResult result) async {
    final pending = await _db.queryWhere(
      'pending_quiz_requests',
      'sync_status = ? AND retry_count < ?',
      ['pending', MAX_RETRIES],
    );

    if (pending.isEmpty) return;

    for (final req in pending) {
      await _db.update(
        'pending_quiz_requests',
        {'sync_status': 'sending'},
        'id = ?',
        [req['id']],
      );

      try {
        await _dio.post(
          '/api/quiz-requests/',
          data: {
            "enrollment": req['enrollment_id'],
            "quran_part": req['quran_part_id'],
            "quiz_type": req['quiz_type'],
            "teacher_notes": req['teacher_notes'],
          },
        );

        await _db.update(
          'pending_quiz_requests',
          {'sync_status': 'synced'},
          'id = ?',
          [req['id']],
        );
        result.successCount += 1;
      } catch (e) {
        final newRetryCount = (req['retry_count'] as int) + 1;
        final newStatus = newRetryCount >= MAX_RETRIES ? 'failed' : 'pending';
        await _db.update(
          'pending_quiz_requests',
          {'sync_status': newStatus, 'retry_count': newRetryCount},
          'id = ?',
          [req['id']],
        );
        result.failCount += 1;
        if (newStatus == 'failed') result.failedCount += 1;
      }
    }
  }

  // ==========================================
  // 4. تحديث الجداول المحلية (الكاش) بعد الرفع
  // ==========================================
  Future<void> fetchLatestData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int circleId = prefs.getInt('last_circle_id') ?? 0;
      if (circleId == 0) return;

      // 1. تحديث الطلاب
      final studentsRes = await _dio.get('/api/enrollments/?circle=$circleId');
      if (studentsRes.statusCode == 200) {
        final List<dynamic> students = studentsRes.data['results'] ?? [];
        await _db.delete('cached_students', 'circle_id = ?', [circleId]);
        for (var s in students) {
          await _db.insert('cached_students', {
            'id': s['id'],
            'enrollment_id': s['id'],
            'name': s['student_name'] ?? '',
            'circle_id': circleId,
            'course_id': s['course_id'] ?? 0,
            'circle_name': s['circle_name'] ?? '',
            'status': s['status'] ?? 'active',
          });
        }
      }

      // 2. تحديث الحضور
      final attRes = await _dio.get(
        '/api/attendance/?circle=$circleId&ordering=-date',
      );
      if (attRes.statusCode == 200) {
        final List<dynamic> records = attRes.data['results'] ?? [];
        await prefs.setString(
          'cache_attendance_record_$circleId',
          jsonEncode(records),
        );
      }

      // 3. تحديث الحفظ
      final memoRes = await _dio.get(
        '/api/memorizations/?circle=$circleId&ordering=-date',
      );
      if (memoRes.statusCode == 200) {
        final List<dynamic> records = memoRes.data['results'] ?? [];
        await prefs.setString(
          'cache_memo_record_$circleId',
          jsonEncode(records),
        );
      }

      print('✅ تم تحديث الكاش المحلي بنجاح');
    } catch (e) {
      print('❌ خطأ أثناء جلب أحدث البيانات للكاش: $e');
    }
  }

  // دالة مساعدة لتجميع البيانات (Grouping)
  Map<String, List<Map<String, dynamic>>> _groupBy(
    List<Map<String, dynamic>> list,
    String Function(Map<String, dynamic>) key,
  ) {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final item in list) {
      final k = key(item);
      map.putIfAbsent(k, () => []).add(item);
    }
    return map;
  }
}
