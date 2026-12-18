import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/value_objects/responsive_image.dart';
import '../../domain/entities/mala_image_option.dart';
import '../../domain/entities/mala_skin.dart';
import '../../domain/entities/mantra.dart';
import '../../domain/entities/mantra_appearance.dart';
import 'mala_providers.dart';

/// The user's deity image and bead skin for one mantra, keyed by mantra id.
///
/// WeBuddhist-app saves this on the server per signed-in user; here it is
/// saved on the phone, with the picked image's and skin's links so they show
/// offline (the files themselves are cached by their link's path).
class MalaAppearanceNotifier extends FamilyNotifier<MantraAppearance, String> {
  /// Mantras whose picked image links were refreshed this session.
  static final Set<String> _refreshed = {};

  @visibleForTesting
  static void resetRefreshed() => _refreshed.clear();

  @override
  MantraAppearance build(String mantraId) {
    final appearance = ref
        .watch(malaLocalDataSourceProvider)
        .readAppearance(mantraId);
    if (appearance.deityImageId != null && _refreshed.add(mantraId)) {
      Future.microtask(_refreshPickedImage);
    }
    return appearance;
  }

  /// [option] null restores the mantra's default image. False when the save
  /// failed; nothing changed then.
  Future<bool> setDeityImage(MalaImageOption? option) =>
      _save(state.withDeityImage(option?.id, option?.image));

  /// [skin] null restores the default bead. False when the save failed.
  Future<bool> setMalaSkin(MalaSkin? skin) =>
      _save(state.withMalaSkin(skin?.id, skin?.url));

  Future<bool> _save(MantraAppearance next) async {
    try {
      await ref.read(malaLocalDataSourceProvider).writeAppearance(arg, next);
      state = next;
      return true;
    } catch (e) {
      debugPrint('Saving the appearance of mantra $arg failed: $e');
      return false;
    }
  }

  /// The saved links of a picked image expire after a day. Once a session,
  /// fetch the gallery again and store fresh links for the same pick; if the
  /// image was removed from the gallery, go back to the default.
  Future<void> _refreshPickedImage() async {
    final pickedId = state.deityImageId;
    if (pickedId == null) return;
    try {
      final options = await ref
          .read(malaRemoteDataSourceProvider)
          .deityImages(arg);
      if (options.isEmpty || state.deityImageId != pickedId) return;
      MalaImageOption? match;
      for (final option in options) {
        if (option.id == pickedId) match = option;
      }
      await _save(state.withDeityImage(match?.id, match?.image));
    } catch (_) {
      // Offline: keep the saved links; the cached file still shows.
    }
  }
}

final malaAppearanceProvider =
    NotifierProvider.family<MalaAppearanceNotifier, MantraAppearance, String>(
      MalaAppearanceNotifier.new,
    );

/// A mantra's deity gallery, for the Change image sheet. Fetched each time
/// the sheet opens, since the image links expire.
final malaDeityImagesProvider = FutureProvider.autoDispose
    .family<List<MalaImageOption>, String>((ref, mantraId) {
      return ref.watch(malaRemoteDataSourceProvider).deityImages(mantraId);
    });

/// Bead skins offered in the Bead style sheet (`GET /mala-skins`).
final malaSkinsProvider = FutureProvider.autoDispose<List<MalaSkin>>((ref) {
  return ref.watch(malaRemoteDataSourceProvider).skins();
});

/// The bead [mantra] shows without a pick: its own `mala_image_url`.
Uint8List? watchMalaDefaultBeadBytes(WidgetRef ref, Mantra mantra) =>
    watchBeadImageBytes(ref, mantra.beadImageUrl);

/// Bead artwork for [mantra]: the user's skin when they picked one (and it
/// has loaded), else the mantra's own bead.
Uint8List? watchMalaBeadBytes(WidgetRef ref, Mantra mantra) {
  final own = watchMalaDefaultBeadBytes(ref, mantra);
  final mantraId = mantra.mantraId;
  if (mantraId == null) return own;
  final skinUrl = ref.watch(malaAppearanceProvider(mantraId)).malaSkinUrl;
  if (skinUrl == null) return own;
  return watchBeadImageBytes(ref, skinUrl) ?? own;
}

/// The artwork shown above [mantra]: the user's pick, else its own.
ResponsiveImage? watchMalaMantraImage(WidgetRef ref, Mantra mantra) {
  final mantraId = mantra.mantraId;
  if (mantraId == null) return mantra.deityImage;
  final appearance = ref.watch(malaAppearanceProvider(mantraId));
  return appearance.deityImage ?? mantra.deityImage;
}
