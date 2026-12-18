import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/script_font.dart';
import '../../../../core/widgets/destructive_confirmation_dialog.dart';
import '../../data/device/demo_mala_transport.dart';
import '../../data/device/mala_device_transport.dart';
import '../providers/mala_device_provider.dart';
import 'mala_sheet_frame.dart';

/// The Bluetooth mala button in the mala screen's app bar: its icon shows
/// whether the mala is connected, and it opens [MalaDeviceSheet].
class MalaDeviceButton extends ConsumerWidget {
  const MalaDeviceButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final device = ref.watch(malaDeviceProvider);
    final l10n = context.l10n;
    final IconData icon;
    if (device.saved != null && device.bluetoothUnusable) {
      icon = AppAssets.bluetoothSlash;
    } else if (device.isConnected) {
      icon = AppAssets.bluetoothConnected;
    } else {
      icon = AppAssets.bluetooth;
    }
    final waiting =
        device.link == MalaLinkStatus.connecting ||
        device.link == MalaLinkStatus.reconnecting;
    return Semantics(
      value: device.saved == null ? null : malaDeviceStatusLabel(l10n, device),
      child: IconButton(
        icon: Opacity(opacity: waiting ? 0.45 : 1, child: Icon(icon, size: 24)),
        tooltip: l10n.mala_device_section,
        onPressed: () => MalaDeviceSheet.show(context),
      ),
    );
  }
}

/// Pairs the Bluetooth mala and shows its link: search and connect when
/// none is saved; otherwise its status, Find my mala, Disconnect or
/// Reconnect, and Forget.
class MalaDeviceSheet extends ConsumerStatefulWidget {
  const MalaDeviceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.6,
        child: MalaSheetToastHost(child: MalaDeviceSheet()),
      ),
    );
  }

  @override
  ConsumerState<MalaDeviceSheet> createState() => _MalaDeviceSheetState();
}

class _MalaDeviceSheetState extends ConsumerState<MalaDeviceSheet> {
  late final MalaDeviceController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(malaDeviceProvider.notifier);
    // After this build: both change the provider.
    Future.microtask(() {
      if (!mounted) return;
      _controller.start();
      if (ref.read(malaDeviceProvider).saved == null) _controller.search();
    });
  }

  @override
  void dispose() {
    unawaited(Future.microtask(_controller.stopSearch));
    super.dispose();
  }

  Future<void> _onFind() async {
    final sent = await _controller.findMala();
    if (!mounted) return;
    final l10n = context.l10n;
    showMalaToast(
      context,
      sent ? l10n.mala_device_identify_sent : l10n.something_went_wrong,
      isError: !sent,
    );
  }

  Future<void> _onForget() async {
    final l10n = context.l10n;
    final result = await showDestructiveConfirmationDialog(
      context,
      title: l10n.mala_device_forget_title,
      message: l10n.mala_device_forget_message,
      confirmLabel: l10n.mala_device_forget_confirm,
      cancelLabel: l10n.cancel,
      onConfirmed: () async {
        await _controller.forget();
        return true;
      },
    );
    if (result == true && mounted) _controller.search();
  }

  @override
  Widget build(BuildContext context) {
    final device = ref.watch(malaDeviceProvider);
    final transport = ref.watch(malaDeviceTransportProvider);
    final saved = device.saved;

    return MalaSheetFrame(
      title: context.l10n.mala_device_sheet_title,
      expand: true,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          if (saved != null)
            ..._savedMala(context, device, saved)
          else if (device.bluetoothUnusable)
            _BluetoothNotice(device: device)
          else
            ..._search(context, device),
          if (transport is DemoMalaTransport)
            ..._demo(context, transport.mala),
        ],
      ),
    );
  }

  List<Widget> _savedMala(
    BuildContext context,
    MalaDeviceState device,
    SavedMala saved,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final title = device.targetTitle;
    final waiting =
        device.link == MalaLinkStatus.connecting ||
        device.link == MalaLinkStatus.reconnecting;
    final IconData icon = device.bluetoothUnusable
        ? AppAssets.bluetoothSlash
        : device.isConnected
        ? AppAssets.bluetoothConnected
        : AppAssets.bluetooth;

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Row(
          children: [
            Icon(icon, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    saved.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    malaDeviceStatusLabel(l10n, device),
                    key: const ValueKey('mala-device-status'),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            if (waiting)
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
      ),
      if (device.isConnected && title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Text(
            l10n.mala_device_counting_into(title),
            style: withScriptFont(theme.textTheme.bodyMedium, title),
          ),
        ),
      if (device.firmware case final firmware?)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Text(
            '${l10n.mala_device_firmware} $firmware',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      const SizedBox(height: 8),
      const _SheetDivider(),
      if (device.isConnected)
        _SheetAction(
          icon: AppAssets.lightbulb,
          label: l10n.mala_device_identify,
          onTap: _onFind,
        ),
      if (device.link == MalaLinkStatus.paused)
        _SheetAction(
          icon: AppAssets.bluetooth,
          label: l10n.mala_device_reconnect,
          onTap: _controller.reconnect,
        )
      else
        _SheetAction(
          icon: AppAssets.plugs,
          label: l10n.mala_device_disconnect,
          onTap: _controller.disconnect,
        ),
      _SheetAction(
        icon: AppAssets.trash,
        label: l10n.mala_device_forget,
        color: AppColors.destructive,
        onTap: _onForget,
      ),
    ];
  }

  List<Widget> _search(BuildContext context, MalaDeviceState device) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final pairing = device.pairingId != null;

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Text(
          l10n.mala_device_connect_prompt,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      if (device.pairingFailed)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Text(
            l10n.mala_device_connect_failed,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.destructive,
            ),
          ),
        ),
      for (final mala in device.found)
        _FoundMalaTile(
          mala: mala,
          connecting: device.pairingId == mala.id,
          onConnect: pairing ? null : () => _controller.connectTo(mala),
        ),
      if (device.searching)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.mala_device_searching,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
            ],
          ),
        )
      else if (device.searched || device.pairingFailed) ...[
        if (device.found.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              l10n.mala_device_none_found,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: pairing ? null : _controller.search,
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                side: const BorderSide(color: AppColors.grey300),
                shape: const StadiumBorder(),
              ),
              child: Text(l10n.mala_device_scan_again),
            ),
          ),
        ),
      ],
    ];
  }

  List<Widget> _demo(BuildContext context, DemoMala mala) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return [
      const SizedBox(height: 8),
      const _SheetDivider(),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Text(
          l10n.mala_device_demo_hint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ),
      _SheetAction(
        icon: AppAssets.plus,
        label: l10n.mala_device_demo_press,
        onTap: mala.press,
      ),
      _SheetAction(
        icon: AppAssets.arrowCounterClockwise,
        label: l10n.mala_device_demo_reset,
        onTap: mala.holdToReset,
      ),
    ];
  }
}

/// Bluetooth off, not allowed, or missing, with nothing saved.
class _BluetoothNotice extends StatelessWidget {
  const _BluetoothNotice({required this.device});

  final MalaDeviceState device;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
      child: Column(
        children: [
          Icon(AppAssets.bluetoothSlash, size: 32, color: muted),
          const SizedBox(height: 12),
          Text(
            malaDeviceStatusLabel(context.l10n, device),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _FoundMalaTile extends StatelessWidget {
  const _FoundMalaTile({
    required this.mala,
    required this.connecting,
    required this.onConnect,
  });

  final FoundMala mala;
  final bool connecting;
  final VoidCallback? onConnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Row(
        children: [
          const Icon(AppAssets.bluetooth, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              mala.name,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (connecting)
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            FilledButton(
              onPressed: onConnect,
              style: FilledButton.styleFrom(
                backgroundColor: isDark
                    ? AppColors.textPrimaryDark
                    : Colors.black,
                foregroundColor: isDark ? AppColors.textPrimary : Colors.white,
                shape: const StadiumBorder(),
                minimumSize: const Size(0, 36),
              ),
              child: Text(context.l10n.mala_device_connect),
            ),
        ],
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = color ?? theme.colorScheme.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: foreground),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetDivider extends StatelessWidget {
  const _SheetDivider();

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
