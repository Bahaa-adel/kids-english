import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/turtle_icon.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/speech/speech_service.dart';

/// Spoken sentences screen for a unit (2 sentences per unit).
class SentencesScreen extends ConsumerStatefulWidget {
  const SentencesScreen({
    super.key,
    required this.unitId,
  });

  final String unitId;

  @override
  ConsumerState<SentencesScreen> createState() => _SentencesScreenState();
}

class _SentencesScreenState extends ConsumerState<SentencesScreen> {
  int _index = 0;
  bool _showArabic = false;
  String? _lastAutoSpokenId;
  SpeechService? _speechService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speechService = ref.read(speechServiceProvider);
  }

  @override
  void dispose() {
    _speechService?.stop();
    super.dispose();
  }

  void _speak(SentenceItem sentence, {bool slow = false}) {
    ref.read(speechServiceProvider).speakItem(
          id: sentence.id,
          text: sentence.en,
          slow: slow,
        );
  }

  void _scheduleAutoSpeak(SentenceItem sentence) {
    if (_lastAutoSpokenId == sentence.id) return;
    _lastAutoSpokenId = sentence.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _speak(sentence);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sentencesAsync = ref.watch(sentencesCatalogProvider);
    final unitsAsync = ref.watch(unitsCatalogProvider);
    final unit = unitsAsync.asData?.value.findById(widget.unitId);
    final accent = unit?.color ?? AppConstants.primaryTeal;
    final theme = Theme.of(context);

    return sentencesAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل الجمل')),
      ),
      data: (catalog) {
        final items = catalog.forUnit(widget.unitId);
        if (items.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('لا توجد جمل لهذه الوحدة')),
          );
        }

        final sentence = items[_index.clamp(0, items.length - 1)];
        _scheduleAutoSpeak(sentence);

        return Scaffold(
          appBar: AppBar(
            leadingWidth: 76,
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: IconButton(
                onPressed: () {
                  ref.read(speechServiceProvider).stop();
                  context.pop();
                },
                icon: const Icon(Icons.arrow_back_rounded, size: 32),
                tooltip: 'رجوع',
                style: IconButton.styleFrom(
                  minimumSize: const Size(
                    AppConstants.minChildTargetSize,
                    AppConstants.minChildTargetSize,
                  ),
                ),
              ),
            ),
            title: const Text('جمل قصيرة'),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      '${_index + 1} من ${items.length}',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      Expanded(
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(32),
                          elevation: 3,
                          child: InkWell(
                            onTap: () => _speak(sentence),
                            borderRadius: BorderRadius.circular(32),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.3),
                                  width: 3,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Image.asset(
                                        sentence.image,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      sentence.en,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.displaySmall
                                          ?.copyWith(fontSize: 34),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  SizedBox(
                                    height: AppConstants.minChildTargetSize,
                                    child: TextButton.icon(
                                      onPressed: () {
                                        setState(
                                          () => _showArabic = !_showArabic,
                                        );
                                      },
                                      style: TextButton.styleFrom(
                                        backgroundColor: _showArabic
                                            ? accent.withValues(alpha: 0.14)
                                            : const Color(0xFFF1F5F9),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 22,
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(22),
                                        ),
                                      ),
                                      icon: Icon(
                                        _showArabic
                                            ? Icons.visibility_rounded
                                            : Icons.translate_rounded,
                                        color: accent,
                                        size: 26,
                                      ),
                                      label: Text(
                                        _showArabic
                                            ? sentence.ar
                                            : 'المعنى بالعربية',
                                        style:
                                            theme.textTheme.titleLarge?.copyWith(
                                          color: _showArabic
                                              ? accent
                                              : AppConstants.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Material(
                            color: accent,
                            shape: const CircleBorder(),
                            elevation: 3,
                            child: InkWell(
                              onTap: () => _speak(sentence),
                              customBorder: const CircleBorder(),
                              child: const SizedBox(
                                width: 72,
                                height: 72,
                                child: Icon(
                                  Icons.volume_up_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Material(
                            color: AppConstants.accentAmber,
                            shape: const CircleBorder(),
                            elevation: 3,
                            child: InkWell(
                              onTap: () => _speak(sentence, slow: true),
                              customBorder: const CircleBorder(),
                              child: const SizedBox(
                                width: 72,
                                height: 72,
                                child: Center(
                                  child: TurtleIcon(
                                    size: 36,
                                    color: AppConstants.textDark,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: AppConstants.minChildTargetSize,
                              child: OutlinedButton.icon(
                                onPressed: _index > 0
                                    ? () {
                                        setState(() {
                                          _index--;
                                          _showArabic = false;
                                        });
                                        _lastAutoSpokenId = items[_index].id;
                                        _speak(items[_index]);
                                      }
                                    : null,
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 28,
                                ),
                                label: const Text('السابق'),
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  textStyle: const TextStyle(
                                    fontFamily: AppConstants.fontFamily,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: AppConstants.minChildTargetSpacing,
                          ),
                          Expanded(
                            child: SizedBox(
                              height: AppConstants.minChildTargetSize,
                              child: FilledButton.icon(
                                onPressed: () {
                                  if (_index + 1 >= items.length) {
                                    ref.read(speechServiceProvider).stop();
                                    context.pop();
                                  } else {
                                    setState(() {
                                      _index++;
                                      _showArabic = false;
                                    });
                                    _lastAutoSpokenId = items[_index].id;
                                    _speak(items[_index]);
                                  }
                                },
                                iconAlignment: IconAlignment.end,
                                icon: Icon(
                                  _index == items.length - 1
                                      ? Icons.check_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 28,
                                ),
                                label: Text(
                                  _index == items.length - 1 ? 'إنهاء' : 'التالي',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

