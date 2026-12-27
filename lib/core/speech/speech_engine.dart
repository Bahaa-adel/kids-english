import 'package:flutter_tts/flutter_tts.dart';

/// Metadata describing an installed text-to-speech voice.
class TtsVoiceInfo {
  const TtsVoiceInfo({
    required this.name,
    required this.locale,
    this.isNetworkRequired = false,
  });

  final String name;
  final String locale;
  final bool isNetworkRequired;

  /// Normalized BCP-47 tag with hyphens (e.g. `en-US`).
  String get normalizedLocale => locale.replaceAll('_', '-');

  Map<String, String> toVoiceMap() => {'name': name, 'locale': locale};
}

/// Abstraction over the platform TTS engine so [SpeechService] can be tested
/// with a fake engine and no screen imports `flutter_tts` directly.
abstract class SpeechEngine {
  Future<List<String>> getEngines();
  Future<List<TtsVoiceInfo>> getVoices();
  Future<List<String>> getLanguages();
  Future<void> setLanguage(String language);
  Future<void> setVoice(Map<String, String> voice);
  Future<void> setSpeechRate(double rate);
  Future<void> setVolume(double volume);
  Future<void> setPitch(double pitch);
  Future<void> awaitSpeakCompletion(bool awaitCompletion);
  Future<void> speak(String text);
  Future<void> stop();
}

/// Production [SpeechEngine] backed by `flutter_tts`.
class FlutterTtsEngine implements SpeechEngine {
  FlutterTtsEngine({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;

  @override
  Future<List<String>> getEngines() async {
    try {
      final raw = await _tts.getEngines;
      if (raw is List) {
        return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
      }
    } catch (_) {
      // Some platforms do not implement getEngines; handled by SpeechService.
    }
    return const [];
  }

  @override
  Future<List<TtsVoiceInfo>> getVoices() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is List) {
        final voices = <TtsVoiceInfo>[];
        for (final entry in raw) {
          if (entry is Map) {
            final name = (entry['name'] ?? '').toString().trim();
            final locale = (entry['locale'] ?? '').toString().trim();
            if (name.isEmpty || locale.isEmpty) continue;

            final networkRaw = entry['network_required'] ??
                entry['networkRequired'] ??
                entry['isNetworkConnectionRequired'];
            final isNetwork = _parseBool(networkRaw) ||
                name.toLowerCase().contains('-network');

            voices.add(
              TtsVoiceInfo(
                name: name,
                locale: locale,
                isNetworkRequired: isNetwork,
              ),
            );
          }
        }
        return voices;
      }
    } catch (_) {
      // Handled gracefully by SpeechService.
    }
    return const [];
  }

  @override
  Future<List<String>> getLanguages() async {
    try {
      final raw = await _tts.getLanguages;
      if (raw is List) {
        return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
      }
    } catch (_) {
      // Handled gracefully by SpeechService.
    }
    return const [];
  }

  @override
  Future<void> setLanguage(String language) async {
    await _tts.setLanguage(language);
  }

  @override
  Future<void> setVoice(Map<String, String> voice) async {
    await _tts.setVoice(voice);
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  @override
  Future<void> setVolume(double volume) async {
    await _tts.setVolume(volume);
  }

  @override
  Future<void> setPitch(double pitch) async {
    await _tts.setPitch(pitch);
  }

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) async {
    await _tts.awaitSpeakCompletion(awaitCompletion);
  }

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }

  static bool _parseBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }
}

