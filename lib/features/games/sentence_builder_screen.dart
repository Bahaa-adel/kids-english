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

/// Sentence Builder game:
/// Child listens to the unit's short sentence and taps shuffled word tiles in
/// order to build the sentence. No punishment; gentle hint on wrong word.
class SentenceBuilderScreen extends ConsumerStatefulWidget {
  const SentenceBuilderScreen({
    super.key,
    required this.unitId,
    this.randomSeed,
  });

  final String unitId;
  final int? randomSeed;

  @override
  ConsumerState<SentenceBuilderScreen> createState() =>
      _SentenceBuilderScreenState();
}

class _SentenceBuilderScreenState extends ConsumerState<SentenceBuilderScreen> {
  int _index = 0;
  List<String> _expectedTokens = const [];
  List<String> _shuffledTokens = const [];
  final List<int> _chosenIndices = [];
  int _wrongTriesForSlot = 0;
  int? _hintShuffledIndex;
  bool _sentenceSolved = false;
  bool _completed = false;
  String? _preparedSentenceId;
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

  void _prepareSentence(SentenceItem sentence) {
    if (_preparedSentenceId == sentence.id) return;
    _preparedSentenceId = sentence.id;
    final tokens = sentence.en
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final rng = Random(
      widget.randomSeed != null ? widget.randomSeed! + _index : null,
    );
    final shuffled = List<String>.from(tokens)..shuffle(rng);
    // Ensure it's actually shuffled when length > 1.
    if (tokens.length > 1 && _listsEqual(tokens, shuffled)) {
      final first = shuffled.removeAt(0);
      shuffled.add(first);
    }

    _expectedTokens = tokens;
    _shuffledTokens = shuffled;
    _chosenIndices.clear();
    _wrongTriesForSlot = 0;
    _hintShuffledIndex = null;
    _sentenceSolved = false;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _speak(sentence);
    });
  }

  bool _listsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _speak(SentenceItem sentence, {bool slow = false}) {
    ref.read(speechServiceProvider).speakItem(
          id: sentence.id,
          text: sentence.en,
          slow: slow,
        );
  }

  Future<void> _onTileTap(int shuffledIdx, SentenceItem sentence) async {
    if (_sentenceSolved || _chosenIndices.contains(shuffledIdx)) return;

    final nextSlot = _chosenIndices.length;
    final expected = _expectedTokens[nextSlot];
    final tapped = _shuffledTokens[shuffledIdx];

    if (tapped == expected) {
      setState(() {
        _chosenIndices.add(shuffledIdx);
        _wrongTriesForSlot = 0;
        _hintShuffledIndex = null;
      });
      await ref.read(sfxServiceProvider).playCorrect();

      if (_chosenIndices.length == _expectedTokens.length) {
        setState(() => _sentenceSolved = true);
        _speak(sentence);
      }
      return;
    }

    // Wrong tile -> gentle sound; after 2 tries highlight the right next tile.
    final nextWrong = _wrongTriesForSlot + 1;
    int? hintIdx;
    if (nextWrong >= 2) {
      for (var i = 0; i < _shuffledTokens.length; i++) {
        if (!_chosenIndices.contains(i) && _shuffledTokens[i] == expected) {
          hintIdx = i;
          break;
        }
      }
    }
    setState(() {
      _wrongTriesForSlot = nextWrong;
      if (hintIdx != null) _hintShuffledIndex = hintIdx;
    });
    await ref.read(sfxServiceProvider).playGentleTryAgain();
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
                            Icons.auto_awesome_rounded,
                            size: 96,
                            color: AppConstants.accentAmber,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'مبدع!',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: accent,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'كوّنت جميع الجمل بشكل صحيح!',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _index = 0;
                              _completed = false;
                              _preparedSentenceId = null;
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

        final sentence = items[_index];
        _prepareSentence(sentence);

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
            title: const Text('كوّن الجملة'),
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
                      // Picture + audio buttons
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.28),
                            width: 2.5,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 88,
                              height: 88,
                              child: Image.asset(
                                sentence.image,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Material(
                              color: accent,
                              shape: const CircleBorder(),
                              elevation: 3,
                              child: InkWell(
                                onTap: () => _speak(sentence),
                                customBorder: const CircleBorder(),
                                child: const SizedBox(
                                  width: 66,
                                  height: 66,
                                  child: Icon(
                                    Icons.volume_up_rounded,
                                    color: Colors.white,
                                    size: 34,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Material(
                              color: AppConstants.accentAmber,
                              shape: const CircleBorder(),
                              elevation: 3,
                              child: InkWell(
                                onTap: () => _speak(sentence, slow: true),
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
                      ),
                      const SizedBox(height: 18),
                      // Answer slots (LTR)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _sentenceSolved
                              ? const Color(0xFFDCFCE7)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _sentenceSolved
                                ? const Color(0xFF16A34A)
                                : accent.withValues(alpha: 0.25),
                            width: 2.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 10,
                                runSpacing: 10,
                                children: List.generate(
                                  _expectedTokens.length,
                                  (slot) {
                                    final filled = slot < _chosenIndices.length;
                                    final wordText = filled
                                        ? _shuffledTokens[_chosenIndices[slot]]
                                        : '____';
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: filled
                                            ? accent.withValues(alpha: 0.14)
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        wordText,
                                        style: theme.textTheme.headlineMedium
                                            ?.copyWith(
                                          fontSize: 24,
                                          color: filled
                                              ? accent
                                              : Colors.black26,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            if (_sentenceSolved) ...[
                              const SizedBox(height: 10),
                              Text(
                                sentence.ar,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: const Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Shuffled word bank (LTR)
                      Expanded(
                        child: Center(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: AppConstants.minChildTargetSpacing,
                              runSpacing: AppConstants.minChildTargetSpacing,
                              children: List.generate(
                                _shuffledTokens.length,
                                (i) {
                                  final used = _chosenIndices.contains(i);
                                  final hinted = _hintShuffledIndex == i;
                                  return Opacity(
                                    opacity: used ? 0.25 : 1.0,
                                    child: Material(
                                      color: hinted
                                          ? const Color(0xFFDCFCE7)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(22),
                                      elevation: used ? 0 : 3,
                                      child: InkWell(
                                        onTap: used
                                            ? null
                                            : () => _onTileTap(i, sentence),
                                        borderRadius: BorderRadius.circular(22),
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minWidth: 84,
                                            minHeight: AppConstants
                                                .minChildTargetSize,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(22),
                                            border: Border.all(
                                              color: hinted
                                                  ? const Color(0xFF16A34A)
                                                  : accent.withValues(
                                                      alpha: 0.4,
                                                    ),
                                              width: hinted ? 4 : 2.5,
                                            ),
                                          ),
                                          child: Text(
                                            _shuffledTokens[i],
                                            textAlign: TextAlign.center,
                                            style: theme
                                                .textTheme.headlineMedium
                                                ?.copyWith(
                                              fontSize: 26,
                                              color: AppConstants.textDark,
                                            ),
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
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: AppConstants.minChildTargetSize,
                        child: FilledButton.icon(
                          onPressed: _sentenceSolved
                              ? () async {
                                  if (_index + 1 >= items.length) {
                                    await ref
                                        .read(sfxServiceProvider)
                                        .playCelebrate();
                                    ref
                                        .read(speechServiceProvider)
                                        .speakPraise(index: 1);
                                    if (!mounted) return;
                                    setState(() => _completed = true);
                                  } else {
                                    setState(() {
                                      _index++;
                                      _preparedSentenceId = null;
                                    });
                                  }
                                }
                              : null,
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

