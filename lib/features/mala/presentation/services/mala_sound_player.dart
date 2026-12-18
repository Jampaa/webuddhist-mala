import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/constants/app_assets.dart';

/// Plays a short click on every mala bead count. Loaded once and restarted
/// from the top on each tap so rapid counting stays responsive (as in
/// WeBuddhist-app).
///
/// The audio session is "ambient": the click mixes with music or a teaching
/// playing in another app instead of stopping it, and respects the silent
/// switch.
class MalaSoundPlayer {
  AudioPlayer? _player;
  bool _isLoaded = false;

  Future<void> init() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.ambient,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.mixWithOthers,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.sonification,
            usage: AndroidAudioUsage.assistanceSonification,
          ),
          androidAudioFocusGainType:
              AndroidAudioFocusGainType.gainTransientMayDuck,
        ),
      );
      final player = AudioPlayer(handleInterruptions: false);
      await player.setAsset(AppAssets.malaSound);
      _player = player;
      _isLoaded = true;
    } catch (e) {
      debugPrint('MalaSoundPlayer: failed to load the bead sound: $e');
    }
  }

  void play() {
    final player = _player;
    if (!_isLoaded || player == null) return;
    player.seek(Duration.zero).then((_) => player.play());
  }

  Future<void> dispose() async {
    await _player?.dispose();
    _player = null;
    _isLoaded = false;
  }
}
