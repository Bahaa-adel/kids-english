import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/turtle_icon.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/sfx_service.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/speech/speech_service.dart';
import '../../core/storage/progress_repository.dart';

enum _QuizMode { listenPickPicture, seePicturePickWord }

class _QuizQuestion {
  const _QuizQuestion({
    required this.mode,
    required this.target,
    required this.options,
  });

  final _QuizMode mode;
  final WordItem target;
  final List<WordItem> options;
}

/// 8-question mixed unit quiz that awards 1–3 stars and confetti on finish.
/// Follows Rule 5 (no punishment; gentle retry; highlight & speak after 2 misses).
class UnitQuizScreen extends ConsumerStatefulWidget {
  const UnitQuizScreen({
    super.key,
    required this.unitId,
    this.randomSeed,
  });

  final String unitId;
  final int? randomSeed;

  @override
  ConsumerState<UnitQuizScreen> createState() => _UnitQuizScreenState();
}

class _UnitQuizScreenState extends ConsumerState<UnitQuizScreen> {
  static const int _totalQuestions = 8;

  late final ConfettiController _confettiController;
  List<_QuizQuestion>? _questions;
  int _index = 0;
  int _wrongTries = 0;
  int _firstTryCorrect = 0;
  String? _lastWrongId;
  bool _answered = false;
  bool _hintRevealed = false;
  bool _completed = false;
  SpeechService? _speechService;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speechService = ref.read(speechServiceProvider);
  }

  @override
  void dispose() {
    _speechService?.stop();
    _confettiController.dispose();
    super.dispose();
  }

  void _initQuestionsIfNeeded(LessonUnit unit) {
    if (_questions != null) return;
    final rng = Random(widget.randomSeed);
    final reviewIds =
        ref.read(progressProvider).asData?.value.reviewWordIds ?? const {};
    final targets = selectWordsWithReviewPriority(
      unit.words,
      reviewIds,
      count: min(_totalQuestions, unit.words.length),
      random: rng,
    );

    final built = <_QuizQuestion>[];
    for (var i = 0; i < targets.length; i++) {
      final target = targets[i];
      final mode = i.isEven
          ? _QuizMode.listenPickPicture
          : _QuizMode.seePicturePickWord;
      final distractors = unit.words.where((w) => w.id != target.id).toList()
        ..shuffle(rng);
      final choiceCount = i < 2 ? 3 : 4;
      final options = <WordItem>[
        target,
        ...distractors.take(min(choiceCount - 1, distractors.length)),
      ]..shuffle(rng);
      built.add(_QuizQuestion(mode: mode, target: target, options: options));
    }
    _questions = built;

    if (built.isNotEmpty && built.first.mode == _QuizMode.listenPickPicture) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _speak(built.first.target);
      });
    }
  }

  void _speak(WordItem word, {bool slow = false}) {
    ref.read(speechServiceProvider).speakItem(
          id: word.id,
          text: word.en,
          slow: slow,
        );
  }

  Future<void> _onOptionTap(WordItem picked) async {
    final questions = _questions;
    if (questions == null || _answered) return;
    final current = questions[_index];
    final isCorrect = picked.id == current.target.id;

    if (isCorrect) {
      final firstTry = _wrongTries == 0;
      setState(() {
        _answered = true;
        _lastWrongId = null;
        if (firstTry) _firstTryCorrect++;
      });
      await ref.read(sfxServiceProvider).playCorrect();
      _speak(current.target);
      await ref.read(progressProvider.notifier).recordWordAttempt(
            wordId: current.target.id,
            correctOnFirstTry: firstTry,
          );
      return;
    }

    final nextWrong = _wrongTries + 1;
    setState(() {
      _wrongTries = nextWrong;
      _lastWrongId = picked.id;
      if (nextWrong >= 2) {
        _hintRevealed = true;
      }
    });
    await ref.read(sfxServiceProvider).playGentleTryAgain();
    if (nextWrong >= 2) {
      _speak(current.target);
    }
  }

  Future<void> _nextQuestion() async {
    final questions = _questions;
    if (questions == null) return;
    if (_index + 1 >= questions.length) {
      await ref.read(progressProvider.notifier).recordUnitQuiz(
            unitId: widget.unitId,
            firstTryCorrect: _firstTryCorrect,
          );
      await ref.read(sfxServiceProvider).playCelebrate();
      ref.read(speechServiceProvider).speakPraise(index: _firstTryCorrect);
      if (!mounted) return;
      setState(() => _completed = true);
      if (!MediaQuery.disableAnimationsOf(context)) {
        _confettiController.play();
      }
      return;
    }

    final nextIdx = _index + 1;
    setState(() {
      _index = nextIdx;
      _wrongTries = 0;
      _lastWrongId = null;
      _answered = false;
      _hintRevealed = false;
    });
    if (questions[nextIdx].mode == _QuizMode.listenPickPicture) {
      _speak(questions[nextIdx].target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(unitsCatalogProvider);
    final theme = Theme.of(context);

    return catalogAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل الاختبار')),
      ),
      data: (catalog) {
        final unit = catalog.findById(widget.unitId);
        if (unit == null || unit.words.length < 2) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('الوحدة غير متوفرة')),
          );
        }

        _initQuestionsIfNeeded(unit);
        final questions = _questions!;

        if (_completed) {
          final stars = calculateQuizStars(_firstTryCorrect);
          return Scaffold(
            body: Stack(
              children: [
                SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(3, (i) {
                                final earned = i < stars;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Icon(
                                    Icons.star_rounded,
                                    key: Key('quiz_star_$i'),
                                    size: 72,
                                    color: earned
                                        ? AppConstants.accentAmber
                                        : Colors.black12,
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'أحسنت يا بطل!',
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: unit.color,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'حصلت على $stars من 3 نجوم',
                              key: const Key('quiz_stars_summary'),
                              style: theme.textTheme.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 28),
                            FilledButton.icon(
                              onPressed: () {
                                setState(() {
                                  _questions = null;
                                  _index = 0;
                                  _wrongTries = 0;
                                  _firstTryCorrect = 0;
                                  _lastWrongId = null;
                                  _answered = false;
                                  _hintRevealed = false;
                                  _completed = false;
                                });
                              },
                              icon: const Icon(Icons.replay_rounded, size: 28),
                              label: const Text('أعد الاختبار'),
                              style: FilledButton.styleFrom(
                                backgroundColor: unit.color,
                              ),
                            ),
                            const SizedBox(
                              height: AppConstants.minChildTargetSpacing,
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                ref.read(speechServiceProvider).stop();
                                context.pop();
                              },
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 28,
                              ),
                              label: const Text('العودة للوحدة'),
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
                Align(
                  alignment: Alignment.topCenter,
                  child: ConfettiWidget(
                    confettiController: _confettiController,
                    blastDirectionality: BlastDirectionality.explosive,
                    shouldLoop: false,
                    numberOfParticles: 24,
                  ),
                ),
              ],
            ),
          );
        }

        final current = questions[_index];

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
            title: const Text('اختبار النجوم'),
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
                      '${_index + 1} من ${questions.length}',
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
                      if (current.mode == _QuizMode.listenPickPicture)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Material(
                                color: unit.color,
                                borderRadius: BorderRadius.circular(28),
                                elevation: 3,
                                child: InkWell(
                                  key: const Key('quiz_replay_button'),
                                  onTap: () => _speak(current.target),
                                  borderRadius: BorderRadius.circular(28),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 16,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.volume_up_rounded,
                                          color: Colors.white,
                                          size: 36,
                                        ),
                                        SizedBox(width: 10),
                                        Text(
                                          'استمع',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Material(
                              color: AppConstants.accentAmber,
                              shape: const CircleBorder(),
                              elevation: 3,
                              child: InkWell(
                                onTap: () => _speak(current.target, slow: true),
                                customBorder: const CircleBorder(),
                                child: const SizedBox(
                                  width: 66,
                                  height: 66,
                                  child: Center(
                                    child: TurtleIcon(
                                      size: 34,
                                      color: AppConstants.textDark,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Container(
                          height: 150,
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: unit.color.withValues(alpha: 0.28),
                              width: 2.5,
                            ),
                          ),
                          child: Image.asset(
                            current.target.image,
                            fit: BoxFit.contain,
                            semanticLabel: current.target.en,
                          ),
                        ),
                      const SizedBox(height: 18),
                      Expanded(
                        child: current.mode == _QuizMode.listenPickPicture
                            ? GridView.builder(
                                itemCount: current.options.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 14,
                                  crossAxisSpacing: 14,
                                  childAspectRatio: 1.0,
                                ),
                                itemBuilder: (context, idx) {
                                  final opt = current.options[idx];
                                  return _QuizOptionCard(
                                    option: opt,
                                    isPictureMode: true,
                                    isCorrectHighlight:
                                        (_answered || _hintRevealed) &&
                                            opt.id == current.target.id,
                                    isWrongHighlight:
                                        !_answered && _lastWrongId == opt.id,
                                    accentColor: unit.color,
                                    onTap: () => _onOptionTap(opt),
                                  );
                                },
                              )
                            : ListView.separated(
                                itemCount: current.options.length,
                                separatorBuilder: (_, _) => const SizedBox(
                                  height: AppConstants.minChildTargetSpacing,
                                ),
                                itemBuilder: (context, idx) {
                                  final opt = current.options[idx];
                                  return _QuizOptionCard(
                                    option: opt,
                                    isPictureMode: false,
                                    isCorrectHighlight:
                                        (_answered || _hintRevealed) &&
                                            opt.id == current.target.id,
                                    isWrongHighlight:
                                        !_answered && _lastWrongId == opt.id,
                                    accentColor: unit.color,
                                    onTap: () => _onOptionTap(opt),
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: AppConstants.minChildTargetSize,
                        child: FilledButton.icon(
                          key: const Key('quiz_next_button'),
                          onPressed: _answered ? _nextQuestion : null,
                          iconAlignment: IconAlignment.end,
                          icon: Icon(
                            _index == questions.length - 1
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            size: 28,
                          ),
                          label: Text(
                            _index == questions.length - 1 ? 'النتيجة' : 'التالي',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: unit.color,
                            foregroundColor: Colors.white,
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
      },
    );
  }
}

class _QuizOptionCard extends StatelessWidget {
  const _QuizOptionCard({
    required this.option,
    required this.isPictureMode,
    required this.isCorrectHighlight,
    required this.isWrongHighlight,
    required this.accentColor,
    required this.onTap,
  });

  final WordItem option;
  final bool isPictureMode;
  final bool isCorrectHighlight;
  final bool isWrongHighlight;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = isCorrectHighlight
        ? const Color(0xFF16A34A)
        : isWrongHighlight
            ? AppConstants.accentCoral
            : accentColor.withValues(alpha: 0.25);

    return Material(
      color: isCorrectHighlight ? const Color(0xFFDCFCE7) : Colors.white,
      borderRadius: BorderRadius.circular(24),
      elevation: isCorrectHighlight ? 4 : 2,
      child: InkWell(
        key: Key('quiz_option_${option.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppConstants.minChildTargetSize + 8,
          ),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: borderColor,
              width: isCorrectHighlight || isWrongHighlight ? 4 : 2.5,
            ),
          ),
          child: isPictureMode
              ? Stack(
                  children: [
                    Center(
                      child: Image.asset(
                        option.image,
                        fit: BoxFit.contain,
                        semanticLabel: option.en,
                      ),
                    ),
                    if (isCorrectHighlight)
                      const PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF16A34A),
                          size: 32,
                        ),
                      )
                    else if (isWrongHighlight)
                      const PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: Icon(
                          Icons.refresh_rounded,
                          color: AppConstants.accentCoral,
                          size: 30,
                        ),
                      ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          option.en,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: isCorrectHighlight
                                ? const Color(0xFF15803D)
                                : AppConstants.textDark,
                          ),
                        ),
                      ),
                    ),
                    if (isCorrectHighlight)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF16A34A),
                        size: 32,
                      )
                    else if (isWrongHighlight)
                      const Icon(
                        Icons.refresh_rounded,
                        color: AppConstants.accentCoral,
                        size: 30,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
