import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/mala_last_used_provider.dart';
import '../providers/mala_providers.dart';
import 'add_mala_rounds_dialog.dart';

/// Circular `+` beside the rounds count, for mala rounds counted outside the
/// app: pick a round count in [showAddMalaRoundsDialog], then add it to the
/// mantra's count. Same look as WeBuddhist-app's.
class AddMalaRoundsButton extends ConsumerWidget {
  const AddMalaRoundsButton({
    super.key,
    required this.presetId,
    this.size = defaultSize,
    this.onAdded,
  });

  final String presetId;
  final double size;

  /// Called once rounds are added.
  final VoidCallback? onAdded;

  static const defaultSize = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark
        ? const Color(0xCC454545)
        : AppColors.grey100;

    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => _onAddMalaRound(context, ref),
        child: Tooltip(
          message: context.l10n.mala_add_mala_round,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              AppAssets.plus,
              size: size * 0.6,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onAddMalaRound(BuildContext context, WidgetRef ref) async {
    final rounds = await showAddMalaRoundsDialog(context);
    if (rounds == null || rounds <= 0 || !context.mounted) return;
    final added = ref
        .read(malaCounterProvider(presetId).notifier)
        .addRounds(rounds);
    if (!added) return;
    onAdded?.call();
    recordMalaPresetUsed(ref, presetId);
  }
}
