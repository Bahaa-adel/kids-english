import 'package:flutter/foundation.dart' show kIsWeb;

import '../../app/constants.dart';
import 'asset_checker.dart';
import 'clip_player.dart';
import 'speech_engine.dart';

/// Result of checking the device's text-to-speech capability.
enum VoiceCheckStatus {
  ready,
  noEngine,
  noEnglishVoice,
}

/// Details discovered during [SpeechService.initialize].
class VoiceCheckResult {
  const VoiceCheckResult({
    required this.status,
    this.selectedEnglishLocale,
    this.selectedEnglishVoice,
    this.selectedArabicLocale,
    this.selectedArabicVoice,
  });

  final VoiceCheckStatus status;
  final String? selectedEnglishLocale;
  final TtsVoiceInfo? selectedEnglishVoice;
  final String? selectedArabicLocale;
  final TtsVoiceInfo? selectedArabicVoice;

  bool get isReady => status == VoiceCheckStatus.ready;
  bool get hasArabicVoice => selectedArabicLocale != null;
}

/// Single speech coordinator for the entire app.
///
/// Playback order for any item:
/// 1. If `assets/audio/<id>.mp3` exists, play it via [ClipPlayer].
/// 2. Otherwise speak the text with [SpeechEngine] (`flutter_tts`).
class SpeechService {
  SpeechService({
    required this._engine,
    required this._clipPlayer,
    required this._assetChecker,
    double? normalRate,
    double? slowRate,
    this._slowClipRate = AppConstants.defaultClipSlowRate,
  })  : _normalRate = normalRate ??
            (kIsWeb
                ? AppConstants.webNormalSpeechRate
                : AppConstants.defaultNormalSpeechRate),
        _slowRate = slowRate ??
            (kIsWeb
                ? AppConstants.webSlowSpeechRate
                : AppConstants.defaultSlowSpeechRate);

  final SpeechEngine _engine;
  final ClipPlayer _clipPlayer;
  final AssetChecker _assetChecker;

  double _normalRate;
  double _slowRate;
  final double _slowClipRate;
  bool _soundEnabled = true;

  Future<VoiceCheckResult>? _initFuture;
  VoiceCheckResult? _lastResult;

  double get normalRate => _normalRate;
  double get slowRate => _slowRate;
  bool get soundEnabled => _soundEnabled;
  VoiceCheckResult? get lastVoiceCheck => _lastResult;

  void setSpeechRates({required double normal, required double slow}) {
    _normalRate = normal;
    _slowRate = slow;
  }

  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
    if (!enabled) {
      stop();
    }
  }

  /// Initialises the TTS engine once and caches the voice check result.
  /// Pass [forceRefresh] = true when retrying from the voice help screen.
  Future<VoiceCheckResult> initialize({bool forceRefresh = false}) {
    if (forceRefresh || _initFuture == null) {
      _initFuture = _doInitialize();
    }
    return _initFuture!;
  }

  Future<VoiceCheckResult> _doInitialize() async {
    if (kIsWeb) {
      // On web (especially iPad/iPhone Safari), speechSynthesis can stall or
      // report empty voices before a user gesture. Never hang or block startup
      // because all 152 MP3 clips play directly via HTML5 Audio.
      List<TtsVoiceInfo> voices = const [];
      List<String> languages = const [];
      try {
        voices = await _engine
            .getVoices()
            .timeout(const Duration(milliseconds: 1200));
        languages = await _engine
            .getLanguages()
            .timeout(const Duration(milliseconds: 1200));
      } catch (_) {}

      final englishVoice = _pickBestEnglishVoice(voices);
      final englishLocale =
          englishVoice?.normalizedLocale ??
              _pickBestEnglishLanguage(languages) ??
              'en-US';
      final arabicVoice = _pickBestArabicVoice(voices);
      final arabicLocale =
          arabicVoice?.normalizedLocale ?? _pickBestArabicLanguage(languages);

      final result = VoiceCheckResult(
        status: VoiceCheckStatus.ready,
        selectedEnglishLocale: englishLocale,
        selectedEnglishVoice: englishVoice,
        selectedArabicLocale: arabicLocale,
        selectedArabicVoice: arabicVoice,
      );
      _lastResult = result;
      return result;
    }

    final engines = await _engine.getEngines();
    final voices = await _engine.getVoices();
    final languages = await _engine.getLanguages();

    if (engines.isEmpty && voices.isEmpty && languages.isEmpty) {
      const result = VoiceCheckResult(status: VoiceCheckStatus.noEngine);
      _lastResult = result;
      return result;
    }

    final englishVoice = _pickBestEnglishVoice(voices);
    final englishLocale =
        englishVoice?.normalizedLocale ?? _pickBestEnglishLanguage(languages);

    if (englishLocale == null) {
      const result = VoiceCheckResult(status: VoiceCheckStatus.noEnglishVoice);
      _lastResult = result;
      return result;
    }

    final arabicVoice = _pickBestArabicVoice(voices);
    final arabicLocale =
        arabicVoice?.normalizedLocale ?? _pickBestArabicLanguage(languages);

    try {
      await _engine.awaitSpeakCompletion(false);
      await _engine.setVolume(1.0);
      await _engine.setPitch(1.0);
      await _engine.setSpeechRate(_normalRate);
      await _applyEnglishVoice(englishLocale, englishVoice);
    } catch (_) {
      // Keep result as ready; individual speak calls still handle errors.
    }

    final result = VoiceCheckResult(
      status: VoiceCheckStatus.ready,
      selectedEnglishLocale: englishLocale,
      selectedEnglishVoice: englishVoice,
      selectedArabicLocale: arabicLocale,
      selectedArabicVoice: arabicVoice,
    );
    _lastResult = result;
    return result;
  }

  /// Speaks a vocabulary word, sentence, or praise item.
  ///
  /// Checks `assets/audio/<id>.mp3` first; falls back to TTS when missing.
  Future<void> speakItem({
    required String id,
    required String text,
    bool slow = false,
  }) async {
    if (!_soundEnabled) return;
    final status = await initialize();
    await stop();

    final clipPath = '${AppConstants.audioAssetDir}/$id.mp3';
    if (await _assetChecker.exists(clipPath)) {
      try {
        await _clipPlayer.playAsset(
          clipPath,
          playbackRate: slow ? _slowClipRate : 1.0,
        );
      } catch (_) {
        // Ignore browser autoplay blocks on initial card load before first tap.
      }
      return;
    }

    if (!status.isReady || status.selectedEnglishLocale == null) return;

    // On web, flutter_tts's stop() calls speechSynthesis.cancel() which resets
    // its internal ttsState asynchronously; wait briefly so speak() is not dropped.
    if (kIsWeb) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }

    try {
      await _applyEnglishVoice(
        status.selectedEnglishLocale!,
        status.selectedEnglishVoice,
      );
      await _engine.setSpeechRate(slow ? _slowRate : _normalRate);
      await _engine.speak(text);
    } catch (_) {
      // Never crash or hang UI if platform TTS fails.
    }
  }

  /// Speaks a joyful English praise phrase (e.g. "Great job!").
  Future<void> speakPraise({int index = 0}) {
    const phrases = [
      ('praise_great_job', 'Great job!'),
      ('praise_awesome', 'Awesome!'),
      ('praise_well_done', 'Well done!'),
    ];
    final (id, text) = phrases[index.abs() % phrases.length];
    return speakItem(id: id, text: text);
  }

  /// Speaks a letter name and example word (e.g. "B. Ball.").
  /// Never sends phonetic approximations like "buh" to TTS.
  Future<void> speakLetter({
    required String letter,
    required String exampleWord,
    bool slow = false,
  }) async {
    final normalized = letter.trim().toLowerCase();
    await speakItem(
      id: 'letter_$normalized',
      text: '${letter.trim().toUpperCase()}. $exampleWord.',
      slow: slow,
    );
  }

  /// Returns true only when a recorded phoneme clip exists for [letter].
  Future<bool> hasPhonemeClip(String letter) {
    final normalized = letter.trim().toLowerCase();
    return _assetChecker
        .exists('${AppConstants.audioAssetDir}/phoneme_$normalized.mp3');
  }

  /// Plays the recorded phoneme clip for [letter] if it exists.
  Future<bool> playPhonemeClip(String letter, {bool slow = false}) async {
    if (!_soundEnabled) return false;
    final normalized = letter.trim().toLowerCase();
    final clipPath = '${AppConstants.audioAssetDir}/phoneme_$normalized.mp3';
    if (!await _assetChecker.exists(clipPath)) return false;

    await stop();
    await _clipPlayer.playAsset(
      clipPath,
      playbackRate: slow ? _slowClipRate : 1.0,
    );
    return true;
  }

  /// Speaks an Arabic UI instruction if a clip or Arabic voice is available.
  /// Returns `true` if spoken, or `false` if only the icon animation should run.
  Future<bool> speakArabicInstruction({
    String? clipId,
    required String text,
  }) async {
    if (!_soundEnabled) return false;
    final status = await initialize();
    await stop();

    if (clipId != null && clipId.isNotEmpty) {
      final clipPath = '${AppConstants.audioAssetDir}/$clipId.mp3';
      if (await _assetChecker.exists(clipPath)) {
        await _clipPlayer.playAsset(clipPath);
        return true;
      }
    }

    if (!status.hasArabicVoice || status.selectedArabicLocale == null) {
      return false;
    }

    await _engine.setLanguage(status.selectedArabicLocale!);
    if (status.selectedArabicVoice != null) {
      await _engine.setVoice(status.selectedArabicVoice!.toVoiceMap());
    }
    await _engine.setSpeechRate(_normalRate);
    await _engine.speak(text);
    return true;
  }

  /// Stops any active clip playback or TTS speech immediately.
  Future<void> stop() async {
    try {
      await _clipPlayer.stop();
    } catch (_) {}
    try {
      await _engine.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    await _clipPlayer.dispose();
  }

  Future<void> _applyEnglishVoice(String locale, TtsVoiceInfo? voice) async {
    await _engine.setLanguage(locale);
    if (voice != null) {
      await _engine.setVoice(voice.toVoiceMap());
    }
  }

  /// Selects the best English voice:
  /// en-US (offline -> online) -> en-GB (offline -> online) -> any en-* (offline -> online).
  static TtsVoiceInfo? _pickBestEnglishVoice(List<TtsVoiceInfo> voices) {
    final english = voices.where((v) {
      final lower = v.normalizedLocale.toLowerCase();
      return lower == 'en' || lower.startsWith('en-');
    }).toList();

    if (english.isEmpty) return null;

    int score(TtsVoiceInfo v) {
      final lower = v.normalizedLocale.toLowerCase();
      final localeRank = lower == 'en-us'
          ? 0
          : lower == 'en-gb'
              ? 2
              : 4;
      final offlinePenalty = v.isNetworkRequired ? 1 : 0;
      return localeRank + offlinePenalty;
    }

    english.sort((a, b) => score(a).compareTo(score(b)));
    return english.first;
  }

  static String? _pickBestEnglishLanguage(List<String> languages) {
    final normalized =
        languages.map((l) => l.replaceAll('_', '-').trim()).toList();
    for (final target in const ['en-us', 'en-gb']) {
      for (final lang in normalized) {
        if (lang.toLowerCase() == target) return lang;
      }
    }
    for (final lang in normalized) {
      final lower = lang.toLowerCase();
      if (lower == 'en' || lower.startsWith('en-')) return lang;
    }
    return null;
  }

  static TtsVoiceInfo? _pickBestArabicVoice(List<TtsVoiceInfo> voices) {
    final arabic = voices.where((v) {
      final lower = v.normalizedLocale.toLowerCase();
      return lower == 'ar' || lower.startsWith('ar-');
    }).toList();

    if (arabic.isEmpty) return null;
    arabic.sort((a, b) {
      final aNet = a.isNetworkRequired ? 1 : 0;
      final bNet = b.isNetworkRequired ? 1 : 0;
      return aNet.compareTo(bNet);
    });
    return arabic.first;
  }

  static String? _pickBestArabicLanguage(List<String> languages) {
    for (final lang in languages) {
      final norm = lang.replaceAll('_', '-').trim();
      final lower = norm.toLowerCase();
      if (lower == 'ar' || lower.startsWith('ar-')) return norm;
    }
    return null;
  }
}
