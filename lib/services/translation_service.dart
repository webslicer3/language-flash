import 'dart:convert';
import 'package:http/http.dart' as http;

class TranslationService {
  static const String _baseUrl = 'https://api.mymemory.translated.net/get';
  
  // Language codes mapping
  static const Map<String, String> _languageCodes = {
    'English': 'en',
    'French': 'fr',
    'Spanish': 'es',
    'German': 'de',
    'Italian': 'it',
    'Portuguese': 'pt',
    'Russian': 'ru',
    'Chinese': 'zh',
    'Japanese': 'ja',
    'Korean': 'ko',
    'Dutch': 'nl',
    'Greek': 'el',
    'Arabic': 'ar',
    'Hindi': 'hi',
    'Turkish': 'tr',
    'Polish': 'pl',
    'Swedish': 'sv',
    'Norwegian': 'no',
    'Danish': 'da',
    'Finnish': 'fi',
  };

  /// Translate text using MyMemory translation service
  static Future<String?> translate(
    String text,
    String targetLanguage,
    String sourceLanguage,
  ) async {
    try {
      final targetCode = _getLanguageCode(targetLanguage);
      final sourceCode = _getLanguageCode(sourceLanguage);

      final response = await http.get(
        Uri.parse('$_baseUrl?q=${Uri.encodeComponent(text)}&langpair=$sourceCode|$targetCode'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['responseStatus'] == 200) {
          return data['responseData']['translatedText'];
        } else {
          throw Exception('Translation failed: ${data['responseDetails']}');
        }
      } else {
        throw Exception('Translation failed: ${response.statusCode}');
      }
    } catch (e) {
      print('Translation error: $e');
      return null;
    }
  }

  /// Get language code from language name
  static String _getLanguageCode(String language) {
    return _languageCodes[language] ?? language.toLowerCase().substring(0, 2);
  }

  /// Get language name from language code
  static String getLanguageName(String code) {
    for (final entry in _languageCodes.entries) {
      if (entry.value == code) {
        return entry.key;
      }
    }
    return code;
  }

  /// Get available languages
  static List<String> getAvailableLanguages() {
    return _languageCodes.keys.toList();
  }
} 