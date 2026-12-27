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

/// Letter detail screen with automatic pronunciation ("A. Apple."), slow turtle
/// replay, Arabic meaning on tap, and a forgiving finger-tracing pad.
class LetterDetailScreen extends ConsumerStatefulWidget {
  const LetterDetailScreen({
    super.key,
    required this.initialLetter,
  });

  final String initialLetter;

  @override
  ConsumerState<LetterDetailScreen> createState() => _LetterDetailScreenState();
}

class _LetterDetailScreenState extends ConsumerState<LetterDetailScreen> {
  int? _currentIndex;
  bool _showArabic = false;
  bool _hasPhoneme = false;
  bool _traceRewarded = false;
  double _tracedDistance = 0;
  String? _lastAutoSpokenLetter;
  final List<List<Offset>> _strokes = [];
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

  void _speakLetter(LetterItem item, {bool slow = false}) {
    ref.read(speechServiceProvider).speakLetter(
          letter: item.upper,
          exampleWord: item.exampleWord,
          slow: slow,
        );
  }

  Future<void> _checkPhoneme(LetterItem item) async {
    final available =
        await ref.read(speechServiceProvider).hasPhonemeClip(item.upper);
    if (!mounted) return;
    if (_hasPhoneme != available) {
      setState(() => _hasPhoneme = available);
    }
  }

  void _scheduleAutoSpeak(LetterItem item) {
    if (_lastAutoSpokenLetter == item.upper) return;
    _lastAutoSpokenLetter = item.upper;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _speakLetter(item);
      _checkPhoneme(item);
    });
  }

  void _goToIndex(int nextIndex, List<LetterItem> letters) {
    if (nextIndex < 0 || nextIndex >= letters.length) return;
    final nextItem = letters[nextIndex];
    setState(() {
      _currentIndex = nextIndex;
      _showArabic = false;
      _hasPhoneme = false;
      _traceRewarded = false;
      _tracedDistance = 0;
      _strokes.clear();
    });
    _lastAutoSpokenLetter = nextItem.upper;
    _speakLetter(nextItem);
    _checkPhoneme(nextItem);
  }

  @override
  Widget build(BuildContext context) {
    final lettersAsync = ref.watch(lettersCatalogProvider);
    final theme = Theme.of(context);

    return lettersAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل الحروف')),
      ),
      data: (catalog) {
        if (catalog.letters.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('لا توجد حروف')),
          );
        }

        final resolvedIndex = _currentIndex ??
            catalog.indexOfLetter(widget.initialLetter).clamp(
                  0,
                  catalog.letters.length - 1,
                );
        final item = catalog.letters[resolvedIndex];
        _scheduleAutoSpeak(item);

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
            title: Directionality(
              textDirection: TextDirection.ltr,
              child: Text('${item.upper} ${item.lower}'),
            ),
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
                      color: item.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      '${resolvedIndex + 1} من ${catalog.letters.length}',
                      style: TextStyle(
                        color: item.color,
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
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(
                    children: [
                      // Example word card (tap to repeat)
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        elevation: 2,
                        shadowColor: item.color.withValues(alpha: 0.2),
                        child: InkWell(
                          onTap: () => _speakLetter(item),
                          borderRadius: BorderRadius.circular(24),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: item.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Image.asset(
                                    item.image,
                                    fit: BoxFit.contain,
                                    semanticLabel: item.exampleWord,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          '${item.upper}  •  ${item.exampleWord}',
                                          key: const Key('letter_example_word'),
                                          style: theme.textTheme.headlineMedium
                                              ?.copyWith(
                                            color: AppConstants.textDark,
                                          ),
                                        ),
                                      ),
                                      if (item.noteAr != null &&
                                          item.noteAr!.isNotEmpty)
                                        Text(
                                          item.noteAr!,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: item.color,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  key: const Key('letter_arabic_toggle'),
                                  onPressed: () {
                                    setState(() => _showArabic = !_showArabic);
                                  },
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(64, 64),
                                    backgroundColor: _showArabic
                                        ? item.color.withValues(alpha: 0.15)
                                        : const Color(0xFFF1F5F9),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: _showArabic
                                      ? Text(
                                          item.exampleAr,
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(color: item.color),
                                        )
                                      : Icon(
                                          Icons.translate_rounded,
                                          color: item.color,
                                          size: 28,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Forgiving finger-tracing pad
                      Expanded(
                        child: _TracingPad(
                          letter: item.upper,
                          accentColor: item.color,
                          strokes: _strokes,
                          rewarded: _traceRewarded,
                          onStartStroke: (pt) {
                            setState(() => _strokes.add([pt]));
                          },
                          onUpdateStroke: (pt) {
                            if (_strokes.isEmpty) return;
                            final prev = _strokes.last.last;
                            final delta = (pt - prev).distance;
                            var shouldReward = false;
                            setState(() {
                              _strokes.last.add(pt);
                              _tracedDistance += delta;
                              if (!_traceRewarded && _tracedDistance >= 200) {
                                _traceRewarded = true;
                                shouldReward = true;
                              }
                            });
                            if (shouldReward) {
                              ref.read(sfxServiceProvider).playCorrect();
                              ref
                                  .read(speechServiceProvider)
                                  .speakPraise(index: resolvedIndex);
                            }
                          },
                          onClear: () {
                            setState(() {
                              _strokes.clear();
                              _tracedDistance = 0;
                              _traceRewarded = false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Speech controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _SpeechCircleButton(
                            key: const Key('letter_repeat_button'),
                            color: item.color,
                            label: 'استمع للحرف',
                            onTap: () => _speakLetter(item, slow: false),
                            child: const Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                          ),
                          const SizedBox(width: 18),
                          _SpeechCircleButton(
                            key: const Key('letter_slow_button'),
                            color: AppConstants.accentAmber,
                            label: 'استمع ببطء',
                            onTap: () => _speakLetter(item, slow: true),
                            child: const TurtleIcon(
                              size: 36,
                              color: AppConstants.textDark,
                            ),
                          ),
                          if (_hasPhoneme) ...[
                            const SizedBox(width: 18),
                            _SpeechCircleButton(
                              key: const Key('letter_phoneme_button'),
                              color: AppConstants.accentCoral,
                              label: 'صوت الحرف',
                              onTap: () {
                                ref
                                    .read(speechServiceProvider)
                                    .playPhonemeClip(item.upper);
                              },
                              child: const Icon(
                                Icons.graphic_eq_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Previous / Next letter navigation
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: AppConstants.minChildTargetSize,
                              child: OutlinedButton.icon(
                                key: const Key('letter_prev_button'),
                                onPressed: resolvedIndex > 0
                                    ? () => _goToIndex(
                                          resolvedIndex - 1,
                                          catalog.letters,
                                        )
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
                                    color: item.color.withValues(alpha: 0.5),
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
                                key: const Key('letter_next_button'),
                                onPressed: resolvedIndex <
                                        catalog.letters.length - 1
                                    ? () => _goToIndex(
                                          resolvedIndex + 1,
                                          catalog.letters,
                                        )
                                    : null,
                                iconAlignment: IconAlignment.end,
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 28,
                                ),
                                label: const Text('التالي'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: item.color,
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

class _TracingPad extends StatelessWidget {
  const _TracingPad({
    required this.letter,
    required this.accentColor,
    required this.strokes,
    required this.rewarded,
    required this.onStartStroke,
    required this.onUpdateStroke,
    required this.onClear,
  });

  final String letter;
  final Color accentColor;
  final List<List<Offset>> strokes;
  final bool rewarded;
  final ValueChanged<Offset> onStartStroke;
  final ValueChanged<Offset> onUpdateStroke;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.3),
          width: 3,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          children: [
            // Faint guide letter centered inside the pad
            Center(
              child: IgnorePointer(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontFamily: AppConstants.fontFamily,
                      fontSize: 210,
                      fontWeight: FontWeight.w700,
                      color: accentColor.withValues(alpha: 0.16),
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
            // Finger drawing surface
            Positioned.fill(
              child: GestureDetector(
                onPanStart: (details) => onStartStroke(details.localPosition),
                onPanUpdate: (details) => onUpdateStroke(details.localPosition),
                child: CustomPaint(
                  painter: _TracePainter(
                    strokes: strokes,
                    color: accentColor,
                  ),
                ),
              ),
            ),
            // Hint label + Clear button
            PositionedDirectional(
              top: 10,
              start: 14,
              child: IgnorePointer(
                child: Row(
                  children: [
                    Icon(
                      rewarded ? Icons.star_rounded : Icons.draw_rounded,
                      size: 22,
                      color: rewarded
                          ? AppConstants.accentAmber
                          : accentColor.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      rewarded ? 'أحسنت! تتبّع رائع' : 'تتبّع الحرف بإصبعك',
                      style: TextStyle(
                        color: rewarded
                            ? const Color(0xFF15803D)
                            : AppConstants.textMuted,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (strokes.isNotEmpty)
              PositionedDirectional(
                top: 6,
                end: 6,
                child: IconButton(
                  key: const Key('letter_clear_trace'),
                  onPressed: onClear,
                  tooltip: 'مسح',
                  icon: const Icon(Icons.cleaning_services_rounded, size: 26),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(56, 56),
                    backgroundColor: const Color(0xFFF1F5F9),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TracePainter extends CustomPainter {
  const _TracePainter({
    required this.strokes,
    required this.color,
  });

  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 9, Paint()..color = color);
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TracePainter oldDelegate) => true;
}

class _SpeechCircleButton extends StatelessWidget {
  const _SpeechCircleButton({
    super.key,
    required this.color,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final Color color;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: color.withValues(alpha: 0.4),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 70,
            height: 70,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

