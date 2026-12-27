import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english/app/theme.dart';
import 'package:kids_english/core/content/content_providers.dart';
import 'package:kids_english/core/content/models.dart';
import 'package:kids_english/core/speech/sfx_service.dart';
import 'package:kids_english/core/speech/speech_providers.dart';
import 'package:kids_english/core/speech/speech_service.dart';
import 'package:kids_english/features/games/unit_quiz_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'speech_service_test.dart';

class FakeSfxService extends SfxService {
  int correctCount = 0;
  int gentleCount = 0;
  int celebrateCount = 0;

  @override
  Future<void> playCorrect() async => correctCount++;

  @override
  Future<void> playGentleTryAgain() async => gentleCount++;

  @override
  Future<void> playCelebrate() async => celebrateCount++;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

const _quizTestCatalog = UnitsCatalog(
  version: 1,
  units: [
    LessonUnit(
      id: 'animals',
      order: 3,
      titleEn: 'Animals',
      titleAr: 'الحيوانات',
      colorHex: '#2BB673',
      words: [
        WordItem(
          id: 'animals_cat',
          en: 'cat',
          ar: 'قطة',
          image: 'assets/images/animals_cat.png',
        ),
        WordItem(
          id: 'animals_dog',
          en: 'dog',
          ar: 'كلب',
          image: 'assets/images/animals_dog.png',
        ),
        WordItem(
          id: 'animals_bird',
          en: 'bird',
          ar: 'عصفور',
          image: 'assets/images/animals_bird.png',
        ),
      ],
    ),
  ],
);

void main() {
  testWidgets('UnitQuizScreen handles wrong tries gently and highlights answer after 2 misses',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    SharedPreferences.setMockInitialValues({});
    final fakeEngine = FakeSpeechEngine();
    final fakeSfx = FakeSfxService();
    final speechService = SpeechService(
      engine: fakeEngine,
      clipPlayer: FakeClipPlayer(),
      assetChecker: FakeAssetChecker({}),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          speechServiceProvider.overrideWithValue(speechService),
          sfxServiceProvider.overrideWithValue(fakeSfx),
          unitsCatalogProvider.overrideWith((ref) async => _quizTestCatalog),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const UnitQuizScreen(unitId: 'animals', randomSeed: 7),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // First question is listenPickPicture and auto-speaks the target word.
    expect(fakeEngine.spokenTexts, isNotEmpty);
    final targetWord = fakeEngine.spokenTexts.first;
    final allWords = _quizTestCatalog.units.first.words;
    final wrongWord = allWords.firstWhere((w) => w.en != targetWord);
    final targetItem = allWords.firstWhere((w) => w.en == targetWord);

    // 1st wrong tap -> gentle feedback, Next remains disabled.
    final wrongFinder = find.byKey(Key('quiz_option_${wrongWord.id}'));
    await tester.ensureVisible(wrongFinder);
    await tester.tap(wrongFinder);
    await tester.pump();
    expect(fakeSfx.gentleCount, 1);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

    // 2nd wrong tap -> highlights correct answer and speaks it.
    await tester.tap(wrongFinder);
    await tester.pump();
    expect(fakeSfx.gentleCount, 2);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(fakeEngine.spokenTexts.last, targetWord);

    // Tapping the correct answer plays correct chime and enables Next.
    final targetFinder = find.byKey(Key('quiz_option_${targetItem.id}'));
    await tester.ensureVisible(targetFinder);
    await tester.tap(targetFinder);
    await tester.pump();
    expect(fakeSfx.correctCount, 1);

    final nextBtn = tester.widget<FilledButton>(
      find.byKey(const Key('quiz_next_button')),
    );
    expect(nextBtn.onPressed, isNotNull);
  });
}
