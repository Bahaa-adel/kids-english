import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/sfx_service.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/speech/speech_service.dart';
import '../../core/storage/progress_repository.dart';

/// Match activity:
/// Drag the picture to the matching English word (also supports tap-to-match
/// for young children). Speaks the word on a correct match.
class MatchGameScreen extends ConsumerStatefulWidget {
  const MatchGameScreen({
    super.key,
    required this.unitId,
    this.randomSeed,
  });

  final String unitId;
  final int? randomSeed;

  @override
  ConsumerState<MatchGameScreen> createState() => _MatchGameScreenState();
}

class _MatchGameScreenState extends ConsumerState<MatchGameScreen> {
  static const int _pairsPerRound = 4;
  static const int _totalRounds = 2;

  List<List<WordItem>>? _rounds;
  List<WordItem> _shuffledTargets = const [];
  int _roundIndex = 0;
  final Set<String> _matchedIds = {};
  final Map<String, int> _wrongTriesByWord = {};
  String? _selectedPictureId;
  String? _hintWordId;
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

  void _initRoundsIfNeeded(LessonUnit unit) {
    if (_rounds != null) return;
    final rng = Random(widget.randomSeed);
    final reviewIds =
        ref.read(progressProvider).asData?.value.reviewWordIds ?? const {};
    final needed = min(_pairsPerRound * _totalRounds, unit.words.length);
    final chosen = selectWordsWithReviewPriority(
      unit.words,
      reviewIds,
      count: needed,
      random: rng,
    );

    final built = <List<WordItem>>[];
    for (var i = 0; i < chosen.length; i += _pairsPerRound) {
      final slice = chosen.sublist(i, min(i + _pairsPerRound, chosen.length));
      if (slice.length >= 2) {
        built.add(slice);
      }
    }
    _rounds = built;
    _setupRound(0, rng);
  }

  void _setupRound(int index, [Random? rng]) {
    final rounds = _rounds;
    if (rounds == null || index >= rounds.length) return;
    final random = rng ?? Random();
    _roundIndex = index;
    _matchedIds.clear();
    _wrongTriesByWord.clear();
    _selectedPictureId = null;
    _hintWordId = null;
    _shuffledTargets = List<WordItem>.from(rounds[index])..shuffle(random);
  }

  Future<void> _attemptMatch({
    required String pictureWordId,
    required WordItem targetWord,
  }) async {
    if (_matchedIds.contains(targetWord.id)) return;
    if (pictureWordId == targetWord.id) {
      final firstTry = (_wrongTriesByWord[pictureWordId] ?? 0) == 0;
      setState(() {
        _matchedIds.add(targetWord.id);
        _selectedPictureId = null;
        _hintWordId = null;
      });
      await ref.read(sfxServiceProvider).playCorrect();
      ref.read(speechServiceProvider).speakItem(
            id: targetWord.id,
            text: targetWord.en,
          );
      await ref.read(progressProvider.notifier).recordWordAttempt(
            wordId: targetWord.id,
            correctOnFirstTry: firstTry,
          );

      final roundWords = _rounds![_roundIndex];
      if (_matchedIds.length >= roundWords.length) {
        if (_roundIndex + 1 >= _rounds!.length) {
          await ref
              .read(progressProvider.notifier)
              .markUnitActivityDone(widget.unitId, 'match');
          await ref.read(sfxServiceProvider).playCelebrate();
          if (!mounted) return;
          setState(() => _completed = true);
        } else {
          await Future<void>.delayed(const Duration(milliseconds: 550));
          if (!mounted) return;
          setState(() => _setupRound(_roundIndex + 1));
        }
      }
      return;
    }

    // Wrong match: gentle feedback; after 2 misses highlight the right word.
    final nextWrong = (_wrongTriesByWord[pictureWordId] ?? 0) + 1;
    setState(() {
      _wrongTriesByWord[pictureWordId] = nextWrong;
      if (nextWrong >= 2) {
        _hintWordId = pictureWordId;
      }
    });
    await ref.read(sfxServiceProvider).playGentleTryAgain();
    if (nextWrong >= 2) {
      final matchWord = _rounds![_roundIndex]
          .firstWhere((w) => w.id == pictureWordId, orElse: () => targetWord);
      ref.read(speechServiceProvider).speakItem(
            id: matchWord.id,
            text: matchWord.en,
          );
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

        _initRoundsIfNeeded(unit);
        final rounds = _rounds!;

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
                            Icons.extension_rounded,
                            size: 96,
                            color: Color(0xFF8B5CF6),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'رائع!',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: unit.color,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'طابقت جميع الصور بالكلمات بنجاح!',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _rounds = null;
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

        final roundWords = rounds[_roundIndex];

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
            title: const Text('طابق الصورة بالكلمة'),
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
                      '${_roundIndex + 1} من ${rounds.length}',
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
                constraints: const BoxConstraints(maxWidth: 620),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.touch_app_rounded,
                            color: unit.color,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'اسحب الصورة إلى كلمتها (أو اضغط عليهما)',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: AppConstants.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Row(
                          children: [
                            // Pictures column (Draggable + Tap-selectable)
                            Expanded(
                              child: Column(
                                children: [
                                  for (final word in roundWords) ...[
                                    Expanded(
                                      child: _DraggablePictureTile(
                                        word: word,
                                        matched: _matchedIds.contains(word.id),
                                        selected: _selectedPictureId == word.id,
                                        accentColor: unit.color,
                                        onTap: () {
                                          if (_matchedIds.contains(word.id)) {
                                            return;
                                          }
                                          setState(() {
                                            _selectedPictureId = word.id;
                                          });
                                        },
                                      ),
                                    ),
                                    if (word != roundWords.last)
                                      const SizedBox(
                                        height:
                                            AppConstants.minChildTargetSpacing,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Words column (DragTarget + Tap-matchable)
                            Expanded(
                              child: Column(
                                children: [
                                  for (final target in _shuffledTargets) ...[
                                    Expanded(
                                      child: _WordTargetTile(
                                        word: target,
                                        matched:
                                            _matchedIds.contains(target.id),
                                        hinted: _hintWordId == target.id,
                                        accentColor: unit.color,
                                        onAccept: (draggedId) => _attemptMatch(
                                          pictureWordId: draggedId,
                                          targetWord: target,
                                        ),
                                        onTap: () {
                                          if (_matchedIds.contains(target.id)) {
                                            ref
                                                .read(speechServiceProvider)
                                                .speakItem(
                                                  id: target.id,
                                                  text: target.en,
                                                );
                                            return;
                                          }
                                          if (_selectedPictureId != null) {
                                            _attemptMatch(
                                              pictureWordId:
                                                  _selectedPictureId!,
                                              targetWord: target,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                    if (target != _shuffledTargets.last)
                                      const SizedBox(
                                        height:
                                            AppConstants.minChildTargetSpacing,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ],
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

class _DraggablePictureTile extends StatelessWidget {
  const _DraggablePictureTile({
    required this.word,
    required this.matched,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final WordItem word;
  final bool matched;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: matched
          ? const Color(0xFFDCFCE7)
          : selected
              ? accentColor.withValues(alpha: 0.14)
              : Colors.white,
      borderRadius: BorderRadius.circular(24),
      elevation: matched ? 0 : 2,
      child: InkWell(
        key: Key('match_picture_${word.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: matched
                  ? const Color(0xFF16A34A)
                  : selected
                      ? accentColor
                      : Colors.black12,
              width: selected || matched ? 3.5 : 2,
            ),
          ),
          child: Opacity(
            opacity: matched ? 0.55 : 1,
            child: Image.asset(
              word.image,
              fit: BoxFit.contain,
              semanticLabel: word.en,
            ),
          ),
        ),
      ),
    );

    if (matched) return card;

    return Draggable<String>(
      data: word.id,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          width: 112,
          height: 112,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: accentColor, width: 3),
            boxShadow: const [
              BoxShadow(blurRadius: 12, color: Colors.black26),
            ],
          ),
          child: Image.asset(word.image, fit: BoxFit.contain),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class _WordTargetTile extends StatelessWidget {
  const _WordTargetTile({
    required this.word,
    required this.matched,
    required this.hinted,
    required this.accentColor,
    required this.onAccept,
    required this.onTap,
  });

  final WordItem word;
  final bool matched;
  final bool hinted;
  final Color accentColor;
  final ValueChanged<String> onAccept;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => !matched,
      onAcceptWithDetails: (details) => onAccept(details.data),
      builder: (context, candidateData, rejectedData) {
        final hovering = candidateData.isNotEmpty;
        return Material(
          color: matched
              ? const Color(0xFFDCFCE7)
              : hovering || hinted
                  ? accentColor.withValues(alpha: 0.16)
                  : Colors.white,
          borderRadius: BorderRadius.circular(24),
          elevation: matched ? 0 : 2,
          child: InkWell(
            key: Key('match_word_${word.id}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: matched
                      ? const Color(0xFF16A34A)
                      : hinted
                          ? const Color(0xFF16A34A)
                          : hovering
                              ? accentColor
                              : accentColor.withValues(alpha: 0.3),
                  width: matched || hovering || hinted ? 3.5 : 2,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        word.en,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 24,
                          color: matched
                              ? const Color(0xFF15803D)
                              : AppConstants.textDark,
                        ),
                      ),
                    ),
                  ),
                  if (matched)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF16A34A),
                      size: 30,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

