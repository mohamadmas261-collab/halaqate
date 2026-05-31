import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myhalaqat/core/network/api_client.dart';
import 'package:myhalaqat/core/database/database_helper.dart';

class AttendanceService {
  final Dio _dio = ApiClient().dio;
  final DatabaseHelper _db = DatabaseHelper.instance;

  // جلب سجل الحضور للحلقة مع الفلترة والتخزين المؤقت (Cache)
  Future<List<dynamic>> getCircleAttendanceRecord(int circleId, {String? date}) async {
    final prefs = await SharedPreferences.getInstance();
    String cacheKey = 'cache_attendance_record_$circleId';
    if (date != null) cacheKey += '_$date';

    try {
      String url = '/api/attendance/?circle=$circleId';
      if (date != null && date.isNotEmpty) url += '&date=$date';
      
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data['results'] ?? [];
        await prefs.setString(cacheKey, jsonEncode(data));
        return data;
      }
    } catch (e) {
      print('⚠️ تعذر الاتصال بالسيرفر، سيتم عرض سجل الحضور من الكاش: $e');
    }

    final cached = prefs.getString(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      return jsonDecode(cached);
    }
    return [];
  }
}