import 'dart:math';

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

/// Listen and Choose activity:
/// App speaks a word; child picks from 2, then 3, then 4 pictures.
/// No punishment: gentle sound on wrong try; after 2 wrong tries, highlights
/// the right answer and speaks it aloud.
class ListenChooseScreen extends ConsumerStatefulWidget {
  const ListenChooseScreen({
    super.key,
    required this.unitId,
    this.randomSeed,
  });

  final String unitId;
  final int? randomSeed;

  @override
  ConsumerState<ListenChooseScreen> createState() => _ListenChooseScreenState();
}

class _ListenChooseScreenState extends ConsumerState<ListenChooseScreen> {
  static const int _totalQuestions = 8;

  List<_ListenQuestion>? _questions;
  int _currentIndex = 0;
  int _wrongTries = 0;
  String? _lastWrongId;
  bool _answeredCorrectly = false;
  bool _hintRevealed = false;
  bool _completed = false;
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

    final built = <_ListenQuestion>[];
    for (var i = 0; i < targets.length; i++) {
      final target = targets[i];
      // Progressive choice count: 2 -> 3 -> 4
      final choiceCount = i < 2 ? 2 : (i < 5 ? 3 : 4);
      final distractors = unit.words.where((w) => w.id != target.id).toList()
        ..shuffle(rng);
      final options = <WordItem>[
        target,
        ...distractors.take(min(choiceCount - 1, distractors.length)),
      ]..shuffle(rng);
      built.add(_ListenQuestion(target: target, options: options));
    }

    _questions = built;
    if (built.isNotEmpty) {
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
    if (questions == null || _answeredCorrectly) return;
    final current = questions[_currentIndex];
    final isCorrect = picked.id == current.target.id;

    if (isCorrect) {
      final firstTry = _wrongTries == 0;
      setState(() {
        _answeredCorrectly = true;
        _lastWrongId = null;
      });
      await ref.read(sfxServiceProvider).playCorrect();
      _speak(current.target);
      await ref.read(progressProvider.notifier).recordWordAttempt(
            wordId: current.target.id,
            correctOnFirstTry: firstTry,
          );
      return;
    }

    // Wrong answer — gentle feedback, no punishment.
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
      // After 2 wrong tries, highlight the right answer and say it.
      _speak(current.target);
    }
  }

  Future<void> _nextQuestion() async {
    final questions = _questions;
    if (questions == null) return;
    if (_currentIndex + 1 >= questions.length) {
      await ref
          .read(progressProvider.notifier)
          .markUnitActivityDone(widget.unitId, 'listen');
      await ref.read(sfxServiceProvider).playCelebrate();
      if (!mounted) return;
      setState(() => _completed = true);
      return;
    }

    setState(() {
      _currentIndex++;
      _wrongTries = 0;
      _lastWrongId = null;
      _answeredCorrectly = false;
      _hintRevealed = false;
    });
    _speak(questions[_currentIndex].target);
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
        body: const Center(child: Text('تعذر تحميل اللعبة')),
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
                            Icons.emoji_events_rounded,
                            size: 96,
                            color: AppConstants.accentAmber,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'ممتاز!',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: unit.color,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'أكملت نشاط استمع واختر بنجاح!',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _questions = null;
                              _currentIndex = 0;
                              _wrongTries = 0;
                              _lastWrongId = null;
                              _answeredCorrectly = false;
                              _hintRevealed = false;
                              _completed = false;
                            });
                          },
                          icon: const Icon(Icons.replay_rounded, size: 28),
                          label: const Text('العب مرة أخرى'),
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
                          icon: const Icon(Icons.arrow_back_rounded, size: 28),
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
          );
        }

        final current = questions[_currentIndex];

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
            title: const Text('استمع واختر'),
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
                      '${_currentIndex + 1} من ${questions.length}',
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
                      // Big audio prompt bar (icon + speech, never text alone)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Material(
                            color: unit.color,
                            borderRadius: BorderRadius.circular(28),
                            elevation: 3,
                            child: InkWell(
                              key: const Key('listen_replay_button'),
                              onTap: () => _speak(current.target),
                              borderRadius: BorderRadius.circular(28),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 16,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.volume_up_rounded,
                                      color: Colors.white,
                                      size: 40,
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
                          const SizedBox(width: 16),
                          Material(
                            color: AppConstants.accentAmber,
                            shape: const CircleBorder(),
                            elevation: 3,
                            child: InkWell(
                              key: const Key('listen_slow_button'),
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
                      const SizedBox(height: 18),
                      // Picture choices grid (2, 3, or 4)
                      Expanded(
                        child: GridView.builder(
                          itemCount: current.options.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                            childAspectRatio: 0.95,
                          ),
                          itemBuilder: (context, index) {
                            final option = current.options[index];
                            final isTarget = option.id == current.target.id;
                            final isCorrectHighlight =
                                (_answeredCorrectly && isTarget) ||
                                    (_hintRevealed && isTarget);
                            final isWrongHighlight =
                                _lastWrongId == option.id &&
                                    !_answeredCorrectly;

                            final borderColor = isCorrectHighlight
                                ? const Color(0xFF16A34A)
                                : isWrongHighlight
                                    ? AppConstants.accentCoral
                                    : unit.color.withValues(alpha: 0.25);

                            return Material(
                              color: isCorrectHighlight
                                  ? const Color(0xFFDCFCE7)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(28),
                              elevation: isCorrectHighlight ? 4 : 2,
                              child: InkWell(
                                key: Key('listen_option_${option.id}'),
                                onTap: () => _onOptionTap(option),
                                borderRadius: BorderRadius.circular(28),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: borderColor,
                                      width: isCorrectHighlight ||
                                              isWrongHighlight
                                          ? 4
                                          : 2.5,
                                    ),
                                  ),
                                  child: Stack(
                                    children: [
                                      Center(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: Image.asset(
                                                option.image,
                                                fit: BoxFit.contain,
                                                semanticLabel: option.en,
                                              ),
                                            ),
                                            if (isCorrectHighlight) ...[
                                              const SizedBox(height: 6),
                                              Directionality(
                                                textDirection:
                                                    TextDirection.ltr,
                                                child: Text(
                                                  option.en,
                                                  style: theme
                                                      .textTheme.titleLarge
                                                      ?.copyWith(
                                                    color:
                                                        const Color(0xFF15803D),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (isCorrectHighlight)
                                        const PositionedDirectional(
                                          top: 0,
                                          end: 0,
                                          child: Icon(
                                            Icons.check_circle_rounded,
                                            color: Color(0xFF16A34A),
                                            size: 34,
                                          ),
                                        )
                                      else if (isWrongHighlight)
                                        const PositionedDirectional(
                                          top: 0,
                                          end: 0,
                                          child: Icon(
                                            Icons.refresh_rounded,
                                            color: AppConstants.accentCoral,
                                            size: 32,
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
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: AppConstants.minChildTargetSize,
                        child: FilledButton.icon(
                          key: const Key('listen_next_button'),
                          onPressed: _answeredCorrectly ? _nextQuestion : null,
                          iconAlignment: IconAlignment.end,
                          icon: Icon(
                            _currentIndex == questions.length - 1
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            size: 28,
                          ),
                          label: Text(
                            _currentIndex == questions.length - 1
                                ? 'إنهاء'
                                : 'التالي',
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

class _ListenQuestion {
  const _ListenQuestion({
    required this.target,
    required this.options,
  });

  final WordItem target;
  final List<WordItem> options;
}

