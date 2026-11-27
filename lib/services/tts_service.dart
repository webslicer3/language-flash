import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/languages.dart';

/// Thin wrapper over on-device text-to-speech (free, offline).
class TtsService {
  TtsService._();
  static final TtsService instance = TtsService._();

  final FlutterTts _tts = FlutterTts();
  bool _configured = false;

  // ISO 639-1 -> BCP-47 locale for the common voices on iOS/Android.
  static const Map<String, String> _locales = {
    'el': 'el-GR',
    'nl': 'nl-NL',
    'es': 'es-ES',
    'fr': 'fr-FR',
    'de': 'de-DE',
    'it': 'it-IT',
    'pt': 'pt-PT',
    'ru': 'ru-RU',
    'ja': 'ja-JP',
    'ko': 'ko-KR',
    'zh': 'zh-CN',
    'en': 'en-GB',
    'ar': 'ar-SA',
    'tr': 'tr-TR',
    'pl': 'pl-PL',
    'sv': 'sv-SE',
    'no': 'nb-NO',
    'fi': 'fi-FI',
    'da': 'da-DK',
    'cs': 'cs-CZ',
    'hu': 'hu-HU',
    'he': 'he-IL',
    'hi': 'hi-IN',
    'th': 'th-TH',
    'vi': 'vi-VN',
    'id': 'id-ID',
    'ms': 'ms-MY',
    'ro': 'ro-RO',
    'uk': 'uk-UA',
    'bg': 'bg-BG',
    'hr': 'hr-HR',
    'sk': 'sk-SK',
    'ca': 'ca-ES',
  };

  /// Resolve a locale from a list's `languageCode` (preferred) or its
  /// human-readable `language` name.
  static String? localeFor({String? languageCode, String? language}) {
    final code = (languageCode != null && languageCode.isNotEmpty)
        ? languageCode
        : (language != null ? supportedLanguages[language] : null);
    if (code == null) return null;
    return _locales[code] ?? code;
  }

  Future<void> _configure() async {
    if (_configured) return;
    _configured = true;
    try {
      await _tts.setSpeechRate(0.45);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [IosTextToSpeechAudioCategoryOptions.mixWithOthers],
        );
      }
    } catch (e) {
      debugPrint('TTS configure failed: $e');
    }
  }

  Future<void> speak(String text, {String? languageCode, String? language}) async {
    if (text.trim().isEmpty) return;
    await _configure();
    try {
      final locale = localeFor(languageCode: languageCode, language: language);
      if (locale != null) await _tts.setLanguage(locale);
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak failed: $e');
    }
  }

  Future<void> stop() => _tts.stop();
}
