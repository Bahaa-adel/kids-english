import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../core/content/content_providers.dart';
import '../../core/storage/progress_repository.dart';
import '../../core/storage/settings_repository.dart';

/// Parents area (entered via [ParentGateDialog]):
/// Progress by unit, review list count, speech speed, sound on/off,
/// unlock all units, daily time reminder, voice help, reset progress,
/// licenses, and privacy policy.
class ParentsScreen extends ConsumerWidget {
  const ParentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(unitsCatalogProvider);
    final progress =
        ref.watch(progressProvider).asData?.value ?? const AppProgress();
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ركن الوالدين'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                // 1. Progress by unit
                Text('تقدّم الطفل حسب الوحدة', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: catalogAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      error: (_, _) => const Text('تعذر تحميل الوحدات'),
                      data: (catalog) => Column(
                        children: [
                          for (final unit in catalog.units) ...[
                            _UnitProgressRow(
                              titleAr: unit.titleAr,
                              titleEn: unit.titleEn,
                              color: unit.color,
                              progress: progress.progressForUnit(unit.id),
                            ),
                            if (unit != catalog.units.last)
                              const Divider(height: 18),
                          ],
                          const Divider(height: 24),
                          Row(
                            children: [
                              const Icon(
                                Icons.replay_circle_filled_rounded,
                                color: AppConstants.primaryTeal,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'كلمات في قائمة المراجعة التلقائية:',
                                  style: theme.textTheme.bodyLarge,
                                ),
                              ),
                              Text(
                                '${progress.reviewWordIds.length}',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: AppConstants.primaryTeal,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // 2. Audio & learning settings
                Text('الإعدادات', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        key: const Key('parents_sound_switch'),
                        title: const Text('تشغيل الصوت والنطق'),
                        subtitle: const Text('إيقاف أو تشغيل جميع الأصوات'),
                        value: settings.soundEnabled,
                        onChanged: (v) {
                          ref.read(settingsProvider.notifier).setSoundEnabled(v);
                        },
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'سرعة النطق',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 10),
                            SegmentedButton<SpeechSpeedPreset>(
                              segments: const [
                                ButtonSegment(
                                  value: SpeechSpeedPreset.slow,
                                  label: Text('بطيء'),
                                ),
                                ButtonSegment(
                                  value: SpeechSpeedPreset.normal,
                                  label: Text('مناسب'),
                                ),
                                ButtonSegment(
                                  value: SpeechSpeedPreset.fast,
                                  label: Text('سريع'),
                                ),
                              ],
                              selected: {settings.speechSpeed},
                              onSelectionChanged: (selected) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .setSpeechSpeed(selected.first);
                              },
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        key: const Key('parents_unlock_all_switch'),
                        title: const Text('فتح جميع الوحدات الثمانية'),
                        subtitle: const Text(
                          'السماح للطفل بالدخول إلى أي وحدة مباشرة دون انتظار إكمال السابقة',
                        ),
                        value: settings.unlockAllUnits,
                        onChanged: (v) {
                          ref
                              .read(settingsProvider.notifier)
                              .setUnlockAllUnits(v);
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: const Text('تذكير الوقت اليومي'),
                        subtitle: Text(
                          settings.dailyReminderMinutes == 0
                              ? 'متوقف'
                              : 'تذكير لطيف بعد ${settings.dailyReminderMinutes} دقيقة',
                        ),
                        trailing: DropdownButton<int>(
                          value: settings.dailyReminderMinutes,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 0, child: Text('متوقف')),
                            DropdownMenuItem(value: 10, child: Text('10 د')),
                            DropdownMenuItem(value: 15, child: Text('15 د')),
                            DropdownMenuItem(value: 20, child: Text('20 د')),
                            DropdownMenuItem(value: 30, child: Text('30 د')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              ref
                                  .read(settingsProvider.notifier)
                                  .setDailyReminderMinutes(v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 3. Help, privacy, licenses, reset
                Text('مساعدة ومعلومات', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.record_voice_over_rounded),
                        title: const Text('مساعدة إعداد الصوت'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/voice-help'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_rounded),
                        title: const Text('سياسة الخصوصية'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _showPrivacyDialog(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.description_rounded),
                        title: const Text('التراخيص وحقوق الأصول'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: AppConstants.appName,
                          applicationVersion: '1.0.0',
                          applicationLegalese:
                              'Fonts: Baloo Bhaijaan 2 (OFL 1.1)\n'
                              'Images: Noto Emoji (Apache 2.0 / OFL 1.1) & Original graphics\n'
                              'Generated Speech: kokoro-onnx (MIT / Apache 2.0)',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('parents_reset_button'),
                        leading: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppConstants.accentCoral,
                        ),
                        title: const Text(
                          'إعادة تعيين التقدم',
                          style: TextStyle(color: AppConstants.accentCoral),
                        ),
                        onTap: () => _confirmReset(context, ref),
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

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إعادة تعيين التقدم؟'),
        content: const Text(
          'سيتم مسح جميع النجوم والملصقات وسجل المراجعة على هذا الجهاز.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppConstants.accentCoral,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('نعم، امسح التقدم'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(progressProvider.notifier).resetProgress();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إعادة تعيين التقدم')),
        );
      }
    }
  }

  void _showPrivacyDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('سياسة الخصوصية'),
        content: const SingleChildScrollView(
          child: Text(
            'تطبيق Kids English مصمّم خصيصاً للأطفال ويعمل بالكامل دون اتصال بالإنترنت:\n\n'
            '• لا يجمع أي بيانات شخصية ولا يرسل أي معلومات خارج الجهاز.\n'
            '• لا يحتوي على إعلانات أو أدوات تتبع أو تحليلات أو حسابات.\n'
            '• لا يطلب أذونات الإنترنت أو الميكروفون أو الكاميرا أو الموقع الجغرافي.\n'
            '• الاسم والشخصية وتقدم التعلم تُحفظ محلياً فقط على جهازك ويمكن مسحها في أي وقت من ركن الوالدين.',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }
}

class _UnitProgressRow extends StatelessWidget {
  const _UnitProgressRow({
    required this.titleAr,
    required this.titleEn,
    required this.color,
    required this.progress,
  });

  final String titleAr;
  final String titleEn;
  final Color color;
  final UnitProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titleAr, style: theme.textTheme.bodyLarge),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(titleEn, style: theme.textTheme.bodyMedium),
              ),
            ],
          ),
        ),
        if (progress.stickerEarned)
          const Padding(
            padding: EdgeInsetsDirectional.only(end: 8),
            child: Icon(
              Icons.workspace_premium_rounded,
              color: Color(0xFFD97706),
              size: 24,
            ),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            return Icon(
              Icons.star_rounded,
              size: 24,
              color: i < progress.bestStars
                  ? AppConstants.accentAmber
                  : Colors.black12,
            );
          }),
        ),
      ],
    );
  }
}

