import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

import 'mala_device_protocol.dart';
import 'mala_device_transport.dart';

/// Build with `--dart-define=MALA_BLE_DEBUG=true` to debug the Bluetooth link.
/// The search then asks iOS for every device nearby, not only those
/// advertising the mala service, and logs each one with its id, name and
/// advertised services; the sheet still lists only malas (by service or by
/// name). Connecting logs every step, the mala's services and
/// characteristics, and each state it notifies.
const bool kMalaBleDebug = bool.fromEnvironment('MALA_BLE_DEBUG');

void _log(String message) {
  if (kMalaBleDebug) debugPrint('[MalaBLE] $message');
}

/// The real Bluetooth LE link, through universal_ble.
///
/// Nothing touches Bluetooth until a method is called, so the iOS permission
/// prompt only shows once the user looks for a mala (or one is saved).
class UniversalBleMalaTransport implements MalaDeviceTransport {
  static const String _service = MalaDeviceProtocol.serviceUuid;

  @override
  Stream<MalaBluetoothAvailability> availability() {
    late final StreamController<MalaBluetoothAvailability> controller;
    StreamSubscription<AvailabilityState>? changes;
    var changed = false;
    void addIfFirst(MalaBluetoothAvailability value) {
      if (!changed && !controller.isClosed) controller.add(value);
    }

    Future<void> readFirst() async {
      // With the bluetooth-central background mode (Info.plist), universal_ble
      // creates iOS's Bluetooth manager at launch only once permission has
      // been granted. Before that, reading the availability does not create
      // it: the answer is "unknown" and nothing ever changes it, so the app
      // would wait for Bluetooth forever and never show iOS's permission
      // prompt. Requesting permission creates the manager, which shows the
      // prompt the first time and then reports the real state.
      try {
        await UniversalBle.requestPermissions();
      } catch (error) {
        // Denied: the state read below says unauthorized.
        _log('Bluetooth permission not granted: $error');
      }
      try {
        final state = await UniversalBle.getBluetoothAvailabilityState();
        _log('Bluetooth is ${state.name}');
        addIfFirst(_availability(state));
      } catch (error) {
        _log('Bluetooth state unreadable: $error');
        addIfFirst(MalaBluetoothAvailability.unsupported);
      }
    }

    controller = StreamController<MalaBluetoothAvailability>(
      onListen: () {
        changes = UniversalBle.availabilityStream.listen((state) {
          _log('Bluetooth is now ${state.name}');
          changed = true;
          controller.add(_availability(state));
        });
        unawaited(readFirst());
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  static MalaBluetoothAvailability _availability(AvailabilityState state) =>
      switch (state) {
        AvailabilityState.poweredOn => MalaBluetoothAvailability.on,
        AvailabilityState.poweredOff => MalaBluetoothAvailability.off,
        AvailabilityState.unauthorized =>
          MalaBluetoothAvailability.unauthorized,
        AvailabilityState.unsupported => MalaBluetoothAvailability.unsupported,
        AvailabilityState.unknown ||
        AvailabilityState.resetting => MalaBluetoothAvailability.unknown,
      };

  @override
  Stream<FoundMala> scan() {
    // iOS reports only devices advertising the mala service, unless debugging.
    const filtered = !kMalaBleDebug;
    late final StreamController<FoundMala> controller;
    StreamSubscription<BleDevice>? results;
    // What was last logged for each device: a device is logged again only
    // when its name or services change, not for every advertisement.
    final logged = <String, String>{};
    controller = StreamController<FoundMala>(
      onListen: () {
        results = UniversalBle.scanStream.listen(
          (device) {
            final name = device.name;
            final isMala = MalaDeviceProtocol.isMala(
              name: name,
              services: device.services,
            );
            if (kMalaBleDebug) {
              final line =
                  'name: ${name ?? '(none)'}, '
                  'services: ${device.services}, mala: $isMala';
              if (logged[device.deviceId] != line) {
                logged[device.deviceId] = line;
                _log('Seen ${device.deviceId} (rssi ${device.rssi}) $line');
              }
            }
            // Filtered by iOS, every device is a mala; otherwise keep malas.
            if (!filtered && !isMala) return;
            controller.add(
              FoundMala(
                id: device.deviceId,
                name: name == null || name.isEmpty
                    ? MalaDeviceProtocol.namePrefix
                    : name,
              ),
            );
          },
          onError: (Object error, StackTrace stack) {
            _log('Scan error: $error');
            if (!controller.isClosed) controller.addError(error, stack);
          },
        );
        _log(
          filtered
              ? 'Searching for the mala service $_service'
              : 'Searching for every device (no service filter)',
        );
        UniversalBle.startScan(
          scanFilter: filtered ? ScanFilter(withServices: [_service]) : null,
        ).catchError((Object error, StackTrace stack) {
          _log('Search could not start: $error');
          if (!controller.isClosed) controller.addError(error, stack);
        });
      },
      onCancel: () async {
        _log('Search stopped');
        await results?.cancel();
        try {
          await UniversalBle.stopScan();
        } catch (_) {
          // Bluetooth went off: the scan has stopped anyway.
        }
      },
    );
    return controller.stream;
  }

  @override
  Future<MalaDeviceConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final connection = _UniversalBleMalaConnection(deviceId);
    try {
      _log('Connecting to $deviceId');
      await UniversalBle.connect(deviceId, timeout: timeout);
      connection._watchLink();
      _log('Connected to $deviceId; discovering services');
      _checkServices(deviceId, await UniversalBle.discoverServices(deviceId));

      String? firmware;
      try {
        final bytes = await UniversalBle.read(
          deviceId,
          _service,
          MalaDeviceProtocol.firmwareUuid,
        );
        firmware = utf8.decode(bytes, allowMalformed: true).trim();
      } catch (error) {
        // Optional: an older firmware may not have it.
        _log('No firmware version: $error');
      }

      // Listen before subscribing, so no press in between is lost.
      connection._listenToReadings();
      await UniversalBle.subscribeNotifications(
        deviceId,
        _service,
        MalaDeviceProtocol.stateUuid,
      );
      final first = MalaDeviceReading.parse(
        await UniversalBle.read(
          deviceId,
          _service,
          MalaDeviceProtocol.stateUuid,
        ),
      );
      if (first == null) {
        throw const FormatException('Not a mala: unexpected state value');
      }
      _log('Mala $deviceId ready: firmware ${firmware ?? '?'}, $first');
      connection
        .._firmware = firmware == null || firmware.isEmpty ? null : firmware
        .._firstReading = first;
      return connection;
    } catch (error) {
      _log('Could not connect to $deviceId: $error');
      // Also cancels a connection iOS would otherwise keep trying.
      await connection.disconnect();
      rethrow;
    }
  }

  /// Throws unless [services] holds the mala service with its state and
  /// command characteristics, so a device that is not a mala (or one with
  /// other firmware) is refused with a clear reason.
  static void _checkServices(String deviceId, List<BleService> services) {
    if (kMalaBleDebug) {
      for (final service in services) {
        _log('$deviceId service ${service.uuid}');
        for (final characteristic in service.characteristics) {
          final properties = characteristic.properties.map((p) => p.name);
          _log('  ${characteristic.uuid} (${properties.join(', ')})');
        }
      }
    }
    final mala = services
        .where((service) => service.uuid.toLowerCase() == _service)
        .firstOrNull;
    if (mala == null) {
      throw const FormatException('Not a mala: no mala service');
    }
    final found = {for (final c in mala.characteristics) c.uuid.toLowerCase()};
    for (final needed in const [
      MalaDeviceProtocol.stateUuid,
      MalaDeviceProtocol.commandUuid,
    ]) {
      if (!found.contains(needed)) {
        throw FormatException('Not a mala: no characteristic $needed');
      }
    }
  }
}

class _UniversalBleMalaConnection implements MalaDeviceConnection {
  _UniversalBleMalaConnection(this.deviceId);

  @override
  final String deviceId;

  String? _firmware;
  late MalaDeviceReading _firstReading;
  final _readings = StreamController<MalaDeviceReading>();
  final _closed = Completer<void>();
  StreamSubscription<bool>? _link;
  StreamSubscription<Uint8List>? _values;

  @override
  String? get firmware => _firmware;

  @override
  MalaDeviceReading get firstReading => _firstReading;

  @override
  Stream<MalaDeviceReading> get readings => _readings.stream;

  @override
  Future<void> get closed => _closed.future;

  void _watchLink() {
    _link = UniversalBle.connectionStream(deviceId).listen((connected) {
      if (!connected) {
        _log('$deviceId disconnected');
        _close();
      }
    });
  }

  void _listenToReadings() {
    _values =
        UniversalBle.characteristicValueStream(
          deviceId,
          MalaDeviceProtocol.stateUuid,
          serviceId: MalaDeviceProtocol.serviceUuid,
        ).listen((bytes) {
          final reading = MalaDeviceReading.parse(bytes);
          if (reading == null) {
            _log('$deviceId sent a ${bytes.length}-byte state: ignored');
            return;
          }
          _log('$deviceId notified $reading');
          if (!_readings.isClosed) _readings.add(reading);
        });
  }

  void _close() {
    if (_closed.isCompleted) return;
    unawaited(_link?.cancel());
    unawaited(_values?.cancel());
    unawaited(_readings.close());
    _closed.complete();
  }

  @override
  Future<void> send(Uint8List command) {
    _log('$deviceId command $command');
    return UniversalBle.write(
      deviceId,
      MalaDeviceProtocol.serviceUuid,
      MalaDeviceProtocol.commandUuid,
      command,
    );
  }

  @override
  Future<void> disconnect() async {
    _close();
    try {
      await UniversalBle.disconnect(deviceId);
    } catch (_) {
      // Already gone.
    }
  }
}
