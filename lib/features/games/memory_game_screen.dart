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

class _MemoryCard {
  const _MemoryCard({
    required this.uid,
    required this.word,
  });

  final int uid;
  final WordItem word;
}

/// Pairs Memory game with 3 progressive levels: 6, then 8, then 12 cards.
/// Every card flip speaks the word aloud. No lives or timers.
class MemoryGameScreen extends ConsumerStatefulWidget {
  const MemoryGameScreen({
    super.key,
    required this.unitId,
    this.randomSeed,
  });

  final String unitId;
  final int? randomSeed;

  @override
  ConsumerState<MemoryGameScreen> createState() => _MemoryGameScreenState();
}

class _MemoryGameScreenState extends ConsumerState<MemoryGameScreen> {
  static const List<int> _levelPairCounts = [3, 4, 6]; // 6, 8, 12 cards

  int _levelIndex = 0;
  List<_MemoryCard>? _deck;
  final Set<int> _flippedUids = {};
  final Set<String> _matchedWordIds = {};
  bool _checkingPair = false;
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

  void _setupLevel(LessonUnit unit, int levelIndex) {
    final rng = Random(
      widget.randomSeed != null ? widget.randomSeed! + levelIndex : null,
    );
    final pairs = min(_levelPairCounts[levelIndex], unit.words.length);
    final chosen = List<WordItem>.from(unit.words)..shuffle(rng);
    final selected = chosen.take(pairs).toList();

    final cards = <_MemoryCard>[];
    var uid = 0;
    for (final w in selected) {
      cards.add(_MemoryCard(uid: uid++, word: w));
      cards.add(_MemoryCard(uid: uid++, word: w));
    }
    cards.shuffle(rng);

    _levelIndex = levelIndex;
    _deck = cards;
    _flippedUids.clear();
    _matchedWordIds.clear();
    _checkingPair = false;
  }

  Future<void> _onCardTap(_MemoryCard card, LessonUnit unit) async {
    if (_checkingPair) return;
    if (_matchedWordIds.contains(card.word.id)) return;
    if (_flippedUids.contains(card.uid)) return;

    // Speak the word on every flip!
    ref.read(speechServiceProvider).speakItem(
          id: card.word.id,
          text: card.word.en,
        );

    setState(() {
      _flippedUids.add(card.uid);
    });

    if (_flippedUids.length < 2) return;

    final deck = _deck!;
    final pair =
        deck.where((c) => _flippedUids.contains(c.uid)).toList(growable: false);
    if (pair.length != 2) return;

    _checkingPair = true;
    if (pair[0].word.id == pair[1].word.id) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      await ref.read(sfxServiceProvider).playCorrect();
      setState(() {
        _matchedWordIds.add(pair[0].word.id);
        _flippedUids.clear();
        _checkingPair = false;
      });

      final totalPairs = deck.length ~/ 2;
      if (_matchedWordIds.length >= totalPairs) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        if (_levelIndex + 1 >= _levelPairCounts.length) {
          await ref.read(sfxServiceProvider).playCelebrate();
          if (!mounted) return;
          setState(() => _completed = true);
        } else {
          setState(() => _setupLevel(unit, _levelIndex + 1));
        }
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      setState(() {
        _flippedUids.clear();
        _checkingPair = false;
      });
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
        if (unit == null || unit.words.length < 3) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('الوحدة غير متوفرة')),
          );
        }

        if (_deck == null) {
          _setupLevel(unit, 0);
        }
        final deck = _deck!;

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
                            Icons.psychology_rounded,
                            size: 96,
                            color: Color(0xFFEC4899),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'ذاكرة خارقة!',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: unit.color,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'أكملت جميع مستويات لعبة الذاكرة (6 و 8 و 12 بطاقة)!',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _completed = false;
                              _setupLevel(unit, 0);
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

        final crossAxisCount = deck.length <= 6 ? 2 : (deck.length <= 8 ? 2 : 3);
        final cardCount = deck.length;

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
            title: const Text('لعبة الذاكرة'),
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
                      '$cardCount بطاقات',
                      style: TextStyle(
                        color: unit.color,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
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
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: deck.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: AppConstants.minChildTargetSpacing,
                    crossAxisSpacing: AppConstants.minChildTargetSpacing,
                    childAspectRatio: deck.length <= 8 ? 1.15 : 0.92,
                  ),
                  itemBuilder: (context, index) {
                    final card = deck[index];
                    final isMatched = _matchedWordIds.contains(card.word.id);
                    final isFaceUp = isMatched || _flippedUids.contains(card.uid);

                    return Material(
                      color: isMatched
                          ? const Color(0xFFDCFCE7)
                          : isFaceUp
                              ? Colors.white
                              : unit.color,
                      borderRadius: BorderRadius.circular(24),
                      elevation: isMatched ? 1 : 3,
                      child: InkWell(
                        key: Key('memory_card_${card.uid}'),
                        onTap: () => _onCardTap(card, unit),
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isMatched
                                  ? const Color(0xFF16A34A)
                                  : isFaceUp
                                      ? unit.color
                                      : Colors.white.withValues(alpha: 0.35),
                              width: 3,
                            ),
                          ),
                          child: isFaceUp
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Image.asset(
                                        card.word.image,
                                        fit: BoxFit.contain,
                                        semanticLabel: card.word.en,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        card.word.en,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                          fontSize: 18,
                                          color: isMatched
                                              ? const Color(0xFF15803D)
                                              : AppConstants.textDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : const Center(
                                  child: Icon(
                                    Icons.question_mark_rounded,
                                    color: Colors.white,
                                    size: 44,
                                  ),
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

