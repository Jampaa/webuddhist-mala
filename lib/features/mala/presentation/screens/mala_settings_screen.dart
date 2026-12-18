import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/tibetan_numerals.dart';
import '../../../../core/widgets/app_toggle_switch.dart';
import '../../../../core/widgets/destructive_confirmation_dialog.dart';
import '../../domain/entities/mala_skin.dart';
import '../../domain/entities/mantra.dart';
import '../providers/mala_appearance_provider.dart';
import '../providers/mala_device_provider.dart';
import '../providers/mala_providers.dart';
import '../providers/mala_settings_provider.dart';
import '../widgets/bead_style_sheet.dart';
import '../widgets/change_image_sheet.dart';
import '../widgets/content_language_sheet.dart';
import '../widgets/mala_beads.dart';
import '../widgets/mala_device_sheet.dart';
import '../widgets/mantra_animation_sheet.dart';

/// Why Mala settings closed, so the mala screen can confirm the change.
enum MalaSettingsOutcome { beadStyleUpdated, imageUpdated }

/// The share link WeBuddhist-app builds for a mala (`DeepLinkUrlBuilder`):
/// it opens this mantra in the WeBuddhist app, or its web page.
Uri malaShareLink(String presetId) => Uri(
  scheme: 'https',
  host: 'webuddhist.com',
  pathSegments: ['open', 'mala', presetId],
);

/// Full-page Mala settings, opened from the ⋮ on the mala screen.
///
/// Sections as in WeBuddhist-app: Practice (mantra animation, sound,
/// vibration, reset count), Appearance (bead style, change image) and
/// Save & share. This app adds the all-time count under Practice and a
/// Language section; WeBuddhist-app's "Add to my practices" and Bookmark
/// need a WeBuddhist account and are left out.
class MalaSettingsScreen extends ConsumerWidget {
  const MalaSettingsScreen({super.key, required this.mantra});

  final Mantra mantra;

  static Future<MalaSettingsOutcome?> show(
    BuildContext context, {
    required Mantra mantra,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<MalaSettingsOutcome>(
        settings: const RouteSettings(name: 'mala-settings'),
        builder: (_) => MalaSettingsScreen(mantra: mantra),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(malaSettingsProvider);
    final settingsNotifier = ref.read(malaSettingsProvider.notifier);
    final mantraId = mantra.mantraId;
    final ownBeadBytes = watchMalaDefaultBeadBytes(ref, mantra);
    final allTime = ref.watch(
      malaCounterProvider(mantra.presetId).select((c) => c.allTimeTotal),
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(title: l10n.mala_settings_section),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _SectionHeader(label: l10n.mala_section_practice),
                  _SettingsTile(
                    icon: const Icon(AppAssets.speedometer, size: 22),
                    label: l10n.mala_mantra_animation,
                    value: settings.playAnimation
                        ? MantraAnimationSheet.speedLabel(
                            context,
                            settings.mantraSpeed,
                          )
                        : l10n.mala_animation_off,
                    showChevron: true,
                    onTap: () => MantraAnimationSheet.show(context),
                  ),
                  const _TileDivider(),
                  _ToggleTile(
                    icon: AppAssets.speakerSimpleHigh,
                    label: l10n.mala_sound,
                    value: settings.soundEnabled,
                    onChanged: settingsNotifier.setSoundEnabled,
                  ),
                  const _TileDivider(),
                  _ToggleTile(
                    icon: AppAssets.vibrate,
                    label: l10n.mala_vibration,
                    value: settings.vibrationEnabled,
                    onChanged: settingsNotifier.setVibrationEnabled,
                  ),
                  const _TileDivider(),
                  _SettingsTile(
                    icon: _MalaIcon(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    label: l10n.mala_all_time_accumulation,
                    value: context.isTibetanLocale
                        ? toTibetanDigits(formatCount(allTime))
                        : formatCount(allTime),
                  ),
                  const _TileDivider(),
                  _ResetCountTile(mantra: mantra),
                  if (mantraId != null) ...[
                    _SectionHeader(label: l10n.mala_section_appearance),
                    _BeadStyleTile(
                      mantra: mantra,
                      onTap: () =>
                          _onBeadStyle(context, mantraId, ownBeadBytes),
                    ),
                    const _TileDivider(),
                    _SettingsTile(
                      icon: const Icon(AppAssets.pencilSimple, size: 22),
                      label: l10n.mala_change_image,
                      showChevron: true,
                      onTap: () => _onChangeImage(context, mantraId),
                    ),
                  ],
                  _SectionHeader(label: l10n.mala_section_language),
                  _SettingsTile(
                    icon: const Icon(AppAssets.translate, size: 22),
                    label: l10n.mala_content_language,
                    value: ContentLanguageSheet.label(
                      context,
                      settings.contentLanguage,
                    ),
                    showChevron: true,
                    onTap: () => ContentLanguageSheet.show(context),
                  ),
                  _SectionHeader(label: l10n.mala_device_section),
                  const _MalaDeviceTile(),
                  _SectionHeader(label: l10n.mala_section_save_share),
                  Builder(
                    builder: (tileContext) => _SettingsTile(
                      icon: const Icon(AppAssets.readerShare, size: 22),
                      label: l10n.share,
                      onTap: () => _onShare(tileContext),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onBeadStyle(
    BuildContext context,
    String mantraId,
    Uint8List? ownBeadBytes,
  ) async {
    final changed = await BeadStyleSheet.show(
      context,
      mantraId: mantraId,
      ownBeadBytes: ownBeadBytes,
    );
    if (changed == true && context.mounted) {
      Navigator.of(context).pop(MalaSettingsOutcome.beadStyleUpdated);
    }
  }

  Future<void> _onChangeImage(BuildContext context, String mantraId) async {
    final changed = await ChangeImageSheet.show(context, mantraId: mantraId);
    if (changed == true && context.mounted) {
      Navigator.of(context).pop(MalaSettingsOutcome.imageUpdated);
    }
  }

  Future<void> _onShare(BuildContext context) async {
    final message = context.l10n.share_mala_message;
    final box = context.findRenderObject() as RenderBox?;
    // iPad needs an anchor for the share sheet.
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    await SharePlus.instance.share(
      ShareParams(
        text: '$message\n\n${malaShareLink(mantra.presetId)}',
        sharePositionOrigin: origin,
      ),
    );
  }
}

/// Bead style row: the bead shown now and the name of the user's skin.
class _BeadStyleTile extends ConsumerWidget {
  const _BeadStyleTile({required this.mantra, required this.onTap});

  final Mantra mantra;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pick = ref.watch(malaAppearanceProvider(mantra.mantraId!)).malaSkinId;
    String? skinName;
    if (pick != null) {
      final skins = ref.watch(malaSkinsProvider).valueOrNull;
      for (final skin in skins ?? const <MalaSkin>[]) {
        if (skin.id == pick) skinName = skin.displayName;
      }
    }
    return _SettingsTile(
      icon: MalaBeadPreview(
        imageBytes: watchMalaBeadBytes(ref, mantra),
        size: 22,
      ),
      label: l10n.mala_bead_style,
      // A pick whose name has not loaded (offline) shows no value.
      value: pick == null ? l10n.mala_bead_default : skinName,
      showChevron: true,
      onTap: onTap,
    );
  }
}

/// The paired Bluetooth mala and its status, or "Connect your mala". Opens
/// the Bluetooth mala sheet.
class _MalaDeviceTile extends ConsumerWidget {
  const _MalaDeviceTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final device = ref.watch(malaDeviceProvider);
    final saved = device.saved;
    return _SettingsTile(
      icon: Icon(
        device.isConnected ? AppAssets.bluetoothConnected : AppAssets.bluetooth,
        size: 22,
      ),
      label: saved?.name ?? l10n.mala_device_connect_prompt,
      value: saved == null
          ? null
          : malaDeviceStatusLabel(l10n, device, short: true),
      showChevron: true,
      onTap: () => MalaDeviceSheet.show(context),
    );
  }
}

/// Puts this mantra's count back to zero after a confirmation, then returns
/// to the mala screen. The all-time count is kept.
class _ResetCountTile extends ConsumerWidget {
  const _ResetCountTile({required this.mantra});

  final Mantra mantra;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCount = ref.watch(
      malaCounterProvider(mantra.presetId).select((c) => c.total > 0),
    );
    return _SettingsTile(
      icon: const Icon(
        AppAssets.arrowCounterClockwise,
        size: 22,
        color: AppColors.destructive,
      ),
      label: context.l10n.mala_reset_count,
      labelColor: AppColors.destructive,
      enabled: hasCount,
      onTap: () => _onReset(context, ref),
    );
  }

  Future<void> _onReset(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDestructiveConfirmationDialog(
      context,
      title: l10n.mala_reset_title,
      message: l10n.mala_reset_count_confirm,
      confirmLabel: l10n.mala_reset_confirm,
      cancelLabel: l10n.cancel,
      barrierDismissible: false,
      onConfirmed: () {
        HapticFeedback.mediumImpact();
        return ref
            .read(malaCounterProvider(mantra.presetId).notifier)
            .resetCount();
      },
    );
    if (!context.mounted) return;
    if (result == true) {
      Navigator.of(context).pop();
    } else if (result == false) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.something_went_wrong)),
      );
    }
  }
}

class _MalaIcon extends StatelessWidget {
  const _MalaIcon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppAssets.homeMalaIcon,
      width: 22,
      height: 22,
      color: color,
      colorBlendMode: BlendMode.srcIn,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(AppAssets.arrowLeft),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          // Balances the back button so the title stays centred.
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

class _TileDivider extends StatelessWidget {
  const _TileDivider();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Divider(
      height: 1,
      indent: 20,
      endIndent: 20,
      color: isDark ? AppColors.cardBorderDark : AppColors.grey300,
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.label,
    this.onTap,
    this.value,
    this.showChevron = false,
    this.labelColor,
    this.enabled = true,
  });

  final Widget icon;
  final String label;

  /// Null for a row that only shows a value.
  final VoidCallback? onTap;

  /// Current value shown muted before the chevron (e.g. "1x", "Default").
  final String? value;
  final bool showChevron;
  final Color? labelColor;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final foreground = labelColor ?? onSurface;
    final muted = onSurface.withValues(alpha: 0.55);
    final onTap = this.onTap;

    return Opacity(
      opacity: enabled ? 1.0 : 0.38,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled && onTap != null ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                IconTheme.merge(
                  data: IconThemeData(color: foreground),
                  child: SizedBox.square(
                    dimension: 24,
                    child: Center(child: icon),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    value!,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
                if (showChevron) ...[
                  const SizedBox(width: 6),
                  Icon(AppAssets.caretRight, size: 16, color: muted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 24,
            child: Icon(icon, size: 22, color: foreground),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
          AppToggleSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
