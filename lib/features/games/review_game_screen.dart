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

class _ReviewQuestion {
  const _ReviewQuestion({
    required this.target,
    required this.options,
  });

  final WordItem target;
  final List<WordItem> options;
}

/// Smart Review practice game focusing on words currently in the child's
/// review list (words missed on the first try in previous games).
class ReviewGameScreen extends ConsumerStatefulWidget {
  const ReviewGameScreen({super.key});

  @override
  ConsumerState<ReviewGameScreen> createState() => _ReviewGameScreenState();
}

class _ReviewGameScreenState extends ConsumerState<ReviewGameScreen> {
  List<_ReviewQuestion>? _questions;
  int _index = 0;
  int _wrongTries = 0;
  String? _lastWrongId;
  bool _answered = false;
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

  void _initQuestionsIfNeeded(UnitsCatalog catalog, Set<String> reviewIds) {
    if (_questions != null) return;
    final allWords = [for (final u in catalog.units) ...u.words];
    final reviewWords =
        allWords.where((w) => reviewIds.contains(w.id)).toList();
    final rng = Random();
    reviewWords.shuffle(rng);

    final built = <_ReviewQuestion>[];
    for (final target in reviewWords.take(8)) {
      final distractors = allWords.where((w) => w.id != target.id).toList()
        ..shuffle(rng);
      final options = <WordItem>[
        target,
        ...distractors.take(min(3, distractors.length)),
      ]..shuffle(rng);
      built.add(_ReviewQuestion(target: target, options: options));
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
    if (questions == null || _answered) return;
    final current = questions[_index];

    if (picked.id == current.target.id) {
      final firstTry = _wrongTries == 0;
      setState(() {
        _answered = true;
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

    final nextWrong = _wrongTries + 1;
    setState(() {
      _wrongTries = nextWrong;
      _lastWrongId = picked.id;
      if (nextWrong >= 2) _hintRevealed = true;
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
      await ref.read(sfxServiceProvider).playCelebrate();
      ref.read(speechServiceProvider).speakPraise(index: questions.length);
      if (!mounted) return;
      setState(() => _completed = true);
      return;
    }
    setState(() {
      _index++;
      _wrongTries = 0;
      _lastWrongId = null;
      _answered = false;
      _hintRevealed = false;
    });
    _speak(questions[_index].target);
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(unitsCatalogProvider);
    final progress =
        ref.watch(progressProvider).asData?.value ?? const AppProgress();
    final theme = Theme.of(context);
    const accent = Color(0xFF1F9D8B);

    return catalogAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل المراجعة')),
      ),
      data: (catalog) {
        _initQuestionsIfNeeded(catalog, progress.reviewWordIds);
        final questions = _questions!;

        if (questions.isEmpty || _completed) {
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
                            Icons.verified_rounded,
                            size: 96,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'مراجعة رائعة!',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: accent,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          questions.isEmpty
                              ? 'لا توجد كلمات صعبة حالياً، أنت تتقن جميع كلماتك!'
                              : 'أحسنت! استمر في المراجعة حتى تتقن كل كلمة.',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () {
                            ref.read(speechServiceProvider).stop();
                            context.pop();
                          },
                          icon: const Icon(Icons.home_rounded, size: 28),
                          label: const Text('الصفحة الرئيسية'),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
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

        final current = questions[_index];
        final streak = progress.reviewStreaks[current.target.id] ?? 0;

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
            title: const Text('المراجعة الذكية'),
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
                      // Mastery progress for this review word (0..3 stars)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'إتقان الكلمة:',
                            style: theme.textTheme.bodyLarge,
                          ),
                          const SizedBox(width: 8),
                          for (var i = 0; i < 3; i++)
                            Icon(
                              Icons.star_rounded,
                              size: 28,
                              color: i < streak
                                  ? AppConstants.accentAmber
                                  : Colors.black12,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Material(
                            color: accent,
                            borderRadius: BorderRadius.circular(28),
                            elevation: 3,
                            child: InkWell(
                              onTap: () => _speak(current.target),
                              borderRadius: BorderRadius.circular(28),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 26,
                                  vertical: 14,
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
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: GridView.builder(
                          itemCount: current.options.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.98,
                          ),
                          itemBuilder: (context, idx) {
                            final opt = current.options[idx];
                            final isTarget = opt.id == current.target.id;
                            final isCorrect =
                                (_answered || _hintRevealed) && isTarget;
                            final isWrong =
                                !_answered && _lastWrongId == opt.id;

                            return Material(
                              color: isCorrect
                                  ? const Color(0xFFDCFCE7)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(26),
                              elevation: isCorrect ? 4 : 2,
                              child: InkWell(
                                onTap: () => _onOptionTap(opt),
                                borderRadius: BorderRadius.circular(26),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(26),
                                    border: Border.all(
                                      color: isCorrect
                                          ? const Color(0xFF16A34A)
                                          : isWrong
                                              ? AppConstants.accentCoral
                                              : accent.withValues(alpha: 0.25),
                                      width: isCorrect || isWrong ? 4 : 2.5,
                                    ),
                                  ),
                                  child: Stack(
                                    children: [
                                      Center(
                                        child: Image.asset(
                                          opt.image,
                                          fit: BoxFit.contain,
                                          semanticLabel: opt.en,
                                        ),
                                      ),
                                      if (isCorrect)
                                        const PositionedDirectional(
                                          top: 0,
                                          end: 0,
                                          child: Icon(
                                            Icons.check_circle_rounded,
                                            color: Color(0xFF16A34A),
                                            size: 32,
                                          ),
                                        )
                                      else if (isWrong)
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
                          onPressed: _answered ? _nextQuestion : null,
                          iconAlignment: IconAlignment.end,
                          icon: Icon(
                            _index == questions.length - 1
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            size: 28,
                          ),
                          label: Text(
                            _index == questions.length - 1 ? 'إنهاء' : 'التالي',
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

