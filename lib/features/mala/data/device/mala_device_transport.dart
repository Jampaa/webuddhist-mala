import 'dart:typed_data';

import 'mala_device_protocol.dart';

/// Whether the phone's Bluetooth can be used.
enum MalaBluetoothAvailability { unknown, on, off, unauthorized, unsupported }

/// A mala seen while searching.
class FoundMala {
  const FoundMala({required this.id, required this.name});

  /// The platform's id for it (a UUID on iOS), kept to reconnect later.
  final String id;
  final String name;
}

/// The Bluetooth link to malas: the real one, or the demo mala.
abstract interface class MalaDeviceTransport {
  /// The current availability, then every change. The first listen may show
  /// iOS's Bluetooth permission prompt.
  Stream<MalaBluetoothAvailability> availability();

  /// Malas nearby, found by their advertised service. The search runs until
  /// the subscription is cancelled. The same mala can be reported more than
  /// once (its name may only come with a later report).
  Stream<FoundMala> scan();

  /// Connects to [deviceId], checks it is a mala and subscribes to its
  /// state. Throws when it cannot be reached in [timeout] or is not a mala.
  Future<MalaDeviceConnection> connect(String deviceId, {Duration timeout});
}

/// An open link to one mala.
abstract interface class MalaDeviceConnection {
  String get deviceId;

  /// Null if the mala did not say.
  String? get firmware;

  /// The state read just after connecting.
  MalaDeviceReading get firstReading;

  /// Every state the mala notifies after [firstReading], held until listened
  /// to. Single subscription.
  Stream<MalaDeviceReading> get readings;

  /// Completes once the link has ended, whoever ended it.
  Future<void> get closed;

  /// Writes a [MalaDeviceProtocol] command. Throws if the link is down.
  Future<void> send(Uint8List command);

  Future<void> disconnect();
}
