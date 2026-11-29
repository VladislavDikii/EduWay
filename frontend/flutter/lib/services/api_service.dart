import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config.dart';

class ApiService {
  static const String baseUrl = AppConfig.apiBaseUrl;

  // 1. Отримання предметів (GET /api/subjects)
  static Future<List<dynamic>> fetchSubjects() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/subjects'))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
      }
    } catch (e) {
      debugPrint('Помилка мережі (subjects): $e');
    }

    return [
      {'id': 1, 'name': 'Математичний аналіз', 'questions': 45},
      {'id': 2, 'name': 'Історія України', 'questions': 32},
    ];
  }

  // 2. Отримання тем (GET /api/subjects/{subject_id}/topics)
  static Future<List<dynamic>> fetchTopics(int subjectId) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/subjects/$subjectId/topics'))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
      }
    } catch (e) {
      debugPrint('Помилка мережі (topics): $e');
    }
    return [];
  }

  // 3. Перегляд питань теми (GET /api/topics/{topic_id}/questions)
  static Future<List<dynamic>> fetchQuestions(int topicId) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/topics/$topicId/questions'))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
      }
    } catch (e) {
      debugPrint('Помилка мережі (questions): $e');
    }
    return [];
  }

  // 4. Створення квитка (POST /api/tickets/draw)
  static Future<Map<String, dynamic>> drawTicket(
    String username,
    int topicId, [
    int count = 5,
    bool noRepeats = true,
  ]) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/tickets/draw'),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({
            'username': username,
            'topic_id': topicId,
            'count': count,
            'no_repeats': noRepeats,
          }),
        )
        .timeout(const Duration(seconds: 3));

    if (response.statusCode == 201) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } else {
      final error = jsonDecode(utf8.decode(response.bodyBytes));
      throw Exception(error['detail'] ?? 'Не вдалося створити квиток');
    }
  }

  // 5. Здача квитка (POST /api/tickets/{ticket_id}/submit)
 static Future<Map<String, dynamic>> submitTicket(
  int ticketId,
  String username,
  List<Map<String, dynamic>> answers, {
  int? timeSpent,
}) async {

    final response = await http
        .post(
          Uri.parse('$baseUrl/api/tickets/$ticketId/submit'),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({
            'username': username,
            'answers': answers,
          }),
        )
        .timeout(const Duration(seconds: 3));

    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } else {
      final error = jsonDecode(utf8.decode(response.bodyBytes));
      throw Exception(error['detail'] ?? 'Не вдалося відправити відповіді');
    }
  }

  // 5.1 Правильна відповідь на одне питання для самоперевірки
  // (GET /api/questions/{question_id}/answer)
  static Future<int?> fetchCorrectIndex(int questionId) async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/questions/$questionId/answer'))
        .timeout(const Duration(seconds: 3));

    if (response.statusCode == 200) {
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final raw = data['correct_index'];
      return raw is int ? raw : null;
    } else {
      final error = jsonDecode(utf8.decode(response.bodyBytes));
      throw Exception(error['detail'] ?? 'Не вдалося перевірити відповідь');
    }
  }

  // 6. Історія квитків (GET /api/tickets?username=...)
  static Future<List<dynamic>> fetchTicketsHistory(String username, {int limit = 20}) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/tickets?username=$username&limit=$limit'))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
      }
    } catch (e) {
      debugPrint('Помилка завантаження історії квитків: $e');
    }
    return [];
  }
  // 7. Очищення історії квитків (DELETE /api/tickets?username=...)
  static Future<bool> clearTicketsHistory(String username) async {
    try {
      final uri = Uri.parse('$baseUrl/api/tickets').replace(
        queryParameters: {'username': username},
      );
      final response = await http
          .delete(uri)
          .timeout(const Duration(seconds: 3));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Помилка очищення історії квитків: $e');
      return false;
    }
  }
}

