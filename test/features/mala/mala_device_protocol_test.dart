import 'package:flutter_test/flutter_test.dart';
import 'package:webuddhist_mala/features/mala/data/device/mala_device_protocol.dart';

// The byte layouts here are the firmware's (MalaCounter.ino): little-endian
// uint32s. A change on one side must be made on the other.
void main() {
  test('reads the 12-byte state: beads, shown, resets', () {
    final reading = MalaDeviceReading.parse([
      0x10, 0x27, 0x00, 0x00, // beads 10000
      0x6C, 0x00, 0x00, 0x00, // shown 108
      0x02, 0x00, 0x00, 0x00, // resets 2
    ]);
    expect(
      reading,
      const MalaDeviceReading(beads: 10000, shown: 108, resets: 2),
    );
  });

  test('reads uint32s up to the top bit', () {
    final reading = MalaDeviceReading.parse([
      0xFF, 0xFF, 0xFF, 0xFF, //
      0x00, 0x00, 0x00, 0x80, //
      0x01, 0x00, 0x00, 0x00,
    ]);
    expect(reading!.beads, 0xFFFFFFFF);
    expect(reading.shown, 0x80000000);
  });

  test('a short value is not a reading; extra bytes are ignored', () {
    expect(MalaDeviceReading.parse(List.filled(11, 0)), isNull);
    expect(
      MalaDeviceReading.parse([...List.filled(12, 0), 9, 9]),
      const MalaDeviceReading(beads: 0, shown: 0, resets: 0),
    );
  });

  test('a reading survives a round trip', () {
    const reading = MalaDeviceReading(beads: 70000, shown: 216, resets: 3);
    expect(MalaDeviceReading.parse(reading.toBytes()), reading);
  });

  test('show count is 0x01 then the count', () {
    expect(MalaDeviceProtocol.showCount(0x01020304), [0x01, 4, 3, 2, 1]);
    expect(MalaDeviceProtocol.showCount(0), [0x01, 0, 0, 0, 0]);
    expect(MalaDeviceProtocol.decodeShowCount([0x01, 4, 3, 2, 1]), 0x01020304);
    expect(MalaDeviceProtocol.decodeShowCount([0x02]), isNull);
  });

  test('find my mala is the single byte 0x02', () {
    expect(MalaDeviceProtocol.findMala(), [0x02]);
    expect(MalaDeviceProtocol.isFindMala([0x02]), isTrue);
    expect(MalaDeviceProtocol.isFindMala([0x01, 0, 0, 0, 0]), isFalse);
  });

  test('a mala is known by its service or by its name', () {
    // The firmware advertises the service and puts the name in the scan
    // response, so a report can carry either one alone.
    expect(
      MalaDeviceProtocol.isMala(
        services: ['FFB70001-7649-443B-A87C-317A20D5002C'],
      ),
      isTrue,
    );
    expect(MalaDeviceProtocol.isMala(name: 'WeBuddhist Mala 1A2B'), isTrue);
    expect(
      MalaDeviceProtocol.isMala(
        name: 'Headphones',
        services: ['0000180f-0000-1000-8000-00805f9b34fb'],
      ),
      isFalse,
    );
    expect(MalaDeviceProtocol.isMala(), isFalse);
  });

  test('UUIDs match the firmware', () {
    expect(
      MalaDeviceProtocol.serviceUuid,
      'ffb70001-7649-443b-a87c-317a20d5002c',
    );
    expect(MalaDeviceProtocol.stateUuid, 'ffb70002-7649-443b-a87c-317a20d5002c');
    expect(
      MalaDeviceProtocol.commandUuid,
      'ffb70003-7649-443b-a87c-317a20d5002c',
    );
    expect(
      MalaDeviceProtocol.firmwareUuid,
      'ffb70004-7649-443b-a87c-317a20d5002c',
    );
  });
}
