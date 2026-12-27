import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/models.dart';
import '../../core/speech/sfx_service.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/storage/progress_repository.dart';

/// My Stickers album: each finished unit quiz earns one sticker.
class StickersScreen extends ConsumerWidget {
  const StickersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(unitsCatalogProvider);
    final progress =
        ref.watch(progressProvider).asData?.value ?? const AppProgress();
    final theme = Theme.of(context);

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
        title: const Text('ملصقاتي'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: catalogAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(strokeWidth: 4),
              ),
              error: (_, _) => const Center(child: Text('تعذر تحميل الملصقات')),
              data: (catalog) {
                final earnedCount = catalog.units
                    .where((u) => progress.progressForUnit(u.id).stickerEarned)
                    .length;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppConstants.accentAmber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              color: Color(0xFFD97706),
                              size: 34,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'جمعت $earnedCount من ${catalog.units.length} ملصقات',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: AppConstants.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                        itemCount: catalog.units.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          childAspectRatio: 0.92,
                        ),
                        itemBuilder: (context, index) {
                          final unit = catalog.units[index];
                          final unitProg = progress.progressForUnit(unit.id);
                          return _StickerCard(
                            unit: unit,
                            earned: unitProg.stickerEarned,
                            stars: unitProg.bestStars,
                            onTap: () {
                              if (!unitProg.stickerEarned) return;
                              ref.read(sfxServiceProvider).playCorrect();
                              if (unit.words.isNotEmpty) {
                                final w = unit.words.first;
                                ref.read(speechServiceProvider).speakItem(
                                      id: w.id,
                                      text: w.en,
                                    );
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StickerCard extends StatelessWidget {
  const _StickerCard({
    required this.unit,
    required this.earned,
    required this.stars,
    required this.onTap,
  });

  final LessonUnit unit;
  final bool earned;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final image = unit.words.isNotEmpty ? unit.words.first.image : null;

    return Material(
      color: earned ? Colors.white : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(28),
      elevation: earned ? 3 : 0,
      shadowColor: unit.color.withValues(alpha: 0.25),
      child: InkWell(
        onTap: earned ? onTap : null,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: earned ? unit.color : Colors.black12,
              width: earned ? 3 : 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (image != null)
                      Opacity(
                        opacity: earned ? 1.0 : 0.22,
                        child: ColorFiltered(
                          colorFilter: earned
                              ? const ColorFilter.mode(
                                  Colors.transparent,
                                  BlendMode.multiply,
                                )
                              : const ColorFilter.mode(
                                  Colors.grey,
                                  BlendMode.saturation,
                                ),
                          child: Image.asset(image, fit: BoxFit.contain),
                        ),
                      ),
                    if (!earned)
                      const Icon(
                        Icons.lock_rounded,
                        size: 40,
                        color: Colors.black38,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                unit.titleAr,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: earned ? unit.color : AppConstants.textMuted,
                  fontSize: 18,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  return Icon(
                    Icons.star_rounded,
                    size: 22,
                    color: (earned && i < stars)
                        ? AppConstants.accentAmber
                        : Colors.black12,
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

