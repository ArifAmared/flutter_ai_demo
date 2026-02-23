import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class GeminiService {
  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  String get _apiKey => dotenv.env['GEMINI_API_KEY']?.trim() ?? '';
  bool get isConfigured => _apiKey.isNotEmpty;

  Future<String> generateContent({
    required List<Map<String, String>> messages,
    double temperature = 0.7,
  }) async {
    if (!isConfigured) {
      throw StateError('Missing GEMINI_API_KEY in .env! กลับไปเช็คเดี๋ยวนี้!');
    }

    // แยก System Instruction ออกมาจากข้อความปกติ
    String? systemInstructionText;
    final contents = <Map<String, dynamic>>[];

    for (final message in messages) {
      final role = message['role'];
      final content = message['content']?.trim() ?? '';

      // ข้ามข้อความว่างเปล่า อย่าส่งไปเปลืองโควต้า!
      if (content.isEmpty) continue;

      if (role == 'system') {
        // เก็บ System Message ไว้แยกต่างหาก
        systemInstructionText = content;
        continue;
      }

      // แปลง Role ให้ตรงกับระบบของ Gemini
      contents.add({
        'role': role == 'assistant' ? 'model' : 'user',
        'parts': [
          {'text': content}
        ]
      });
    }

    // กฎเหล็ก: ต้องมีข้อความของ User อย่างน้อย 1 ข้อความเสมอ!
    if (contents.isEmpty) {
      contents.add({
        'role': 'user',
        'parts': [
          {'text': 'Hello'}
        ]
      });
    }

    // สร้าง Body สำหรับ Request
    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': {
        'temperature': temperature,
      },
    };

    // ถ้ามี System Instruction ให้ใส่เข้าไปที่ Root level แบบนี้!
    if (systemInstructionText != null) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemInstructionText}
        ]
      };
    }

    final uri = Uri.parse('$_endpoint?key=$_apiKey');

    try {
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      
      if (response.statusCode >= 400) {
        final error = decoded['error'] as Map<String, dynamic>?;
        final message = error?['message']?.toString() ?? 'Gemini API แจ้งข้อผิดพลาดที่ไม่ทราบสาเหตุ!';
        throw Exception(message);
      }

      final candidates = decoded['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) {
        throw Exception('Gemini ไม่ส่งคำตอบกลับมา (No candidates)!');
      }

      final first = candidates.first as Map<String, dynamic>;
      final content = first['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts == null || parts.isEmpty) {
        throw Exception('คำตอบที่ได้ไม่มีข้อมูลส่วน Text (No parts)!');
      }

      final text = (parts.first as Map<String, dynamic>)['text']?.toString() ?? '';

      if (text.trim().isEmpty) {
        throw Exception('Gemini ส่งข้อความว่างเปล่ากลับมา!');
      }

      return text.trim();
      
    } catch (e) {
      // เพิ่มการจับ Error เผื่อเน็ตหลุดหรือมีปัญหาอื่นๆ!
      throw Exception('รายงานสถานการณ์! เกิดข้อผิดพลาดในการเชื่อมต่อ: $e');
    }
  }
}