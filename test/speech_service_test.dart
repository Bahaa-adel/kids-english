import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english/core/speech/asset_checker.dart';
import 'package:kids_english/core/speech/clip_player.dart';
import 'package:kids_english/core/speech/speech_engine.dart';
import 'package:kids_english/core/speech/speech_service.dart';

class FakeSpeechEngine implements SpeechEngine {
  FakeSpeechEngine({
    this.engines = const ['com.google.android.tts'],
    this.voices = const [
      TtsVoiceInfo(name: 'en-us-x-sfg-local', locale: 'en-US'),
    ],
    this.languages = const ['en-US'],
  });

  List<String> engines;
  List<TtsVoiceInfo> voices;
  List<String> languages;

  final List<String> log = [];
  final List<String> spokenTexts = [];
  double? lastRate;
  String? lastLanguage;
  Map<String, String>? lastVoice;
  int stopCount = 0;

  @override
  Future<List<String>> getEngines() async => engines;

  @override
  Future<List<TtsVoiceInfo>> getVoices() async => voices;

  @override
  Future<List<String>> getLanguages() async => languages;

  @override
  Future<void> setLanguage(String language) async {
    lastLanguage = language;
    log.add('setLanguage:$language');
  }

  @override
  Future<void> setVoice(Map<String, String> voice) async {
    lastVoice = voice;
    log.add('setVoice:${voice['name']}');
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    lastRate = rate;
    log.add('setRate:$rate');
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setPitch(double pitch) async {}

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) async {}

  @override
  Future<void> speak(String text) async {
    spokenTexts.add(text);
    log.add('speak:$text');
  }

  @override
  Future<void> stop() async {
    stopCount++;
    log.add('stop');
  }
}

class FakeClipPlayer implements ClipPlayer {
  final List<String> playedAssets = [];
  final List<double> playedRates = [];
  int stopCount = 0;

  @override
  Future<void> playAsset(String assetPath, {double playbackRate = 1.0}) async {
    playedAssets.add(assetPath);
    playedRates.add(playbackRate);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> dispose() async {}
}

class FakeAssetChecker implements AssetChecker {
  FakeAssetChecker(this.existingAssets);

  final Set<String> existingAssets;

  @override
  Future<bool> exists(String assetPath) async =>
      existingAssets.contains(assetPath);
}

void main() {
  group('SpeechService', () {
    test('plays bundled mp3 clip first and skips TTS when clip exists', () async {
      final engine = FakeSpeechEngine();
      final player = FakeClipPlayer();
      final assets = FakeAssetChecker({'assets/audio/animals_cat.mp3'});

      final service = SpeechService(
        engine: engine,
        clipPlayer: player,
        assetChecker: assets,
      );

      await service.speakItem(id: 'animals_cat', text: 'cat');

      expect(player.playedAssets, ['assets/audio/animals_cat.mp3']);
      expect(player.playedRates, [1.0]);
      expect(engine.spokenTexts, isEmpty);
      expect(engine.stopCount, 1);
      expect(player.stopCount, 1);
    });

    test('falls back to TTS when mp3 clip is missing and respects slow rate', () async {
      final engine = FakeSpeechEngine();
      final player = FakeClipPlayer();
      final assets = FakeAssetChecker({});

      final service = SpeechService(
        engine: engine,
        clipPlayer: player,
        assetChecker: assets,
        normalRate: 0.42,
        slowRate: 0.25,
      );

      await service.speakItem(id: 'animals_dog', text: 'dog', slow: false);
      expect(engine.spokenTexts, ['dog']);
      expect(engine.lastRate, 0.42);

      await service.speakItem(id: 'animals_dog', text: 'dog', slow: true);
      expect(engine.spokenTexts, ['dog', 'dog']);
      expect(engine.lastRate, 0.25);
      expect(player.playedAssets, isEmpty);
    });

    test('prefers en-US offline voice over en-US network and en-GB', () async {
      final engine = FakeSpeechEngine(
        voices: const [
          TtsVoiceInfo(
            name: 'en-gb-offline',
            locale: 'en-GB',
            isNetworkRequired: false,
          ),
          TtsVoiceInfo(
            name: 'en-us-network',
            locale: 'en-US',
            isNetworkRequired: true,
          ),
          TtsVoiceInfo(
            name: 'en-us-local',
            locale: 'en-US',
            isNetworkRequired: false,
          ),
        ],
      );
      final service = SpeechService(
        engine: engine,
        clipPlayer: FakeClipPlayer(),
        assetChecker: FakeAssetChecker({}),
      );

      final check = await service.initialize();
      expect(check.isReady, isTrue);
      expect(check.selectedEnglishVoice?.name, 'en-us-local');
    });

    test('falls back to en-GB when en-US is unavailable', () async {
      final engine = FakeSpeechEngine(
        voices: const [
          TtsVoiceInfo(name: 'en-au-local', locale: 'en-AU'),
          TtsVoiceInfo(name: 'en-gb-local', locale: 'en-GB'),
        ],
      );
      final service = SpeechService(
        engine: engine,
        clipPlayer: FakeClipPlayer(),
        assetChecker: FakeAssetChecker({}),
      );

      final check = await service.initialize();
      expect(check.isReady, isTrue);
      expect(check.selectedEnglishLocale, 'en-GB');
    });

    test('reports noEngine when engine, voices, and languages are all empty', () async {
      final engine = FakeSpeechEngine(
        engines: const [],
        voices: const [],
        languages: const [],
      );
      final service = SpeechService(
        engine: engine,
        clipPlayer: FakeClipPlayer(),
        assetChecker: FakeAssetChecker({}),
      );

      final check = await service.initialize();
      expect(check.status, VoiceCheckStatus.noEngine);
      expect(check.isReady, isFalse);
    });

    test('reports noEnglishVoice when only Arabic voice is installed', () async {
      final engine = FakeSpeechEngine(
        voices: const [TtsVoiceInfo(name: 'ar-local', locale: 'ar-SA')],
        languages: const ['ar-SA'],
      );
      final service = SpeechService(
        engine: engine,
        clipPlayer: FakeClipPlayer(),
        assetChecker: FakeAssetChecker({}),
      );

      final check = await service.initialize();
      expect(check.status, VoiceCheckStatus.noEnglishVoice);
      expect(check.isReady, isFalse);
    });

    test('speaks letter name with example word and checks phoneme clip', () async {
      final engine = FakeSpeechEngine();
      final assets = FakeAssetChecker({'assets/audio/phoneme_b.mp3'});
      final service = SpeechService(
        engine: engine,
        clipPlayer: FakeClipPlayer(),
        assetChecker: assets,
      );

      await service.speakLetter(letter: 'B', exampleWord: 'Ball');
      expect(engine.spokenTexts, ['B. Ball.']);
      expect(await service.hasPhonemeClip('B'), isTrue);
      expect(await service.hasPhonemeClip('C'), isFalse);
    });

    test('Arabic instruction returns false cleanly when no Arabic voice exists', () async {
      final engine = FakeSpeechEngine();
      final service = SpeechService(
        engine: engine,
        clipPlayer: FakeClipPlayer(),
        assetChecker: FakeAssetChecker({}),
      );

      final spoken = await service.speakArabicInstruction(text: 'اختر الصورة');
      expect(spoken, isFalse);
      expect(engine.spokenTexts, isEmpty);
    });
  });
}

