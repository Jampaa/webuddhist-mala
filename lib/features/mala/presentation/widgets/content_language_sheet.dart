import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/mala_settings_provider.dart';
import 'mala_sheet_frame.dart';

/// This app only: picks the language the mantra catalogue is fetched in.
/// WeBuddhist-app takes it from its app-wide content language instead.
class ContentLanguageSheet extends ConsumerWidget {
  const ContentLanguageSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useRootNavigator: true,
      builder: (_) => const ContentLanguageSheet(),
    );
  }

  /// "English" / "བོད་ཡིག  Tibetan".
  static String label(BuildContext context, String language) => language == 'bo'
      ? context.l10n.mala_language_bo
      : context.l10n.mala_language_en;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final current = ref.watch(
      malaSettingsProvider.select((s) => s.contentLanguage),
    );
    final dividerColor = isDark ? AppColors.cardBorderDark : AppColors.grey300;

    return MalaSheetFrame(
      title: context.l10n.mala_content_language,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, language) in kMalaContentLanguages.indexed) ...[
            if (i > 0) Divider(height: 1, color: dividerColor),
            Semantics(
              selected: language == current,
              button: true,
              child: InkWell(
                onTap: () {
                  ref
                      .read(malaSettingsProvider.notifier)
                      .setContentLanguage(language);
                  Navigator.of(context).pop();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label(context, language),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (language == current)
                        Icon(
                          AppAssets.check,
                          size: 20,
                          color: theme.colorScheme.onSurface,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
