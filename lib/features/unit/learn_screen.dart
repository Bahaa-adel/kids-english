import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/turtle_icon.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/speech/speech_service.dart';
import '../../core/storage/progress_repository.dart';

/// Learn Cards activity for a [LessonUnit].
///
/// - Big picture + English word (LTR), spoken automatically on appearance.
/// - Tap card or speaker button to repeat.
/// - Turtle button repeats the word slowly.
/// - Tap the Arabic button to reveal the Arabic meaning.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({
    super.key,
    required this.unitId,
  });

  final String unitId;

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  int _index = 0;
  bool _showArabic = false;
  bool _completed = false;
  String? _lastAutoSpokenWordId;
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

  void _speakWord(WordItem word, {bool slow = false}) {
    ref.read(speechServiceProvider).speakItem(
          id: word.id,
          text: word.en,
          slow: slow,
        );
  }

  void _scheduleAutoSpeak(WordItem word) {
    if (_lastAutoSpokenWordId == word.id) return;
    _lastAutoSpokenWordId = word.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _speakWord(word);
    });
  }

  void _goToIndex(int nextIndex, List<WordItem> words) {
    if (nextIndex < 0) return;
    if (nextIndex >= words.length) {
      ref.read(speechServiceProvider).stop();
      ref
          .read(progressProvider.notifier)
          .markUnitActivityDone(widget.unitId, 'learn');
      setState(() {
        _completed = true;
      });
      return;
    }
    setState(() {
      _index = nextIndex;
      _showArabic = false;
      _completed = false;
    });
    _lastAutoSpokenWordId = words[nextIndex].id;
    _speakWord(words[nextIndex]);
  }

  void _restart(List<WordItem> words) {
    setState(() {
      _index = 0;
      _showArabic = false;
      _completed = false;
    });
    if (words.isNotEmpty) {
      _lastAutoSpokenWordId = words.first.id;
      _speakWord(words.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(unitsCatalogProvider);

    return catalogAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل الوحدة')),
      ),
      data: (catalog) {
        final unit = catalog.findById(widget.unitId);
        if (unit == null || unit.words.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('الوحدة غير موجودة')),
          );
        }

        if (_completed) {
          return _LearnCompletedView(
            unit: unit,
            onReplay: () => _restart(unit.words),
            onHome: () {
              ref.read(speechServiceProvider).stop();
              context.pop();
            },
          );
        }

        final word = unit.words[_index];
        _scheduleAutoSpeak(word);

        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        final animDuration = disableAnimations
            ? Duration.zero
            : AppConstants.shortAnimationDuration;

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
            title: Text(unit.titleAr),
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
                      color: unit.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      '${_index + 1} من ${unit.words.length}',
                      style: TextStyle(
                        color: unit.color,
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
                      _ProgressDots(
                        count: unit.words.length,
                        currentIndex: _index,
                        color: unit.color,
                        duration: animDuration,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: animDuration,
                          child: _WordCard(
                            key: ValueKey(word.id),
                            word: word,
                            accentColor: unit.color,
                            showArabic: _showArabic,
                            onTapCard: () => _speakWord(word),
                            onToggleArabic: () {
                              setState(() => _showArabic = !_showArabic);
                            },
                            animDuration: animDuration,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Speech controls: Repeat + Turtle (Slow)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _CircleActionButton(
                            key: const Key('learn_repeat_button'),
                            color: unit.color,
                            semanticLabel: 'استمع مرة أخرى',
                            onTap: () => _speakWord(word, slow: false),
                            child: const Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                          ),
                          const SizedBox(width: 20),
                          _CircleActionButton(
                            key: const Key('learn_slow_button'),
                            color: AppConstants.accentAmber,
                            semanticLabel: 'استمع ببطء',
                            onTap: () => _speakWord(word, slow: true),
                            child: const TurtleIcon(
                              size: 36,
                              color: AppConstants.textDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      // Navigation controls: Previous + Next
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: AppConstants.minChildTargetSize,
                              child: OutlinedButton.icon(
                                key: const Key('learn_prev_button'),
                                onPressed: _index > 0
                                    ? () => _goToIndex(_index - 1, unit.words)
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
                                  side: BorderSide(
                                    color: unit.color.withValues(alpha: 0.5),
                                    width: 2,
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
                                key: const Key('learn_next_button'),
                                onPressed: () =>
                                    _goToIndex(_index + 1, unit.words),
                                iconAlignment: IconAlignment.end,
                                icon: Icon(
                                  _index == unit.words.length - 1
                                      ? Icons.check_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 28,
                                ),
                                label: Text(
                                  _index == unit.words.length - 1
                                      ? 'إنهاء'
                                      : 'التالي',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: unit.color,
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

class _WordCard extends StatelessWidget {
  const _WordCard({
    super.key,
    required this.word,
    required this.accentColor,
    required this.showArabic,
    required this.onTapCard,
    required this.onToggleArabic,
    required this.animDuration,
  });

  final WordItem word;
  final Color accentColor;
  final bool showArabic;
  final VoidCallback onTapCard;
  final VoidCallback onToggleArabic;
  final Duration animDuration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: AppConstants.surfaceWhite,
      borderRadius: BorderRadius.circular(32),
      elevation: 3,
      shadowColor: accentColor.withValues(alpha: 0.2),
      child: InkWell(
        key: const Key('learn_word_card'),
        onTap: onTapCard,
        borderRadius: BorderRadius.circular(32),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.28),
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
                    word.image,
                    fit: BoxFit.contain,
                    semanticLabel: word.en,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  word.en,
                  key: const Key('learn_english_word'),
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: AppConstants.textDark,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              // Tap to show / hide Arabic meaning
              SizedBox(
                height: AppConstants.minChildTargetSize,
                child: TextButton.icon(
                  key: const Key('learn_arabic_toggle'),
                  onPressed: onToggleArabic,
                  style: TextButton.styleFrom(
                    backgroundColor: showArabic
                        ? accentColor.withValues(alpha: 0.14)
                        : const Color(0xFFF1F5F9),
                    foregroundColor: AppConstants.textDark,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  icon: Icon(
                    showArabic
                        ? Icons.visibility_rounded
                        : Icons.translate_rounded,
                    color: accentColor,
                    size: 26,
                  ),
                  label: AnimatedSwitcher(
                    duration: animDuration,
                    child: showArabic
                        ? Text(
                            word.ar,
                            key: const Key('learn_arabic_word'),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: accentColor,
                            ),
                          )
                        : Text(
                            'المعنى بالعربية',
                            key: const Key('learn_arabic_prompt'),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: AppConstants.textMuted,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    super.key,
    required this.color,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
  });

  final Color color;
  final String semanticLabel;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: color.withValues(alpha: 0.4),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 72,
            height: 72,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({
    required this.count,
    required this.currentIndex,
    required this.color,
    required this.duration,
  });

  final int count;
  final int currentIndex;
  final Color color;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final isActive = i == currentIndex;
        final isPassed = i < currentIndex;
        return AnimatedContainer(
          duration: duration,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 24 : 10,
          height: 10,
          decoration: BoxDecoration(
            color: isActive || isPassed
                ? color
                : color.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(8),
          ),
        );
      }),
    );
  }
}

class _LearnCompletedView extends StatelessWidget {
  const _LearnCompletedView({
    required this.unit,
    required this.onReplay,
    required this.onHome,
  });

  final LessonUnit unit;
  final VoidCallback onReplay;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: Icon(
                      Icons.star_rounded,
                      size: 96,
                      color: AppConstants.accentAmber,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'أحسنت!',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: unit.color,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'تعلّمت جميع كلمات ${unit.titleAr}',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: onReplay,
                    icon: const Icon(Icons.replay_rounded, size: 28),
                    label: const Text('أعد البطاقات'),
                    style: FilledButton.styleFrom(
                      backgroundColor: unit.color,
                    ),
                  ),
                  const SizedBox(height: AppConstants.minChildTargetSpacing),
                  OutlinedButton.icon(
                    onPressed: onHome,
                    icon: const Icon(Icons.home_rounded, size: 28),
                    label: const Text('الصفحة الرئيسية'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        AppConstants.minChildTargetSize,
                        AppConstants.minChildTargetSize,
                      ),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
