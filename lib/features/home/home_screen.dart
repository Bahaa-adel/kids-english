import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/widgets/child_avatar.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/storage/profile_repository.dart';
import '../../core/storage/progress_repository.dart';
import '../../core/storage/settings_repository.dart';
import '../parents/parent_gate_dialog.dart';

/// Home screen displaying the child's greeting, Parents gate button,
/// About Me, Letters (A–Z), My Stickers, and the path of 8 unit cards.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(unitsCatalogProvider);
    final profile = ref.watch(profileProvider).asData?.value ??
        const ChildProfile();
    final progress =
        ref.watch(progressProvider).asData?.value ?? const AppProgress();
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final theme = Theme.of(context);

    final greeting = profile.nickname.isNotEmpty
        ? 'أهلاً يا ${profile.nickname}!'
        : 'أهلاً بك!';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'تعديل الشخصية والاسم',
                        child: InkWell(
                          key: const Key('home_profile_button'),
                          onTap: () {
                            ref.read(speechServiceProvider).stop();
                            context.push('/profile');
                          },
                          customBorder: const CircleBorder(),
                          child: ChildAvatar(
                            avatar: profile.avatar,
                            size: 68,
                            selected: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greeting,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: AppConstants.primaryTeal,
                              ),
                            ),
                            Text(
                              'اختر ماذا تريد أن تتعلم اليوم',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      // Subtle Parents button behind the multiplication gate
                      IconButton.outlined(
                        key: const Key('home_parents_button'),
                        onPressed: () async {
                          ref.read(speechServiceProvider).stop();
                          final allowed = await ParentGateDialog.show(context);
                          if (allowed && context.mounted) {
                            context.push('/parents');
                          }
                        },
                        tooltip: 'ركن الوالدين',
                        icon: const Icon(Icons.lock_person_rounded, size: 26),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(52, 52),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: catalogAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 4),
                      ),
                      error: (_, _) => Center(
                        child: Text(
                          'تعذر تحميل الدروس',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      data: (catalog) {
                        final earnedStickers = catalog.units
                            .where(
                              (u) => progress.progressForUnit(u.id).stickerEarned,
                            )
                            .length;

                        return ListView(
                          children: [
                            // Quick feature row: Letters + My Stickers
                            Row(
                              children: [
                                Expanded(
                                  child: _CompactFeatureCard(
                                    key: const Key('home_letters_card'),
                                    titleAr: 'الحروف',
                                    subtitleEn: 'A – Z',
                                    icon: Icons.abc_rounded,
                                    color: const Color(0xFF3B82F6),
                                    onTap: () {
                                      ref.read(speechServiceProvider).stop();
                                      context.push('/letters');
                                    },
                                  ),
                                ),
                                const SizedBox(
                                  width: AppConstants.minChildTargetSpacing,
                                ),
                                Expanded(
                                  child: _CompactFeatureCard(
                                    key: const Key('home_stickers_card'),
                                    titleAr: 'ملصقاتي',
                                    subtitleEn:
                                        '$earnedStickers / ${catalog.units.length}',
                                    icon: Icons.workspace_premium_rounded,
                                    color: const Color(0xFFF59E0B),
                                    onTap: () {
                                      ref.read(speechServiceProvider).stop();
                                      context.push('/stickers');
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(
                              height: AppConstants.minChildTargetSpacing,
                            ),
                            _FeatureBannerCard(
                              key: const Key('home_about_me_card'),
                              titleAr: 'عرّف بنفسك',
                              titleEn: 'About Me',
                              badgeText: 'Hi!',
                              color: const Color(0xFFFF7A59),
                              onTap: () {
                                ref.read(speechServiceProvider).stop();
                                context.push('/about-me');
                              },
                            ),
                            if (progress.reviewWordIds.isNotEmpty) ...[
                              const SizedBox(
                                height: AppConstants.minChildTargetSpacing,
                              ),
                              _FeatureBannerCard(
                                key: const Key('home_review_card'),
                                titleAr:
                                    'المراجعة الذكية (${progress.reviewWordIds.length})',
                                titleEn: 'Review Words',
                                badgeText: '★',
                                color: const Color(0xFF1F9D8B),
                                onTap: () {
                                  ref.read(speechServiceProvider).stop();
                                  context.push('/review');
                                },
                              ),
                            ],
                            const SizedBox(height: 20),
                            Text(
                              'مسار الوحدات',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 10),
                            for (var i = 0; i < catalog.units.length; i++) ...[
                              () {
                                final unit = catalog.units[i];
                                final unlocked = i == 0 ||
                                    settings.unlockAllUnits ||
                                    progress
                                        .progressForUnit(
                                          catalog.units[i - 1].id,
                                        )
                                        .quizDone;
                                final unitProg =
                                    progress.progressForUnit(unit.id);
                                return _UnitCard(
                                  unit: unit,
                                  stars: unitProg.bestStars,
                                  unlocked: unlocked,
                                  onTap: () {
                                    ref.read(speechServiceProvider).stop();
                                    if (!unlocked) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'أكمل اختبار الوحدة السابقة لفتح هذه الوحدة (أو افتح الكل من ركن الوالدين)',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    context.push('/unit/${unit.id}');
                                  },
                                );
                              }(),
                              const SizedBox(
                                height: AppConstants.minChildTargetSpacing,
                              ),
                            ],
                          ],
                        );
                      },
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

class _CompactFeatureCard extends StatelessWidget {
  const _CompactFeatureCard({
    super.key,
    required this.titleAr,
    required this.subtitleEn,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String titleAr;
  final String subtitleEn;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.35),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 92),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titleAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 20,
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          subtitleEn,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontWeight: FontWeight.w700,
                          ),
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
    );
  }
}

class _FeatureBannerCard extends StatelessWidget {
  const _FeatureBannerCard({
    super.key,
    required this.titleAr,
    required this.titleEn,
    required this.badgeText,
    required this.color,
    required this.onTap,
  });

  final String titleAr;
  final String titleEn;
  final String badgeText;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: '$titleAr - $titleEn',
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(28),
        elevation: 2,
        shadowColor: color.withValues(alpha: 0.35),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 102),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        badgeText,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: color,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleAr,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontSize: 24,
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            titleEn,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: AppConstants.minChildTargetSize,
                    height: AppConstants.minChildTargetSize,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 38,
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

class _UnitCard extends StatelessWidget {
  const _UnitCard({
    required this.unit,
    required this.stars,
    required this.unlocked,
    required this.onTap,
  });

  final LessonUnit unit;
  final int stars;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final previewImage = unit.words.isNotEmpty ? unit.words.first.image : null;
    final bgColor = unlocked ? unit.color : const Color(0xFF94A3B8);

    return Semantics(
      button: true,
      label: '${unit.titleAr} - ${unit.titleEn}',
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(28),
        elevation: unlocked ? 2 : 0,
        shadowColor: bgColor.withValues(alpha: 0.35),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 112),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  if (previewImage != null)
                    Container(
                      width: 76,
                      height: 76,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: unlocked ? 0.92 : 0.7,
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Opacity(
                        opacity: unlocked ? 1.0 : 0.5,
                        child: Image.asset(
                          previewImage,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unit.titleAr,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            unit.titleEn,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: List.generate(3, (i) {
                            return Icon(
                              Icons.star_rounded,
                              size: 24,
                              color: i < stars
                                  ? AppConstants.accentAmber
                                  : Colors.white.withValues(alpha: 0.35),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: AppConstants.minChildTargetSize,
                    height: AppConstants.minChildTargetSize,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      unlocked ? Icons.play_arrow_rounded : Icons.lock_rounded,
                      color: Colors.white,
                      size: unlocked ? 40 : 32,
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
