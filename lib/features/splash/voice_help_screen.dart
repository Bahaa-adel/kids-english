import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../core/speech/speech_providers.dart';
import '../../core/speech/speech_service.dart';

/// Parent-facing Arabic screen shown when no TTS engine or English voice is
/// installed on the device. Never fails silently.
class VoiceHelpScreen extends ConsumerStatefulWidget {
  const VoiceHelpScreen({
    super.key,
    this.initialStatus = VoiceCheckStatus.noEnglishVoice,
  });

  final VoiceCheckStatus initialStatus;

  @override
  ConsumerState<VoiceHelpScreen> createState() => _VoiceHelpScreenState();
}

class _VoiceHelpScreenState extends ConsumerState<VoiceHelpScreen> {
  late VoiceCheckStatus _status;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
  }

  Future<void> _retry() async {
    setState(() => _checking = true);
    final result = await ref
        .read(speechServiceProvider)
        .initialize(forceRefresh: true);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _status = result.status;
    });
    if (result.isReady) {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNoEngine = _status == VoiceCheckStatus.noEngine;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: AppConstants.accentAmber.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.record_voice_over_rounded,
                        size: 48,
                        color: AppConstants.textDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isNoEngine
                        ? 'يلزم تفعيل محرك النطق على الجهاز'
                        : 'يلزم تثبيت الصوت الإنجليزي',
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isNoEngine
                        ? 'هذا التطبيق ينطق كل كلمة وحرف بصوت واضح دون اتصال بالإنترنت. يرجى تفعيل "خدمات الكلام من Google" (Speech Services by Google) ثم المحاولة مرة أخرى.'
                        : 'هذا التطبيق يحتاج إلى بيانات الصوت الإنجليزي (الإنجليزية - الولايات المتحدة) ليعمل دون إنترنت.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: AppConstants.textMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kIsWeb
                                ? 'خطوات التفعيل في المتصفح:'
                                : 'خطوات التثبيت (لوالدَي الطفل):',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          if (kIsWeb) ...const [
                            _StepRow(
                              number: '١',
                              text:
                                  'تأكد من استخدام متصفح حديث يدعم النطق الصوتي مثل Chrome أو Edge أو Safari.',
                            ),
                            SizedBox(height: 10),
                            _StepRow(
                              number: '٢',
                              text:
                                  'تأكد من تثبيت صوت إنجليزي في إعدادات النظام على جهازك، ثم أعد تحميل الصفحة.',
                            ),
                            SizedBox(height: 10),
                            _StepRow(
                              number: '٣',
                              text: 'اضغط على "حاول مرة أخرى" بالأسفل.',
                            ),
                          ] else ...const [
                            _StepRow(
                              number: '١',
                              text: 'افتح إعدادات الهاتف (Settings).',
                            ),
                            SizedBox(height: 10),
                            _StepRow(
                              number: '٢',
                              text:
                                  'انتقل إلى الإدارة العامة أو النظام ← اللغة والإدخال ← تحويل النص إلى كلام (Text-to-speech).',
                            ),
                            SizedBox(height: 10),
                            _StepRow(
                              number: '٣',
                              text:
                                  'اختر "خدمات الكلام من Google" ثم اضغط على أيقونة الإعدادات بجانبها.',
                            ),
                            SizedBox(height: 10),
                            _StepRow(
                              number: '٤',
                              text:
                                  'اضغط على "تثبيت بيانات الصوت" (Install voice data) واختر الإنجليزية (الولايات المتحدة) أو (المملكة المتحدة).',
                            ),
                            SizedBox(height: 10),
                            _StepRow(
                              number: '٥',
                              text: 'ارجع إلى التطبيق واضغط على "حاول مرة أخرى".',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _checking ? null : _retry,
                    icon: _checking
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 28),
                    label: const Text('حاول مرة أخرى'),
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

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.text,
  });

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppConstants.primaryTeal,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}
