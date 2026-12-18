import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/script_font.dart';
import '../../../../core/utils/tibetan_numerals.dart';
import '../../domain/entities/mantra.dart';
import '../providers/mala_appearance_provider.dart';
import '../providers/mala_device_provider.dart';
import '../providers/mala_last_used_provider.dart';
import '../providers/mala_providers.dart';
import '../providers/mala_settings_provider.dart';
import '../utils/mala_carousel_order.dart';
import '../widgets/add_mala_rounds_button.dart';
import '../widgets/mala_beads.dart';
import '../widgets/mala_device_offline_dialog.dart';
import '../widgets/mala_device_sheet.dart';
import '../widgets/mala_sheet_frame.dart';
import '../widgets/mantra_switcher.dart';
import 'mala_settings_screen.dart';

/// The mala counter, laid out as WeBuddhist-app's `MalaScreen`: app bar
/// (mantra name, hand layout, settings), the mantra carousel, the `n/108`
/// counter with rounds and the add-rounds button, then the bead strand.
///
/// It is this app's home screen, so it has no back button, and only the
/// public preset mantras: WeBuddhist-app's group accumulations, bookmarks and
/// analytics need a WeBuddhist account.
class MalaScreen extends ConsumerStatefulWidget {
  const MalaScreen({super.key, this.initialPresetId});

  /// Optionally open directly on a specific mantra.
  final String? initialPresetId;

  @override
  ConsumerState<MalaScreen> createState() => _MalaScreenState();
}

class _MalaScreenState extends ConsumerState<MalaScreen> {
  int _index = 0;

  /// The mantra on screen, by `presetId`. A refreshed catalogue can add or
  /// drop items before it, so [_index] is found again from this rather than
  /// kept as a number.
  String? _selectedId;
  bool _initialisedIndex = false;

  /// Preset ids in carousel order, fixed on the first non-empty catalogue so
  /// a refresh never moves the page under the user's thumb.
  List<String>? _pinnedOrder;

  /// The mantra (id, title) the Bluetooth mala was last told about.
  (String, String)? _deviceTarget;
  bool _askingOfflineBeads = false;

  @override
  void initState() {
    super.initState();
    // Beads the mala counted while apart (also ones saved by a past launch).
    ref.listenManual(
      malaDeviceProvider.select((s) => (s.offlineBeads, s.targetTitle)),
      (_, _) => _askOfflineBeads(),
      fireImmediately: true,
    );
  }

  /// Beads from the Bluetooth mala count into the mantra on screen.
  void _reportDeviceTarget(String presetId, String title) {
    if (_deviceTarget == (presetId, title)) return;
    _deviceTarget = (presetId, title);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(malaDeviceProvider.notifier).setTarget(presetId, title);
    });
  }

  /// Asks whether to add the beads the mala counted while not connected,
  /// once a mantra is on screen to add them to.
  void _askOfflineBeads() {
    final device = ref.read(malaDeviceProvider);
    if (_askingOfflineBeads ||
        device.offlineBeads <= 0 ||
        device.targetTitle == null) {
      return;
    }
    _askingOfflineBeads = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final device = ref.read(malaDeviceProvider);
      final title = device.targetTitle;
      if (!mounted || device.offlineBeads <= 0 || title == null) {
        _askingOfflineBeads = false;
        return;
      }
      final count = device.offlineBeads;
      final add = await showMalaDeviceOfflineDialog(
        context,
        count: count,
        title: title,
      );
      _askingOfflineBeads = false;
      if (!mounted || add == null) return;
      final added = ref
          .read(malaDeviceProvider.notifier)
          .resolveOfflineBeads(add: add, count: count);
      if (added > 0 && mounted) {
        showMalaToast(context, context.l10n.mala_device_offline_added(added));
      }
      // More may have come in while the dialog was open.
      _askOfflineBeads();
    });
  }

  void _switch(List<Mantra> items, int next) {
    if (next < 0 || next >= items.length || next == _index) return;
    setState(() {
      _index = next;
      _selectedId = items[next].presetId;
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(malaCatalogueProvider);
    return Scaffold(
      // Clip the page content to its bounds: the bead strand is drawn with an
      // intentional overflow past the arc edges.
      body: ClipRect(
        child: SafeArea(
          child: catalogue.when(
            data: (presets) => _buildLoaded(context, _carouselOrder(presets)),
            loading: () => const _MalaAppBarScaffold(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => _MalaAppBarScaffold(
              child: _ErrorView(
                message: context.l10n.mala_failed_load_catalogue_error,
                onRetry: ref.read(malaCatalogueProvider.notifier).retry,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Latest-used first, worked out once and then pinned.
  List<Mantra> _carouselOrder(List<Mantra> presets) {
    final pinned = _pinnedOrder;
    if (pinned != null) return inPinnedOrder(presets, pinned);
    final local = ref
        .read(malaLastUsedStoreProvider)
        .read(AppConfig.localUserId);
    final ordered = latestUsedFirst(presets, local: local);
    if (ordered.isNotEmpty) {
      _pinnedOrder = [for (final m in ordered) m.presetId];
    }
    return ordered;
  }

  Widget _buildLoaded(BuildContext context, List<Mantra> items) {
    if (items.isEmpty) {
      return _MalaAppBarScaffold(
        child: Center(child: Text(context.l10n.mala_no_mantras)),
      );
    }

    if (!_initialisedIndex) {
      _initialisedIndex = true;
      if (widget.initialPresetId != null) {
        final i = items.indexWhere((m) => m.presetId == widget.initialPresetId);
        if (i >= 0) _index = i;
      }
    } else if (_selectedId case final selected?) {
      // Stay on the same mantra when items before it come or go. If it was
      // removed, the clamp below keeps the nearest position.
      final i = items.indexWhere((m) => m.presetId == selected);
      if (i >= 0) _index = i;
    }
    _index = _index.clamp(0, items.length - 1);
    final mantra = items[_index];
    _selectedId = mantra.presetId;

    // Each mantra's artwork: the user's pick (saved on the phone), else its
    // own.
    final images = {
      for (final m in items) m.presetId: watchMalaMantraImage(ref, m),
    };
    // Sized for artwork when any mantra has some, so swiping between mantras
    // with and without an image never resizes the layout mid-carousel.
    final hasDeityImage = images.values.any((image) => image != null);

    final settings = ref.watch(malaSettingsProvider);
    final language = settings.contentLanguage;
    final leftHanded = settings.leftHanded;
    final counter = ref.watch(malaCounterProvider(mantra.presetId));
    _reportDeviceTarget(mantra.presetId, mantra.displayTitle(language));
    final beadBytes = watchMalaBeadBytes(ref, mantra);

    void onBead() {
      ref
          .read(malaCounterProvider(mantra.presetId).notifier)
          .incrementBead(
            soundEnabled: settings.soundEnabled,
            vibrationEnabled: settings.vibrationEnabled,
          );
      recordMalaPresetUsed(ref, mantra.presetId);
    }

    return Column(
      children: [
        _MalaAppBar(
          title: mantra.displayTitle(language),
          leftHanded: leftHanded,
          onHandLayoutPressed: () => ref
              .read(malaSettingsProvider.notifier)
              .setLeftHanded(!leftHanded),
          onMorePressed: () => _openSettings(context, mantra),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // When no mantra has artwork the switcher is just the band,
                // centred in a shorter slot so the counter and beads move up.
                Expanded(
                  flex: hasDeityImage ? 48 : 26,
                  child: MantraSwitcher(
                    mantras: items,
                    language: language,
                    tibetanFontFamily: AppConfig.tibetanContentFont,
                    index: _index,
                    speedFactor: settings.mantraSpeed,
                    animate: settings.playAnimation,
                    imageFor: (m) => images[m.presetId],
                    onIndexChanged: (next) => _switch(items, next),
                  ),
                ),
                const SizedBox(height: 16),
                _CounterBlock(
                  beadInRound: counter.beadInRound,
                  beadsPerRound: counter.beadsPerRound,
                  rounds: counter.rounds,
                  leftHanded: leftHanded,
                  addRounds: AddMalaRoundsButton(
                    presetId: mantra.presetId,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  flex: hasDeityImage ? 30 : 42,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          height: constraints.maxHeight * 0.85,
                          width: double.infinity,
                          child: MalaBeads(
                            key: ValueKey(mantra.presetId),
                            total: counter.total,
                            beadInRound: counter.beadInRound,
                            beadsPerRound: counter.beadsPerRound,
                            mirrored: leftHanded,
                            beadImageBytes: beadBytes,
                            beadColor: kMalaDefaultBeadColor,
                            threadColor: AppColors.malaThread,
                            onTap: onBead,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Opens Mala settings and confirms a bead or image change on return.
  Future<void> _openSettings(BuildContext context, Mantra mantra) async {
    final outcome = await MalaSettingsScreen.show(context, mantra: mantra);
    if (!context.mounted || outcome == null) return;
    final l10n = context.l10n;
    showMalaToast(context, switch (outcome) {
      MalaSettingsOutcome.beadStyleUpdated => l10n.mala_bead_style_updated,
      MalaSettingsOutcome.imageUpdated => l10n.mala_image_updated,
    });
  }
}

/// Bead count over a rounds row (`n` + mala icon + add button).
/// Left-aligned for the right-hand layout, right-aligned for the left hand.
class _CounterBlock extends StatelessWidget {
  const _CounterBlock({
    required this.beadInRound,
    required this.beadsPerRound,
    required this.rounds,
    required this.leftHanded,
    this.addRounds,
  });

  final int beadInRound;
  final int beadsPerRound;
  final int rounds;
  final bool leftHanded;
  final Widget? addRounds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final useTibetan = context.isTibetanLocale;
    final beadText = useTibetan ? toTibetanDigits(beadInRound) : '$beadInRound';
    final perRoundText = useTibetan
        ? toTibetanDigits(beadsPerRound)
        : '$beadsPerRound';
    final roundsText = useTibetan ? toTibetanDigits(rounds) : '$rounds';
    final roundsLabel = useTibetan
        ? toTibetanDigits(l10n.mala_rounds_count(rounds))
        : l10n.mala_rounds_count(rounds);
    final color = theme.colorScheme.onSurface;
    final mutedColor = color.withValues(alpha: 0.7);
    final beadStyle = theme.textTheme.displaySmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: color,
    );
    final perRoundStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w500,
      color: color,
    );
    final roundsStyle = theme.textTheme.titleLarge?.copyWith(color: mutedColor);

    return Semantics(
      label: l10n.mala_counter_semantics(
        beadInRound,
        beadsPerRound,
        roundsLabel,
      ),
      child: Column(
        crossAxisAlignment: leftHanded
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text.rich(
              key: const ValueKey('mala-bead-count'),
              TextSpan(
                text: beadText,
                style: beadStyle,
                children: [
                  TextSpan(text: '/$perRoundText', style: perRoundStyle),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Text(
                  roundsText,
                  key: const ValueKey('mala-rounds-count'),
                  style: roundsStyle,
                ),
              ),
              const SizedBox(width: 6),
              ExcludeSemantics(
                child: Image.asset(
                  AppAssets.homeMalaIcon,
                  width: 22,
                  height: 22,
                  color: mutedColor,
                  colorBlendMode: BlendMode.srcIn,
                ),
              ),
              if (addRounds != null) ...[const SizedBox(width: 10), addRounds!],
            ],
          ),
        ],
      ),
    );
  }
}

/// App bar with the Bluetooth mala button, the mantra name, the hand-layout
/// toggle and the settings menu.
class _MalaAppBar extends StatelessWidget {
  const _MalaAppBar({
    required this.title,
    this.leftHanded = false,
    this.onHandLayoutPressed,
    this.onMorePressed,
  });
  final String title;
  final bool leftHanded;
  final VoidCallback? onHandLayoutPressed;
  final VoidCallback? onMorePressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          // Takes the leading slot (48 wide) that keeps the title centred.
          const MalaDeviceButton(),
          Expanded(
            child: Center(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: withScriptFont(
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  title,
                ),
              ),
            ),
          ),
          IconButton(
            icon: _HandLayoutIcon(leftHanded: leftHanded),
            tooltip: context.l10n.mala_hand_layout_tooltip,
            onPressed: onHandLayoutPressed,
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, size: 24),
            tooltip: context.l10n.mala_settings_section,
            onPressed: onMorePressed,
          ),
        ],
      ),
    );
  }
}

/// Two mirrored triangles; the solid one marks the active hand.
class _HandLayoutIcon extends StatelessWidget {
  const _HandLayoutIcon({required this.leftHanded});

  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size.square(24),
      painter: _HandLayoutIconPainter(
        fillLeft: leftHanded,
        color:
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _HandLayoutIconPainter extends CustomPainter {
  const _HandLayoutIconPainter({required this.fillLeft, required this.color});

  final bool fillLeft;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    // Right-angle triangles with their vertical edge at the centre and the
    // hypotenuse running down to the outer bottom corner.
    final left = Path()
      ..moveTo(10 * s, 3 * s)
      ..lineTo(10 * s, 21 * s)
      ..lineTo(2 * s, 21 * s)
      ..close();
    final right = Path()
      ..moveTo(14 * s, 3 * s)
      ..lineTo(14 * s, 21 * s)
      ..lineTo(22 * s, 21 * s)
      ..close();
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * s
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(left, stroke);
    canvas.drawPath(right, stroke);
    canvas.drawPath(fillLeft ? left : right, fill);
  }

  @override
  bool shouldRepaint(covariant _HandLayoutIconPainter old) =>
      old.fillLeft != fillLeft || old.color != color;
}

/// Wraps the loading and error states with the app title.
class _MalaAppBarScaffold extends StatelessWidget {
  const _MalaAppBarScaffold({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: Center(
            child: Text(
              context.l10n.mala_app_title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({this.message, required this.onRetry});
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message ?? context.l10n.something_went_wrong),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: Text(context.l10n.retry)),
        ],
      ),
    );
  }
}
