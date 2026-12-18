import 'dart:async';
import 'dart:typed_data';

import 'mala_device_protocol.dart';
import 'mala_device_transport.dart';

/// A pretend mala inside the app, for the iOS Simulator (which has no
/// Bluetooth) and for tests. Build with `--dart-define=MALA_DEMO=true` to use
/// it in place of Bluetooth; the Bluetooth mala sheet then has a button that
/// presses its bead.
///
/// It answers commands as the firmware does, from the same bytes.
class DemoMalaTransport implements MalaDeviceTransport {
  DemoMalaTransport({
    DemoMala? mala,
    this.scanDelay = const Duration(milliseconds: 600),
  }) : mala = mala ?? DemoMala();

  final DemoMala mala;

  /// How long a search takes to find the demo mala.
  final Duration scanDelay;

  final _changes = StreamController<MalaBluetoothAvailability>.broadcast();
  MalaBluetoothAvailability _bluetooth = MalaBluetoothAvailability.on;

  /// Turns the phone's pretend Bluetooth on or off.
  void setBluetooth(MalaBluetoothAvailability value) {
    _bluetooth = value;
    if (value != MalaBluetoothAvailability.on) mala.dropLink();
    _changes.add(value);
  }

  @override
  Stream<MalaBluetoothAvailability> availability() async* {
    yield _bluetooth;
    yield* _changes.stream;
  }

  @override
  Stream<FoundMala> scan() {
    late final StreamController<FoundMala> controller;
    Timer? found;
    controller = StreamController<FoundMala>(
      onListen: () {
        found = Timer(scanDelay, () {
          if (mala.inReach) {
            controller.add(
              const FoundMala(id: DemoMala.id, name: DemoMala.name),
            );
          }
        });
      },
      onCancel: () => found?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<MalaDeviceConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    await Future<void>.value();
    if (deviceId != DemoMala.id ||
        !mala.inReach ||
        _bluetooth != MalaBluetoothAvailability.on) {
      throw StateError('The demo mala is out of reach');
    }
    return mala._connect();
  }
}

/// The demo mala's button, screen and saved numbers.
class DemoMala {
  static const String id = 'demo-mala';
  static const String name = '${MalaDeviceProtocol.namePrefix} DEMO';
  static const String firmware = 'demo';

  int beads = 0;
  int shown = 0;
  int resets = 0;

  /// "Find my mala" requests received.
  int findRequests = 0;

  /// False as if switched off or carried away: the link drops and connecting
  /// fails until it is back.
  bool get inReach => _inReach;
  bool _inReach = true;
  set inReach(bool value) {
    _inReach = value;
    if (!value) dropLink();
  }

  _DemoMalaConnection? _connection;
  bool get connected => _connection != null;

  MalaDeviceReading get reading =>
      MalaDeviceReading(beads: beads, shown: shown, resets: resets);

  /// One press of the button: one bead.
  void press() {
    beads++;
    shown++;
    _publish();
  }

  /// The button held for three seconds.
  void holdToReset() {
    resets++;
    shown = 0;
    _publish();
  }

  /// The link ends without either side asking, as when out of reach.
  void dropLink() {
    final connection = _connection;
    _connection = null;
    connection?._close();
  }

  void _receive(List<int> command) {
    final count = MalaDeviceProtocol.decodeShowCount(command);
    if (count != null) {
      shown = count;
      _publish(); // The firmware confirms every count it is sent.
    } else if (MalaDeviceProtocol.isFindMala(command)) {
      findRequests++;
    }
  }

  void _publish() => _connection?._notify(reading);

  _DemoMalaConnection _connect() {
    dropLink();
    return _connection = _DemoMalaConnection(this);
  }
}

class _DemoMalaConnection implements MalaDeviceConnection {
  _DemoMalaConnection(this._mala) : firstReading = _mala.reading;

  final DemoMala _mala;
  final _readings = StreamController<MalaDeviceReading>();
  final _closed = Completer<void>();

  @override
  String get deviceId => DemoMala.id;

  @override
  String? get firmware => DemoMala.firmware;

  @override
  final MalaDeviceReading firstReading;

  @override
  Stream<MalaDeviceReading> get readings => _readings.stream;

  @override
  Future<void> get closed => _closed.future;

  void _notify(MalaDeviceReading reading) {
    if (!_readings.isClosed) _readings.add(reading);
  }

  void _close() {
    if (_closed.isCompleted) return;
    unawaited(_readings.close());
    _closed.complete();
  }

  @override
  Future<void> send(Uint8List command) async {
    if (_closed.isCompleted) {
      throw StateError('The demo mala is not connected');
    }
    _mala._receive(command);
  }

  @override
  Future<void> disconnect() async {
    if (_mala._connection == this) _mala._connection = null;
    _close();
  }
}
