import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/mala_local_datasource.dart';
import '../../domain/entities/mantra.dart';
import '../services/mala_sound_player.dart';

class MalaCounterState {
  const MalaCounterState({
    this.total = 0,
    this.lifetimeTotal = 0,
    this.beadsPerRound = kBeadsPerRound,
  });

  /// The count on screen; back to 0 after a reset.
  final int total;

  /// Every bead counted for this mantra on this phone, resets included.
  final int lifetimeTotal;
  final int beadsPerRound;

  int get beadInRound => total % beadsPerRound;

  /// Completed rounds: 0 at start, 1 only once the 108th bead lands.
  int get rounds => total ~/ beadsPerRound;

  /// The all-time figure shown in Mala settings.
  int get allTimeTotal => max(lifetimeTotal, total);

  MalaCounterState copyWith({int? total, int? lifetimeTotal}) =>
      MalaCounterState(
        total: total ?? this.total,
        lifetimeTotal: lifetimeTotal ?? this.lifetimeTotal,
        beadsPerRound: beadsPerRound,
      );
}

/// Per-mantra monotonic counter, saved on the phone at every bead.
///
/// Same public calls as WeBuddhist-app's `MalaCounterNotifier`
/// (`incrementBead`, `addRounds`, `addCount`, `resetCount`). That one waits
/// for the server count before enabling taps; with no sign-in here the count
/// lives only on the phone, so it is read synchronously and counting is
/// enabled from the first frame.
class MalaCounterNotifier extends StateNotifier<MalaCounterState> {
  MalaCounterNotifier({
    required String presetId,
    required MalaLocalDataSource local,
    MalaSoundPlayer? sound,
  }) : _presetId = presetId,
       _local = local,
       _sound = sound,
       super(_initialState(local, presetId));

  static MalaCounterState _initialState(
    MalaLocalDataSource local,
    String presetId,
  ) {
    final stored = local.read(presetId);
    return MalaCounterState(
      total: stored.total,
      lifetimeTotal: stored.lifetimeTotal,
    );
  }

  final String _presetId;
  final MalaLocalDataSource _local;
  final MalaSoundPlayer? _sound;

  /// +1 recitation. Monotonic — never decrements. Returns the new total.
  int incrementBead({
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) {
    final newTotal = state.total + 1;
    final roundComplete = newTotal % state.beadsPerRound == 0;
    state = state.copyWith(
      total: newTotal,
      lifetimeTotal: state.lifetimeTotal + 1,
    );
    unawaited(_local.addToTotal(_presetId, 1));

    if (soundEnabled) _sound?.play();
    if (vibrationEnabled) {
      HapticFeedback.lightImpact();
      if (roundComplete) HapticFeedback.mediumImpact();
    }
    return newTotal;
  }

  /// Adds completed mala rounds counted outside the app. Returns false when
  /// the add was ignored.
  bool addRounds(int rounds) => addCount(rounds * state.beadsPerRound);

  /// Adds [count] recitations made outside the app (monotonic). Returns false
  /// when the add was ignored.
  bool addCount(int count) {
    if (count <= 0) return false;
    state = state.copyWith(
      total: state.total + count,
      lifetimeTotal: state.lifetimeTotal + count,
    );
    unawaited(_local.addToTotal(_presetId, count));
    return true;
  }

  /// Puts the count back to zero. The all-time total is kept.
  Future<bool> resetCount() async {
    try {
      await _local.clearSession(_presetId);
    } catch (_) {
      return false;
    }
    if (!mounted) return false;
    state = state.copyWith(total: 0);
    return true;
  }
}
