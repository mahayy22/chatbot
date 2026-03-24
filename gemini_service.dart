import 'dart:convert';

import 'package:http/http.dart' as http;

import 'chat_message.dart';

class GeminiService {
  static const _maxOutputTokens = 4096;
  static const _maxContinuationPasses = 2;

  static Future<String> generateReply({
    required String apiKey,
    required String model,
    required List<ChatMessage> messages,
  }) async {
    final workingMessages = List<ChatMessage>.from(messages);
    final buffer = StringBuffer();

    for (var pass = 0; pass <= _maxContinuationPasses; pass++) {
      final result = await _generateSingleReply(
        apiKey: apiKey,
        model: model,
        messages: workingMessages,
      );

      if (buffer.isNotEmpty && result.text.isNotEmpty) {
        buffer.writeln();
        buffer.writeln();
      }
      buffer.write(result.text);

      if (result.finishReason != 'MAX_TOKENS') {
        final fullText = buffer.toString().trim();
        if (fullText.isEmpty) {
          throw 'Gemini returned an empty response. Try again or switch models in Settings.';
        }
        return fullText;
      }

      workingMessages.add(
        ChatMessage(
          role: ChatRole.model,
          text: result.text,
          createdAt: DateTime.now(),
        ),
      );
      workingMessages.add(
        ChatMessage(
          role: ChatRole.user,
          text:
              'Continue exactly from where you stopped. Do not repeat anything you already said.',
          createdAt: DateTime.now(),
        ),
      );
    }

    final partialText = buffer.toString().trim();
    if (partialText.isEmpty) {
      throw 'Gemini returned an empty response. Try again or switch models in Settings.';
    }
    return '$partialText\n\n[Response may be truncated.]';
  }

  static Future<_GeminiResult> _generateSingleReply({
    required String apiKey,
    required String model,
    required List<ChatMessage> messages,
  }) async {
    final response = await http.post(
      Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      ),
      headers: {'Content-Type': 'application/json', 'x-goog-api-key': apiKey},
      body: jsonEncode({
        'contents': messages.map(_messageToContent).toList(),
        'generationConfig': {
          'temperature': 0.7,
          'topP': 0.9,
          'maxOutputTokens': _maxOutputTokens,
        },
      }),
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 400) {
      final error = body['error'] as Map<String, dynamic>?;
      throw error?['message'] ?? 'HTTP ${response.statusCode}';
    }

    final candidates = body['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) {
      throw 'Gemini returned no response. Try again with a shorter prompt.';
    }

    final candidate = candidates.first as Map<String, dynamic>;
    final content = candidate['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>? ?? const [];
    final text = parts
        .map((part) => (part as Map<String, dynamic>)['text'])
        .whereType<String>()
        .join('\n')
        .trim();

    return _GeminiResult(
      text: text,
      finishReason: candidate['finishReason'] as String?,
    );
  }

  static Map<String, dynamic> _messageToContent(ChatMessage message) {
    return {
      'role': message.role == ChatRole.model ? 'model' : 'user',
      'parts': [
        {'text': message.text},
      ],
    };
  }
}

class _GeminiResult {
  const _GeminiResult({required this.text, required this.finishReason});

  final String text;
  final String? finishReason;
}
