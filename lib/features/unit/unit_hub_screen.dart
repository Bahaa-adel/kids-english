import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../core/content/content_providers.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/storage/progress_repository.dart';

/// Hub screen for a single lesson unit:
/// Learn -> Listen & Choose -> Match -> Quiz.
class UnitHubScreen extends ConsumerWidget {
  const UnitHubScreen({
    super.key,
    required this.unitId,
  });

  final String unitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(unitsCatalogProvider);
    final progress =
        ref.watch(progressProvider).asData?.value ?? const AppProgress();
    final unitProgress = progress.progressForUnit(unitId);
    final theme = Theme.of(context);

    return catalogAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(strokeWidth: 4)),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('تعذر تحميل الوحدة')),
      ),
      data: (catalog) {
        final unit = catalog.findById(unitId);
        if (unit == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('الوحدة غير موجودة')),
          );
        }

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
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    // Unit header with earned stars
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: unit.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: unit.color.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (unit.words.isNotEmpty)
                            Container(
                              width: 72,
                              height: 72,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Image.asset(
                                unit.words.first.image,
                                fit: BoxFit.contain,
                              ),
                            ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  unit.titleAr,
                                  style:
                                      theme.textTheme.headlineMedium?.copyWith(
                                    color: unit.color,
                                  ),
                                ),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    unit.titleEn,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: AppConstants.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(3, (i) {
                              final earned = i < unitProgress.bestStars;
                              return Icon(
                                Icons.star_rounded,
                                size: 32,
                                color: earned
                                    ? AppConstants.accentAmber
                                    : Colors.black12,
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _ActivityTile(
                      key: const Key('hub_learn_button'),
                      titleAr: '١. تعلّم الكلمات',
                      subtitleEn: 'Learn Cards',
                      icon: Icons.style_rounded,
                      color: unit.color,
                      done: unitProgress.learnDone,
                      onTap: () => context.push('/unit/${unit.id}/learn'),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    _ActivityTile(
                      key: const Key('hub_listen_button'),
                      titleAr: '٢. استمع واختر',
                      subtitleEn: 'Listen & Choose',
                      icon: Icons.hearing_rounded,
                      color: const Color(0xFF3B82F6),
                      done: unitProgress.listenDone,
                      onTap: () => context.push('/unit/${unit.id}/listen'),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    _ActivityTile(
                      key: const Key('hub_match_button'),
                      titleAr: '٣. طابق الصورة بالكلمة',
                      subtitleEn: 'Match',
                      icon: Icons.extension_rounded,
                      color: const Color(0xFF8B5CF6),
                      done: unitProgress.matchDone,
                      onTap: () => context.push('/unit/${unit.id}/match'),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    _ActivityTile(
                      key: const Key('hub_memory_button'),
                      titleAr: '٤. لعبة الذاكرة',
                      subtitleEn: 'Memory (6 • 8 • 12)',
                      icon: Icons.grid_view_rounded,
                      color: const Color(0xFFEC4899),
                      done: false,
                      onTap: () => context.push('/unit/${unit.id}/memory'),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    _ActivityTile(
                      key: const Key('hub_sentences_button'),
                      titleAr: '٥. جمل قصيرة',
                      subtitleEn: 'Short Sentences',
                      icon: Icons.chat_bubble_rounded,
                      color: const Color(0xFF0EA5E9),
                      done: false,
                      onTap: () => context.push('/unit/${unit.id}/sentences'),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    _ActivityTile(
                      key: const Key('hub_sentence_builder_button'),
                      titleAr: '٦. كوّن الجملة',
                      subtitleEn: 'Sentence Builder',
                      icon: Icons.auto_awesome_rounded,
                      color: const Color(0xFF14B8A6),
                      done: false,
                      onTap: () =>
                          context.push('/unit/${unit.id}/sentence-builder'),
                    ),
                    const SizedBox(height: AppConstants.minChildTargetSpacing),
                    _ActivityTile(
                      key: const Key('hub_quiz_button'),
                      titleAr: '٧. اختبار النجوم',
                      subtitleEn: 'Quiz (8 Questions)',
                      icon: Icons.emoji_events_rounded,
                      color: const Color(0xFFF59E0B),
                      done: unitProgress.quizDone,
                      stars: unitProgress.bestStars,
                      onTap: () => context.push('/unit/${unit.id}/quiz'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    super.key,
    required this.titleAr,
    required this.subtitleEn,
    required this.icon,
    required this.color,
    required this.done,
    required this.onTap,
    this.stars,
  });

  final String titleAr;
  final String subtitleEn;
  final IconData icon;
  final Color color;
  final bool done;
  final VoidCallback onTap;
  final int? stars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: color.withValues(alpha: 0.3),
              width: 2.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: AppConstants.minChildTargetSize,
                height: AppConstants.minChildTargetSize,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(icon, color: Colors.white, size: 34),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titleAr, style: theme.textTheme.titleLarge),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        subtitleEn,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              if (stars != null && stars! > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    stars!,
                    (_) => const Icon(
                      Icons.star_rounded,
                      color: AppConstants.accentAmber,
                      size: 26,
                    ),
                  ),
                )
              else if (done)
                Icon(Icons.check_circle_rounded, color: color, size: 34)
              else
                Icon(
                  Icons.play_circle_filled_rounded,
                  color: color.withValues(alpha: 0.8),
                  size: 38,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

