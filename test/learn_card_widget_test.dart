import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kids_english/app/theme.dart';
import 'package:kids_english/core/content/content_providers.dart';
import 'package:kids_english/core/content/models.dart';
import 'package:kids_english/core/speech/speech_providers.dart';
import 'package:kids_english/core/speech/speech_service.dart';
import 'package:kids_english/features/splash/voice_help_screen.dart';
import 'package:kids_english/features/unit/learn_screen.dart';

import 'speech_service_test.dart';

const _testAnimalsCatalog = UnitsCatalog(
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
      ],
    ),
  ],
);

void main() {
  testWidgets('LearnScreen auto-speaks, replays slow, and reveals Arabic on tap',
      (tester) async {
    final fakeEngine = FakeSpeechEngine();
    final speechService = SpeechService(
      engine: fakeEngine,
      clipPlayer: FakeClipPlayer(),
      assetChecker: FakeAssetChecker({}),
      normalRate: 0.42,
      slowRate: 0.25,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          speechServiceProvider.overrideWithValue(speechService),
          unitsCatalogProvider.overrideWith(
            (ref) async => _testAnimalsCatalog,
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const LearnScreen(unitId: 'animals'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // First word is shown and auto-spoken.
    expect(find.text('cat'), findsOneWidget);
    expect(find.text('قطة'), findsNothing);
    expect(fakeEngine.spokenTexts, ['cat']);
    expect(fakeEngine.lastRate, 0.42);

    // Tap turtle button -> speaks slowly.
    await tester.tap(find.byKey(const Key('learn_slow_button')));
    await tester.pump();
    expect(fakeEngine.spokenTexts, ['cat', 'cat']);
    expect(fakeEngine.lastRate, 0.25);

    // Tap Arabic toggle -> reveals Arabic meaning.
    await tester.tap(find.byKey(const Key('learn_arabic_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('قطة'), findsOneWidget);

    // Tap Next -> advances to dog, hides Arabic, speaks dog.
    await tester.tap(find.byKey(const Key('learn_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('dog'), findsOneWidget);
    expect(find.text('كلب'), findsNothing);
    expect(fakeEngine.spokenTexts.last, 'dog');
    expect(fakeEngine.lastRate, 0.42);

    // Tap Finish -> shows completion view.
    await tester.tap(find.byKey(const Key('learn_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('أحسنت!'), findsOneWidget);
  });

  testWidgets('VoiceHelpScreen shows Arabic guidance and retries check',
      (tester) async {
    final fakeEngine = FakeSpeechEngine(
      engines: const ['com.google.android.tts'],
      voices: const [],
      languages: const ['ar-SA'],
    );
    final speechService = SpeechService(
      engine: fakeEngine,
      clipPlayer: FakeClipPlayer(),
      assetChecker: FakeAssetChecker({}),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          speechServiceProvider.overrideWithValue(speechService),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const VoiceHelpScreen(
            initialStatus: VoiceCheckStatus.noEnglishVoice,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('يلزم تثبيت الصوت الإنجليزي'), findsOneWidget);
    expect(find.text('حاول مرة أخرى'), findsOneWidget);

    await tester.ensureVisible(find.text('حاول مرة أخرى'));
    await tester.tap(find.text('حاول مرة أخرى'));
    await tester.pumpAndSettle();
    expect(find.text('يلزم تثبيت الصوت الإنجليزي'), findsOneWidget);
  });
}
