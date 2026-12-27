import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';

/// Parent gate dialog requiring a two-digit multiplication (e.g. 13 × 14)
/// so a child aged 4–8 cannot enter the parents area by random tapping.
class ParentGateDialog extends StatefulWidget {
  const ParentGateDialog({
    super.key,
    this.leftOperand,
    this.rightOperand,
  });

  final int? leftOperand;
  final int? rightOperand;

  static Future<bool> show(
    BuildContext context, {
    int? leftOperand,
    int? rightOperand,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ParentGateDialog(
        leftOperand: leftOperand,
        rightOperand: rightOperand,
      ),
    );
    return result == true;
  }

  @override
  State<ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends State<ParentGateDialog> {
  final _rng = Random();
  late int _a;
  late int _b;
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _a = widget.leftOperand ?? (11 + _rng.nextInt(9)); // 11..19
    _b = widget.rightOperand ?? (11 + _rng.nextInt(9)); // 11..19
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _regenerate() {
    _a = 11 + _rng.nextInt(9);
    _b = 11 + _rng.nextInt(9);
    _controller.clear();
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == _a * _b) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _errorText = 'إجابة غير صحيحة، حاول بمسألة جديدة';
      if (widget.leftOperand == null && widget.rightOperand == null) {
        _regenerate();
      } else {
        _controller.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: const Row(
        children: [
          Icon(Icons.lock_rounded, color: AppConstants.primaryTeal, size: 28),
          SizedBox(width: 10),
          Expanded(child: Text('بوابة الوالدين')),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'للدخول، يرجى حل المسألة التالية:',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: AppConstants.primaryTeal.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '$_a × $_b = ?',
                key: const Key('parent_gate_question'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: AppConstants.primaryTeal,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              key: const Key('parent_gate_input'),
              controller: _controller,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              autofocus: true,
              style: theme.textTheme.headlineMedium,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: 'الإجابة',
                errorText: _errorText,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          key: const Key('parent_gate_submit'),
          onPressed: _submit,
          child: const Text('دخول'),
        ),
      ],
    );
  }
}

