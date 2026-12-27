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

class _LetterQuestion {
  const _LetterQuestion({
    required this.target,
    required this.options,
  });

  final LetterItem target;
  final List<LetterItem> options;
}

/// Interactive Letters activity ("العب مع الحروف"):
/// 8 rounds — app speaks a letter + example word ("A. Apple.") and shows the
/// example picture; child picks the matching letter from 2 -> 3 -> 4 tiles.
/// Awards 1–3 stars and confetti on completion.
class LettersQuizScreen extends ConsumerStatefulWidget {
  const LettersQuizScreen({
    super.key,
    this.randomSeed,
  });

  final int? randomSeed;

  @override
  ConsumerState<LettersQuizScreen> createState() => _LettersQuizScreenState();
}

class _LettersQuizScreenState extends ConsumerState<LettersQuizScreen> {
  static const int _totalQuestions = 8;

  late final ConfettiController _confettiController;
  List<_LetterQuestion>? _questions;
  int _index = 0;
  int _wrongTries = 0;
  int _firstTryCorrect = 0;
  String? _lastWrongLetter;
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

  void _initQuestionsIfNeeded(LettersCatalog catalog) {
    if (_questions != null) return;
    final rng = Random(widget.randomSeed);
    final pool = List<LetterItem>.from(catalog.letters)..shuffle(rng);
    final targets = pool.take(min(_totalQuestions, pool.length)).toList();

    final built = <_LetterQuestion>[];
    for (var i = 0; i < targets.length; i++) {
      final target = targets[i];
      final choiceCount = i < 2 ? 2 : (i < 5 ? 3 : 4);
      final distractors =
          catalog.letters.where((l) => l.upper != target.upper).toList()
            ..shuffle(rng);
      final options = <LetterItem>[
        target,
        ...distractors.take(min(choiceCount - 1, distractors.length)),
      ]..shuffle(rng);
      built.add(_LetterQuestion(target: target, options: options));
    }
    _questions = built;

    if (built.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _speak(built.first.target);
      });
    }
  }

  void _speak(LetterItem item, {bool slow = false}) {
    ref.read(speechServiceProvider).speakLetter(
          letter: item.upper,
          exampleWord: item.exampleWord,
          slow: slow,
        );
  }

  Future<void> _onOptionTap(LetterItem picked) async {
    final questions = _questions;
    if (questions == null || _answered) return;
    final current = questions[_index];

    if (picked.upper == current.target.upper) {
      final firstTry = _wrongTries == 0;
      setState(() {
        _answered = true;
        _lastWrongLetter = null;
        if (firstTry) _firstTryCorrect++;
      });
      await ref.read(sfxServiceProvider).playCorrect();
      _speak(current.target);
      return;
    }

    final nextWrong = _wrongTries + 1;
    setState(() {
      _wrongTries = nextWrong;
      _lastWrongLetter = picked.upper;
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
      await ref
          .read(progressProvider.notifier)
          .recordLettersQuiz(firstTryCorrect: _firstTryCorrect);
      await ref.read(sfxServiceProvider).playCelebrate();
      ref.read(speechServiceProvider).speakPraise(index: _firstTryCorrect);
      if (!mounted) return;
      setState(() => _completed = true);
      if (!MediaQuery.disableAnimationsOf(context)) {
        _confettiController.play();
      }
      return;
    }

    setState(() {
      _index++;
      _wrongTries = 0;
      _lastWrongLetter = null;
      _answered = false;
      _hintRevealed = false;
    });
    _speak(questions[_index].target);
  }

  @override
  Widget build(BuildContext context) {
    final lettersAsync = ref.watch(lettersCatalogProvider);
    final theme = Theme.of(context);
    const accent = Color(0xFF3B82F6);

    return lettersAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل الحروف')),
      ),
      data: (catalog) {
        if (catalog.letters.length < 2) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('لا توجد حروف كافية')),
          );
        }

        _initQuestionsIfNeeded(catalog);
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
                              'بطل الحروف!',
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: accent,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'حصلت على $stars من 3 نجوم',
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
                                  _lastWrongLetter = null;
                                  _answered = false;
                                  _hintRevealed = false;
                                  _completed = false;
                                });
                              },
                              icon: const Icon(Icons.replay_rounded, size: 28),
                              label: const Text('العب مرة أخرى'),
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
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
                              label: const Text('العودة للحروف'),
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
            title: const Text('العب مع الحروف'),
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
                      '${_index + 1} من ${questions.length}',
                      style: const TextStyle(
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
                      // Picture cue + audio controls
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.25),
                            width: 2.5,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 96,
                              height: 96,
                              child: Image.asset(
                                current.target.image,
                                fit: BoxFit.contain,
                                semanticLabel: current.target.exampleWord,
                              ),
                            ),
                            const SizedBox(width: 20),
                            Material(
                              color: accent,
                              shape: const CircleBorder(),
                              elevation: 3,
                              child: InkWell(
                                key: const Key('letters_quiz_replay'),
                                onTap: () => _speak(current.target),
                                customBorder: const CircleBorder(),
                                child: const SizedBox(
                                  width: 68,
                                  height: 68,
                                  child: Icon(
                                    Icons.volume_up_rounded,
                                    color: Colors.white,
                                    size: 36,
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
                                  width: 68,
                                  height: 68,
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
                        ),
                      ),
                      const SizedBox(height: 18),
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: GridView.builder(
                            itemCount: current.options.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 16,
                              crossAxisSpacing: 16,
                              childAspectRatio: 1.05,
                            ),
                            itemBuilder: (context, idx) {
                              final opt = current.options[idx];
                              final isTarget =
                                  opt.upper == current.target.upper;
                              final isCorrect =
                                  (_answered || _hintRevealed) && isTarget;
                              final isWrong = !_answered &&
                                  _lastWrongLetter == opt.upper;

                              final borderColor = isCorrect
                                  ? const Color(0xFF16A34A)
                                  : isWrong
                                      ? AppConstants.accentCoral
                                      : opt.color.withValues(alpha: 0.4);

                              return Material(
                                color: isCorrect
                                    ? const Color(0xFFDCFCE7)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(28),
                                elevation: isCorrect ? 4 : 2,
                                child: InkWell(
                                  key: Key('letters_quiz_option_${opt.upper}'),
                                  onTap: () => _onOptionTap(opt),
                                  borderRadius: BorderRadius.circular(28),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(
                                        color: borderColor,
                                        width: isCorrect || isWrong ? 4 : 2.5,
                                      ),
                                    ),
                                    child: Stack(
                                      children: [
                                        Center(
                                          child: Text(
                                            '${opt.upper} ${opt.lower}',
                                            style: theme.textTheme.displayLarge
                                                ?.copyWith(
                                              fontSize: 44,
                                              color: isCorrect
                                                  ? const Color(0xFF15803D)
                                                  : opt.color,
                                            ),
                                          ),
                                        ),
                                        if (isCorrect)
                                          const Positioned(
                                            top: 0,
                                            right: 0,
                                            child: Icon(
                                              Icons.check_circle_rounded,
                                              color: Color(0xFF16A34A),
                                              size: 32,
                                            ),
                                          )
                                        else if (isWrong)
                                          const Positioned(
                                            top: 0,
                                            right: 0,
                                            child: Icon(
                                              Icons.refresh_rounded,
                                              color: AppConstants.accentCoral,
                                              size: 30,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: AppConstants.minChildTargetSize,
                        child: FilledButton.icon(
                          key: const Key('letters_quiz_next'),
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
                            backgroundColor: accent,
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

