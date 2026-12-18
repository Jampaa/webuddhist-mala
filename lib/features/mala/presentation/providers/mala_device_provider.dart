import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_config.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/storage/storage_keys.dart';
import '../../data/device/demo_mala_transport.dart';
import '../../data/device/mala_device_protocol.dart';
import '../../data/device/mala_device_transport.dart';
import '../../data/device/universal_ble_mala_transport.dart';
import 'mala_counter_notifier.dart';
import 'mala_last_used_provider.dart';
import 'mala_providers.dart';

/// Build with `--dart-define=MALA_DEMO=true` to use the demo mala in place of
/// Bluetooth (the iOS Simulator has no Bluetooth).
const bool kMalaDemoDevice = bool.fromEnvironment('MALA_DEMO');

enum MalaLinkStatus {
  /// No mala saved, or Bluetooth can't be used.
  none,
  connecting,
  connected,

  /// The saved mala is out of reach; the app keeps trying.
  reconnecting,

  /// The user disconnected the saved mala; the app waits for Reconnect.
  paused,
}

/// The mala this phone pairs with.
class SavedMala {
  const SavedMala({required this.id, required this.name});

  final String id;
  final String name;
}

class MalaDeviceState {
  const MalaDeviceState({
    this.started = false,
    this.bluetooth = MalaBluetoothAvailability.unknown,
    this.saved,
    this.link = MalaLinkStatus.none,
    this.firmware,
    this.searching = false,
    this.searched = false,
    this.found = const [],
    this.pairingId,
    this.pairingFailed = false,
    this.offlineBeads = 0,
    this.targetTitle,
  });

  /// Whether the app has started using Bluetooth this run.
  final bool started;
  final MalaBluetoothAvailability bluetooth;
  final SavedMala? saved;
  final MalaLinkStatus link;

  /// The connected mala's firmware version.
  final String? firmware;

  /// Looking for malas to pair with.
  final bool searching;

  /// A search has finished (whatever it found).
  final bool searched;
  final List<FoundMala> found;

  /// The found mala being connected to for the first time.
  final String? pairingId;
  final bool pairingFailed;

  /// Beads the mala counted while not connected, waiting for the user to add
  /// or discard them.
  final int offlineBeads;

  /// The mantra beads from the mala count into: the one on the mala screen.
  final String? targetTitle;

  bool get isConnected => link == MalaLinkStatus.connected;

  bool get bluetoothUnusable => switch (bluetooth) {
    MalaBluetoothAvailability.off ||
    MalaBluetoothAvailability.unauthorized ||
    MalaBluetoothAvailability.unsupported => true,
    MalaBluetoothAvailability.on || MalaBluetoothAvailability.unknown => false,
  };

  static const Object _keep = Object();

  MalaDeviceState copyWith({
    bool? started,
    MalaBluetoothAvailability? bluetooth,
    Object? saved = _keep,
    MalaLinkStatus? link,
    Object? firmware = _keep,
    bool? searching,
    bool? searched,
    List<FoundMala>? found,
    Object? pairingId = _keep,
    bool? pairingFailed,
    int? offlineBeads,
    Object? targetTitle = _keep,
  }) => MalaDeviceState(
    started: started ?? this.started,
    bluetooth: bluetooth ?? this.bluetooth,
    saved: identical(saved, _keep) ? this.saved : saved as SavedMala?,
    link: link ?? this.link,
    firmware: identical(firmware, _keep) ? this.firmware : firmware as String?,
    searching: searching ?? this.searching,
    searched: searched ?? this.searched,
    found: found ?? this.found,
    pairingId: identical(pairingId, _keep)
        ? this.pairingId
        : pairingId as String?,
    pairingFailed: pairingFailed ?? this.pairingFailed,
    offlineBeads: offlineBeads ?? this.offlineBeads,
    targetTitle: identical(targetTitle, _keep)
        ? this.targetTitle
        : targetTitle as String?,
  );
}

/// The Bluetooth mala: pairing, keeping it connected, and counting its beads
/// into the mantra on the mala screen.
///
/// How the counts stay in step (see `MalaDeviceProtocol`):
/// - The mala's bead number never goes back. Each new reading adds the
///   difference to the mantra, so a missed notification loses nothing.
/// - A higher bead number at connection time means beads were counted while
///   apart; the user is asked whether to add them ([offlineBeads]).
/// - Holding the mala's button to reset resets the mantra too (all-time
///   total kept), as the Reset count setting does.
/// - Whenever the mantra's count differs from the mala's screen, the app
///   sends it, so the screen shows the same count as the phone.
class MalaDeviceController extends StateNotifier<MalaDeviceState> {
  MalaDeviceController({
    required Ref ref,
    required MalaDeviceTransport transport,
    required SharedPreferences prefs,
    this.searchTime = const Duration(seconds: 12),
  }) : _ref = ref,
       _transport = transport,
       _prefs = prefs,
       _paused = prefs.getBool(StorageKeys.malaDevicePaused) ?? false,
       _lastBeads = prefs.getInt(StorageKeys.malaDeviceBeads),
       super(_restore(prefs)) {
    // A mala paired before: connect to it from launch.
    if (state.saved != null && !_paused) start();
  }

  static MalaDeviceState _restore(SharedPreferences prefs) {
    final id = prefs.getString(StorageKeys.malaDeviceId);
    final paused = prefs.getBool(StorageKeys.malaDevicePaused) ?? false;
    return MalaDeviceState(
      saved: id == null
          ? null
          : SavedMala(
              id: id,
              name:
                  prefs.getString(StorageKeys.malaDeviceName) ??
                  MalaDeviceProtocol.namePrefix,
            ),
      link: id != null && paused ? MalaLinkStatus.paused : MalaLinkStatus.none,
      offlineBeads: prefs.getInt(StorageKeys.malaDeviceOfflineBeads) ?? 0,
    );
  }

  /// How long a search for malas lasts.
  final Duration searchTime;

  static const Duration _pairTimeout = Duration(seconds: 15);
  static const Duration _reconnectTimeout = Duration(seconds: 30);

  final Ref _ref;
  final MalaDeviceTransport _transport;
  final SharedPreferences _prefs;

  StreamSubscription<MalaBluetoothAvailability>? _availability;

  bool _wantsSearch = false;
  StreamSubscription<FoundMala>? _search;
  Timer? _searchTimer;

  bool _paused;
  int _linkGeneration = 0;
  int? _runningLink;
  MalaDeviceConnection? _handover;
  MalaDeviceConnection? _connection;
  StreamSubscription<MalaDeviceReading>? _readings;
  Timer? _napTimer;
  Completer<void>? _nap;

  int? _lastBeads;
  int _lastResets = 0;
  int? _deviceShows;
  bool _readingInProgress = false;
  bool _writing = false;
  int? _writingValue;
  int? _wantShown;

  /// Beads that came before any mantra was on screen.
  int _unassigned = 0;
  String? _targetId;
  ProviderSubscription<MalaCounterState>? _targetCounter;

  // ============ Bluetooth ============

  /// Starts using Bluetooth. The first time, iOS asks for permission.
  void start() {
    if (_availability != null || !mounted) return;
    state = state.copyWith(started: true);
    _availability = _transport.availability().listen(
      _onAvailability,
      onError: (Object _) =>
          _onAvailability(MalaBluetoothAvailability.unsupported),
    );
  }

  void _onAvailability(MalaBluetoothAvailability value) {
    if (!mounted) return;
    state = state.copyWith(bluetooth: value);
    if (value == MalaBluetoothAvailability.on) {
      if (_wantsSearch && _search == null) _startScan();
      _ensureLink();
    } else {
      _stopScan();
      final connection = _connection;
      if (connection != null) unawaited(connection.disconnect());
      _wake();
    }
  }

  // ============ Searching ============

  /// Looks for malas nearby for [searchTime].
  void search() {
    if (!mounted) return;
    start();
    _wantsSearch = true;
    state = state.copyWith(
      searching: true,
      searched: false,
      found: const [],
      pairingFailed: false,
    );
    if (state.bluetooth == MalaBluetoothAvailability.on) _startScan();
  }

  void stopSearch() {
    _wantsSearch = false;
    _stopScan();
    if (mounted && state.searching) {
      state = state.copyWith(searching: false);
    }
  }

  void _startScan() {
    _stopScan();
    _search = _transport.scan().listen(
      _onFound,
      onError: (Object _) => _endSearch(),
    );
    _searchTimer = Timer(searchTime, _endSearch);
  }

  void _stopScan() {
    _searchTimer?.cancel();
    _searchTimer = null;
    final search = _search;
    _search = null;
    if (search != null) unawaited(search.cancel());
  }

  void _endSearch() {
    _wantsSearch = false;
    _stopScan();
    if (mounted) state = state.copyWith(searching: false, searched: true);
  }

  void _onFound(FoundMala mala) {
    if (!mounted) return;
    final found = [...state.found];
    final i = found.indexWhere((m) => m.id == mala.id);
    if (i < 0) {
      found.add(mala);
    } else if (mala.name != MalaDeviceProtocol.namePrefix &&
        mala.name != found[i].name) {
      found[i] = mala; // Its full name came with a later report.
    } else {
      return;
    }
    state = state.copyWith(found: found);
  }

  // ============ Pairing and the link ============

  /// Connects to [mala] and keeps it connected from now on. False when it
  /// could not be reached.
  Future<bool> connectTo(FoundMala mala) async {
    stopSearch();
    if (!mounted) return false;
    state = state.copyWith(pairingId: mala.id, pairingFailed: false);
    final MalaDeviceConnection connection;
    try {
      connection = await _transport.connect(mala.id, timeout: _pairTimeout);
    } catch (_) {
      if (mounted) state = state.copyWith(pairingId: null, pairingFailed: true);
      return false;
    }
    if (!mounted) {
      await connection.disconnect();
      return false;
    }

    // Leave the mala used until now, if any.
    await _closeLink();
    if (!mounted) {
      await connection.disconnect();
      return false;
    }
    if (state.saved?.id != mala.id) _setLastBeads(null);
    _setPaused(false);
    unawaited(_prefs.setString(StorageKeys.malaDeviceId, mala.id));
    unawaited(_prefs.setString(StorageKeys.malaDeviceName, mala.name));
    state = state.copyWith(
      saved: SavedMala(id: mala.id, name: mala.name),
      pairingId: null,
      found: const [],
      searched: false,
    );
    _handover = connection;
    _ensureLink();
    return true;
  }

  /// Disconnects the mala until [reconnect]. Its beads count on it meanwhile.
  Future<void> disconnect() async {
    _setPaused(true);
    await _closeLink();
    if (mounted && state.saved != null) {
      state = state.copyWith(link: MalaLinkStatus.paused);
    }
  }

  void reconnect() {
    if (!mounted || state.saved == null) return;
    _setPaused(false);
    state = state.copyWith(link: MalaLinkStatus.none);
    start();
    _ensureLink();
  }

  /// Unpairs the mala. Beads already counted stay in their mantras.
  Future<void> forget() async {
    await _closeLink();
    _setPaused(false);
    _setLastBeads(null);
    unawaited(_prefs.remove(StorageKeys.malaDeviceId));
    unawaited(_prefs.remove(StorageKeys.malaDeviceName));
    if (mounted) {
      state = state.copyWith(
        saved: null,
        link: MalaLinkStatus.none,
        firmware: null,
      );
    }
  }

  /// "Find my mala": its screen flashes. False when it is not connected.
  Future<bool> findMala() async {
    final connection = _connection;
    if (connection == null) return false;
    try {
      await connection.send(MalaDeviceProtocol.findMala());
      return true;
    } catch (_) {
      return false;
    }
  }

  bool get _shouldLink =>
      mounted &&
      !_paused &&
      state.saved != null &&
      state.bluetooth == MalaBluetoothAvailability.on;

  /// Starts the link loop unless it runs already.
  void _ensureLink() {
    if (_runningLink != null || !_shouldLink) return;
    unawaited(_runLink(_linkGeneration));
  }

  /// Ends the current link and the loop keeping it.
  Future<void> _closeLink() async {
    _linkGeneration++;
    _runningLink = null;
    _wake();
    final handover = _handover;
    _handover = null;
    if (handover != null) await handover.disconnect();
    final connection = _connection;
    if (connection != null) {
      _detach(connection);
      await connection.disconnect();
    }
  }

  /// Keeps the saved mala connected: connects, follows the link until it
  /// ends, then tries again, waiting a little longer after each failure.
  Future<void> _runLink(int generation) async {
    _runningLink = generation;
    bool current() => generation == _linkGeneration && _shouldLink;
    var failures = 0;
    var wasConnected = false;
    try {
      while (current()) {
        _setLink(
          failures == 0 && !wasConnected
              ? MalaLinkStatus.connecting
              : MalaLinkStatus.reconnecting,
        );
        final MalaDeviceConnection connection;
        try {
          final handover = _handover;
          _handover = null;
          connection =
              handover ??
              await _transport.connect(
                state.saved!.id,
                timeout: _reconnectTimeout,
              );
        } catch (_) {
          if (!current()) break;
          failures++;
          _setLink(MalaLinkStatus.reconnecting);
          await _sleep(Duration(seconds: min(10, 1 << failures)));
          continue;
        }
        if (!current()) {
          await connection.disconnect();
          break;
        }
        failures = 0;
        wasConnected = true;
        _attach(connection);
        await connection.closed;
        _detach(connection);
      }
    } finally {
      if (_runningLink == generation) {
        _runningLink = null;
        if (generation == _linkGeneration && mounted) {
          _setLink(MalaLinkStatus.none);
        }
      }
    }
  }

  void _setLink(MalaLinkStatus link) {
    if (!mounted) return;
    final shown = _paused && state.saved != null ? MalaLinkStatus.paused : link;
    if (state.link != shown) state = state.copyWith(link: shown);
  }

  void _setPaused(bool paused) {
    _paused = paused;
    unawaited(
      paused
          ? _prefs.setBool(StorageKeys.malaDevicePaused, true)
          : _prefs.remove(StorageKeys.malaDevicePaused),
    );
  }

  Future<void> _sleep(Duration duration) {
    _wake();
    final nap = Completer<void>();
    _nap = nap;
    _napTimer = Timer(duration, () {
      if (!nap.isCompleted) nap.complete();
    });
    return nap.future;
  }

  /// Ends a wait between connection attempts early.
  void _wake() {
    _napTimer?.cancel();
    _napTimer = null;
    final nap = _nap;
    _nap = null;
    if (nap != null && !nap.isCompleted) nap.complete();
  }

  void _attach(MalaDeviceConnection connection) {
    _connection = connection;
    final first = connection.firstReading;
    final last = _lastBeads;
    // A mala whose number went back was erased or re-flashed: count from
    // its new number.
    final offline = last != null && first.beads > last
        ? first.beads - last
        : 0;
    _setLastBeads(first.beads);
    _lastResets = first.resets;
    _deviceShows = first.shown;
    state = state.copyWith(
      link: MalaLinkStatus.connected,
      firmware: connection.firmware,
    );
    if (offline > 0) _addOfflineBeads(offline);
    _readings = connection.readings.listen(_onReading);
    _syncDisplay();
  }

  void _detach(MalaDeviceConnection connection) {
    if (_connection != connection) return;
    _connection = null;
    final readings = _readings;
    _readings = null;
    if (readings != null) unawaited(readings.cancel());
    _deviceShows = null;
    _wantShown = null;
  }

  // ============ Counting ============

  void _onReading(MalaDeviceReading reading) {
    final last = _lastBeads ?? reading.beads;
    // Around connecting, an older reading can arrive after a newer one.
    if (reading.beads < last || reading.resets < _lastResets) return;

    _readingInProgress = true;
    try {
      _deviceShows = reading.shown;
      if (reading.beads > last) {
        _setLastBeads(reading.beads);
        _countBeads(reading.beads - last);
      }
      if (reading.resets > _lastResets) {
        _lastResets = reading.resets;
        _resetTarget();
      }
    } finally {
      _readingInProgress = false;
    }
    _syncDisplay();
  }

  void _countBeads(int count) {
    final id = _targetId;
    if (id == null) {
      _unassigned += count;
      return;
    }
    _ref.read(malaCounterProvider(id).notifier).addCount(count);
    unawaited(
      _ref.read(malaLastUsedStoreProvider).record(AppConfig.localUserId, id),
    );
  }

  void _resetTarget() {
    final id = _targetId;
    if (id == null) return;
    unawaited(_ref.read(malaCounterProvider(id).notifier).resetCount());
  }

  void _setLastBeads(int? beads) {
    _lastBeads = beads;
    unawaited(
      beads == null
          ? _prefs.remove(StorageKeys.malaDeviceBeads)
          : _prefs.setInt(StorageKeys.malaDeviceBeads, beads),
    );
  }

  void _addOfflineBeads(int count) {
    final total = state.offlineBeads + count;
    state = state.copyWith(offlineBeads: total);
    unawaited(_prefs.setInt(StorageKeys.malaDeviceOfflineBeads, total));
  }

  /// Adds (or with [add] false, drops) [count] of the beads counted while
  /// the mala was not connected. Returns how many were added.
  int resolveOfflineBeads({required bool add, required int count}) {
    if (!mounted) return 0;
    final taken = min(count, state.offlineBeads);
    if (taken <= 0) return 0;
    final left = state.offlineBeads - taken;
    state = state.copyWith(offlineBeads: left);
    unawaited(
      left > 0
          ? _prefs.setInt(StorageKeys.malaDeviceOfflineBeads, left)
          : _prefs.remove(StorageKeys.malaDeviceOfflineBeads),
    );
    if (!add) return 0;
    _countBeads(taken);
    return taken;
  }

  // ============ The mantra on screen ============

  /// The mala screen calls this with the mantra it shows: the mala's beads
  /// count into it, and the mala's screen shows its count.
  void setTarget(String presetId, String title) {
    if (!mounted) return;
    if (_targetId != presetId) {
      _targetCounter?.close();
      _targetId = presetId;
      _targetCounter = _ref.listen<MalaCounterState>(
        malaCounterProvider(presetId),
        (_, _) => _syncDisplay(),
      );
      if (_unassigned > 0) {
        final count = _unassigned;
        _unassigned = 0;
        _countBeads(count);
      }
    }
    if (state.targetTitle != title) {
      state = state.copyWith(targetTitle: title);
    }
    _syncDisplay();
  }

  /// Sends the mantra's count to the mala when its screen shows another.
  /// One write at a time; a newer count replaces one still waiting.
  void _syncDisplay() {
    if (_readingInProgress) return;
    final id = _targetId;
    final connection = _connection;
    if (id == null || connection == null) return;
    final total = _ref.read(malaCounterProvider(id)).total;
    final showing = _writing ? _writingValue : _deviceShows;
    if (total == showing) {
      _wantShown = null;
      return;
    }
    _wantShown = total;
    if (!_writing) unawaited(_writeShown(connection));
  }

  Future<void> _writeShown(MalaDeviceConnection connection) async {
    _writing = true;
    try {
      while (_wantShown != null && _connection == connection) {
        final value = _wantShown!;
        _wantShown = null;
        _writingValue = value;
        try {
          await connection.send(MalaDeviceProtocol.showCount(value));
          if (_connection == connection) _deviceShows = value;
        } catch (_) {
          break; // The link dropped; the next connection sends it again.
        }
      }
    } finally {
      _writing = false;
      _writingValue = null;
    }
  }

  @override
  void dispose() {
    _linkGeneration++;
    _wake();
    _stopScan();
    unawaited(_availability?.cancel());
    _targetCounter?.close();
    unawaited(_readings?.cancel());
    final connection = _connection ?? _handover;
    _connection = null;
    _handover = null;
    if (connection != null) unawaited(connection.disconnect());
    super.dispose();
  }
}

/// The Bluetooth link: the demo mala when built with `MALA_DEMO`.
final malaDeviceTransportProvider = Provider<MalaDeviceTransport>((ref) {
  return kMalaDemoDevice ? DemoMalaTransport() : UniversalBleMalaTransport();
});

/// Kept for the app's life, so beads from the mala count while another
/// screen shows (and, with the bluetooth-central background mode, while the
/// phone is locked).
final malaDeviceProvider =
    StateNotifierProvider<MalaDeviceController, MalaDeviceState>((ref) {
      return MalaDeviceController(
        ref: ref,
        transport: ref.watch(malaDeviceTransportProvider),
        prefs: ref.watch(sharedPreferencesProvider),
      );
    });

/// "Connected", "Waiting for your mala…", "Bluetooth is off"... With [short],
/// a version that fits beside a settings label.
String malaDeviceStatusLabel(
  AppLocalizations l10n,
  MalaDeviceState device, {
  bool short = false,
}) {
  switch (device.bluetooth) {
    case MalaBluetoothAvailability.off:
      return l10n.mala_device_bluetooth_off;
    case MalaBluetoothAvailability.unauthorized:
      return short
          ? l10n.mala_device_bluetooth_not_allowed
          : l10n.mala_device_bluetooth_unauthorized;
    case MalaBluetoothAvailability.unsupported:
      return short
          ? l10n.mala_device_unavailable
          : l10n.mala_device_bluetooth_unsupported;
    case MalaBluetoothAvailability.on || MalaBluetoothAvailability.unknown:
      break;
  }
  return switch (device.link) {
    MalaLinkStatus.connected => l10n.mala_device_connected,
    MalaLinkStatus.connecting => l10n.mala_device_connecting,
    MalaLinkStatus.reconnecting => l10n.mala_device_reconnecting,
    MalaLinkStatus.paused || MalaLinkStatus.none => l10n.mala_device_disconnected,
  };
}
