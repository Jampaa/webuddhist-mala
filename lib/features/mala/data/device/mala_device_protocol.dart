import 'dart:typed_data';

/// The Bluetooth LE protocol (version 1) of the ESP32 mala, whose firmware is
/// `MalaCounter.ino`. The firmware has the same UUIDs and byte layout: change
/// both together. Numbers are unsigned 32-bit, little-endian.
class MalaDeviceProtocol {
  MalaDeviceProtocol._();

  /// Advertised by the mala, so a scan finds only malas.
  static const String serviceUuid = 'ffb70001-7649-443b-a87c-317a20d5002c';

  /// Read and notify: a [MalaDeviceReading], 12 bytes.
  static const String stateUuid = 'ffb70002-7649-443b-a87c-317a20d5002c';

  /// Write: [showCount] or [findMala].
  static const String commandUuid = 'ffb70003-7649-443b-a87c-317a20d5002c';

  /// Read: the firmware version as text, e.g. `1.1.0`.
  static const String firmwareUuid = 'ffb70004-7649-443b-a87c-317a20d5002c';

  /// The mala advertises as this plus four hex digits: `WeBuddhist Mala 1A2B`.
  static const String namePrefix = 'WeBuddhist Mala';

  static const int _showCountCommand = 0x01;
  static const int _findCommand = 0x02;
  static const int _uint32Max = 0xFFFFFFFF;

  /// Asks the mala to show [count] (the app's count for its mantra).
  static Uint8List showCount(int count) {
    final data = ByteData(5)
      ..setUint8(0, _showCountCommand)
      ..setUint32(1, count.clamp(0, _uint32Max), Endian.little);
    return data.buffer.asUint8List();
  }

  /// "Find my mala": the mala flashes its screen.
  static Uint8List findMala() => Uint8List.fromList(const [_findCommand]);

  /// The count a [showCount] command carries, or null for another command.
  static int? decodeShowCount(List<int> command) {
    if (command.length < 5 || command[0] != _showCountCommand) return null;
    return ByteData.sublistView(
      Uint8List.fromList(command),
    ).getUint32(1, Endian.little);
  }

  static bool isFindMala(List<int> command) =>
      command.isNotEmpty && command[0] == _findCommand;

  /// Whether an advertisement is a mala's: it carries the mala service, or
  /// its name starts with [namePrefix] (the name comes in the scan response,
  /// which a phone may report only after the advertisement itself).
  static bool isMala({String? name, Iterable<String> services = const []}) {
    if (services.any((s) => s.toLowerCase() == serviceUuid)) return true;
    return name != null && name.startsWith(namePrefix);
  }
}

/// One value of the mala's state characteristic.
class MalaDeviceReading {
  const MalaDeviceReading({
    required this.beads,
    required this.shown,
    required this.resets,
  });

  /// Every press since the firmware first ran. It never goes back, so the
  /// app counts the difference between two readings.
  final int beads;

  /// The count on the mala's screen.
  final int shown;

  /// How many times the button was held to reset the count.
  final int resets;

  /// Null when [bytes] is too short to be a reading. Bytes past the twelfth
  /// are ignored, so a later firmware can add fields.
  static MalaDeviceReading? parse(List<int> bytes) {
    if (bytes.length < 12) return null;
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    return MalaDeviceReading(
      beads: data.getUint32(0, Endian.little),
      shown: data.getUint32(4, Endian.little),
      resets: data.getUint32(8, Endian.little),
    );
  }

  Uint8List toBytes() {
    final data = ByteData(12)
      ..setUint32(0, beads, Endian.little)
      ..setUint32(4, shown, Endian.little)
      ..setUint32(8, resets, Endian.little);
    return data.buffer.asUint8List();
  }

  @override
  bool operator ==(Object other) =>
      other is MalaDeviceReading &&
      other.beads == beads &&
      other.shown == shown &&
      other.resets == resets;

  @override
  int get hashCode => Object.hash(beads, shown, resets);

  @override
  String toString() =>
      'MalaDeviceReading(beads: $beads, shown: $shown, resets: $resets)';
}
