import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/app_constants.dart';

class AiService {
  // TODO: Replace with your actual Anthropic API Key
  static const String _apiKey = 'YOUR_ANTHROPIC_API_KEY';
  static const String _baseUrl = 'https://api.anthropic.com/v1/messages';

  static Future<String> getClaudeResponse(String userMessage, List<Map<String, String>> history) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'x-api-key': _apiKey,
          'anthropic-version': '2023-06-01',
          'content-type': 'application/json',
        },
        body: jsonEncode({
          'model': 'claude-3-5-sonnet-20240620',
          'max_tokens': 1024,
          'system': "You are 'Robina AI', a helpful matrimonial assistant for 'Robina Matrimonial' app. "
                    "Your goal is to help users find matches, explain app features, and give relationship advice. "
                    "Keep answers concise, polite, and use a mix of English and Roman Urdu where appropriate. "
                    "App Features: Premium plans, Profile Verification (Yellow Badge), AI Matching, Privacy controls.",
          'messages': [
            ...history,
            {'role': 'user', 'content': userMessage}
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['content'][0]['text'];
      } else {
        print('Claude Error: ${response.body}');
        return "Maaf kijiye, main abhi respond nahi kar pa raha hoon. Dobara koshish karein.";
      }
    } catch (e) {
      print('AI Service Error: $e');
      return "Connection ka kuch masla hai. Please internet check karein.";
    }
  }
}
