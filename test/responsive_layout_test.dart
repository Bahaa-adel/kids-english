import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english/app/theme.dart';
import 'package:kids_english/core/content/content_providers.dart';
import 'package:kids_english/core/content/models.dart';
import 'package:kids_english/core/speech/speech_providers.dart';
import 'package:kids_english/core/speech/speech_service.dart';
import 'package:kids_english/features/home/home_screen.dart';
import 'package:kids_english/features/parents/parents_screen.dart';
import 'package:kids_english/features/unit/learn_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'speech_service_test.dart';

const _sampleCatalog = UnitsCatalog(
  version: 1,
  units: [
    LessonUnit(
      id: 'colors',
      order: 1,
      titleEn: 'Colors',
      titleAr: 'الألوان',
      colorHex: '#EF4444',
      words: [
        WordItem(
          id: 'colors_red',
          en: 'red',
          ar: 'أحمر',
          image: 'assets/images/colors_red.png',
        ),
      ],
    ),
  ],
);

Future<void> _pumpOnSize(
  WidgetTester tester,
  Size size,
  Widget child,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  SharedPreferences.setMockInitialValues({});
  final speech = SpeechService(
    engine: FakeSpeechEngine(),
    clipPlayer: FakeClipPlayer(),
    assetChecker: FakeAssetChecker({}),
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        speechServiceProvider.overrideWithValue(speech),
        unitsCatalogProvider.overrideWith((ref) async => _sampleCatalog),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('HomeScreen renders cleanly on small phone (360x640) and tablet (800x1280)',
      (tester) async {
    await _pumpOnSize(tester, const Size(360, 640), const HomeScreen());
    expect(find.text('الألوان'), findsOneWidget);

    await _pumpOnSize(tester, const Size(800, 1280), const HomeScreen());
    expect(find.text('الألوان'), findsOneWidget);
  });

  testWidgets('LearnScreen and ParentsScreen render cleanly on small phone and tablet',
      (tester) async {
    await _pumpOnSize(
      tester,
      const Size(360, 640),
      const LearnScreen(unitId: 'colors'),
    );
    expect(find.text('red'), findsOneWidget);

    await _pumpOnSize(
      tester,
      const Size(800, 1280),
      const ParentsScreen(),
    );
    expect(find.text('ركن الوالدين'), findsOneWidget);
  });
}

