import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Styled destructive confirmation, as WeBuddhist-app's
/// `showDestructiveConfirmationDialog`.
///
/// Returns `true` when the action succeeds, `false` when [onConfirmed]
/// returns `false`, or `null` when cancelled. With [onConfirmed] the dialog
/// stays open with a spinner until the callback completes.
Future<bool?> showDestructiveConfirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool barrierDismissible = true,
  Future<bool> Function()? onConfirmed,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (_) => _DestructiveConfirmationDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      onConfirmed: onConfirmed,
    ),
  );
}

class _DestructiveConfirmationDialog extends StatefulWidget {
  const _DestructiveConfirmationDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    this.onConfirmed,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final Future<bool> Function()? onConfirmed;

  @override
  State<_DestructiveConfirmationDialog> createState() =>
      _DestructiveConfirmationDialogState();
}

class _DestructiveConfirmationDialogState
    extends State<_DestructiveConfirmationDialog> {
  bool _isLoading = false;

  Future<void> _handleConfirm() async {
    final onConfirmed = widget.onConfirmed;
    if (onConfirmed == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final succeeded = await onConfirmed();
      if (mounted) Navigator.of(context).pop(succeeded);
    } catch (_) {
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cancelColor = isDark ? AppColors.textPrimaryDark : Colors.black;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(30),
    );

    return PopScope(
      canPop: !_isLoading,
      child: Dialog(
        backgroundColor: isDark
            ? AppColors.surfaceDark
            : AppColors.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.message,
                style: textTheme.bodyMedium?.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: _isLoading ? null : _handleConfirm,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade600,
                  minimumSize: const Size(double.infinity, 48),
                  side: const BorderSide(color: AppColors.grey300),
                  shape: buttonShape,
                ),
                child: _isLoading
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.red.shade600,
                        ),
                      )
                    : Text(
                        widget.confirmLabel,
                        style: textTheme.labelLarge?.copyWith(
                          fontSize: 15,
                          color: AppColors.danger,
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _isLoading
                    ? null
                    : () => Navigator.of(context).pop(null),
                style: OutlinedButton.styleFrom(
                  foregroundColor: cancelColor,
                  minimumSize: const Size(double.infinity, 48),
                  side: const BorderSide(color: AppColors.grey300),
                  shape: buttonShape,
                ),
                child: Text(
                  widget.cancelLabel,
                  style: textTheme.labelLarge?.copyWith(
                    fontSize: 15,
                    color: cancelColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
