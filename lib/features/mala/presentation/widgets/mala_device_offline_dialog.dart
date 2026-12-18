import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import 'mala_sheet_frame.dart';

/// Asks whether the [count] beads the mala counted while it was not
/// connected go into the mantra [title]. True: add them; false: discard.
Future<bool?> showMalaDeviceOfflineDialog(
  BuildContext context, {
  required int count,
  required String title,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _OfflineBeadsDialog(count: count, title: title),
  );
}

class _OfflineBeadsDialog extends StatelessWidget {
  const _OfflineBeadsDialog({required this.count, required this.title});

  final int count;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surfaceWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.mala_device_offline_title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 18,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.mala_device_offline_message(count),
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            MalaPrimaryButton(
              label: l10n.mala_device_offline_add(title),
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                minimumSize: const Size(double.infinity, 48),
                side: const BorderSide(color: AppColors.grey300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              child: Text(l10n.mala_device_offline_discard),
            ),
          ],
        ),
      ),
    );
  }
}
