import 'package:flutter_test/flutter_test.dart';
import 'package:kids_english/app/theme.dart';
import 'package:kids_english/features/parents/parent_gate_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ParentGateDialog blocks wrong answer and unlocks on correct multiplication',
      (tester) async {
    bool? gateResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  gateResult = await ParentGateDialog.show(
                    context,
                    leftOperand: 12,
                    rightOperand: 13,
                  );
                },
                child: const Text('فتح البوابة'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح البوابة'));
    await tester.pumpAndSettle();

    expect(find.text('12 × 13 = ?'), findsOneWidget);

    // Wrong answer -> dialog stays open with error message.
    await tester.enterText(find.byKey(const Key('parent_gate_input')), '99');
    await tester.tap(find.byKey(const Key('parent_gate_submit')));
    await tester.pumpAndSettle();
    expect(find.byType(ParentGateDialog), findsOneWidget);
    expect(gateResult, isNull);

    // Correct answer (12 * 13 = 156) -> unlocks and closes dialog.
    await tester.enterText(find.byKey(const Key('parent_gate_input')), '156');
    await tester.tap(find.byKey(const Key('parent_gate_submit')));
    await tester.pumpAndSettle();
    expect(find.byType(ParentGateDialog), findsNothing);
    expect(gateResult, isTrue);
  });
}

