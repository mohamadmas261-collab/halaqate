import 'package:dio/dio.dart';
import 'package:myhalaqat/core/network/api_client.dart';

class CourseService {
  final Dio _dio = ApiClient().dio;

  Future<List<dynamic>> getMyCourses() async {
    try {
      final response = await _dio.get('/api/courses/');
      if (response.statusCode == 200) {
        return response.data['results'] ?? [];
      }
      return [];
    } catch (e) {
      print('🚨 خطأ في جلب الدورات: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getCourseDetails(int courseId) async {
    try {
      final response = await _dio.get('/api/courses/$courseId/');
      if (response.statusCode == 200) {
        return response.data;
      }
      return null;
    } catch (e) {
      print('🚨 خطأ في جلب تفاصيل الدورة: $e');
      return null;
    }
  }
}