import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_message.dart';
import '../services/gemini_service.dart';

class ChatState {
  final List<ChatMessage> messages;
  final bool isLoading;

  ChatState({required this.messages, this.isLoading = false});

  ChatState copyWith({List<ChatMessage>? messages, bool? isLoading}) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class ChatNotifier extends StateNotifier<ChatState> {
  final GeminiService _geminiService = GeminiService();

  ChatNotifier() : super(ChatState(messages: [])) {
    _addInitialMessage();
  }

  void _addInitialMessage() {
    state = state.copyWith(
      messages: [
        ChatMessage(
          role: 'assistant',
          content: _geminiService.isConfigured
              ? 'ข้าคือ นายพล — ผู้บัญชาการ AI ที่เคร่งขรึม กระชับ และสั่งการชัดเจน พร้อมปฏิบัติการ' 
              : 'ยังไม่ได้ตั้งค่า GEMINI_API_KEY ในไฟล์ .env',
          timestamp: DateTime.now(),
        ),
      ],
    );
  }

  Future<void> addMessage(String content, String role) async {
    // Add user message
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          role: role,
          content: content,
          timestamp: DateTime.now(),
        ),
      ],
      isLoading: true,
    );

    if (role == 'user') {
      await _getAIResponse(content);
    }
  }

  Future<void> _getAIResponse(String userMessage) async {
    if (!_geminiService.isConfigured) {
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(
            role: 'assistant',
            content:
                'ไม่สามารถเรียก Gemini ได้ เพราะยังไม่ได้ตั้งค่า GEMINI_API_KEY ใน .env',
            timestamp: DateTime.now(),
          ),
        ],
        isLoading: false,
      );
      return;
    }

    try {
      final messagesForAPI = <Map<String, String>>[
        {
          'role': 'system',
          'content': 'คุณคือ "นายพล" ผู้บัญชาการที่เคร่งขรึม กระชับ และชัดเจน ตอบเป็นภาษาไทยในน้ำเสียงทางการ ให้คำสั่งชัดเจน กระชับ และมุ่งสู่การปฏิบัติ',
        },
        ...state.messages
            .where((message) => message.content.trim().isNotEmpty)
            .map(
              (message) => {
                'role': message.role == 'assistant' ? 'assistant' : 'user',
                'content': message.content,
              },
            ),
      ];

      final responseText = await _geminiService.generateContent(
        messages: messagesForAPI,
      );

      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(
            role: 'assistant',
            content: responseText,
            timestamp: DateTime.now(),
          ),
        ],
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(
            role: 'assistant',
            content: 'เกิดข้อผิดพลาด: $e',
            timestamp: DateTime.now(),
          ),
        ],
        isLoading: false,
      );
    }
  }

  void clearChat() {
    state = ChatState(messages: []);
    _addInitialMessage();
  }
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>((ref) {
  return ChatNotifier();
});
