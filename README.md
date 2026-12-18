# WeBuddhist Mala

An iPhone mala (prayer-bead) counter. It has the same mala screen as the
WeBuddhist app, works without an account, and keeps every count on the phone.
It pairs with a Bluetooth ESP32 mala, whose presses count into the mantra on
screen.

## What it does

- **Mantras**: the WeBuddhist mantra list in English or Tibetan. The first
  launch works offline from a copy bundled in the app. When online, the list
  is refreshed from the public WeBuddhist API (no login) and saved for the
  next launch.
- **Counting**: tap or swipe the bead string to count. The screen shows
  `n/108` and the number of rounds. There is a click sound and a vibration per
  bead, and a stronger vibration when a round ends. Counts are saved on the
  phone and never sent anywhere.
- **Add rounds** done away from the app with the `+` button.
- **Carousel**: arrows or swipes move between mantras, and each mantra keeps
  its own count. The app reopens on the last mantra counted.
- **Hand layout**: the toolbar button mirrors the screen for left-handed use.
- **Settings**: mantra animation speed, sound, vibration, all-time total,
  reset count (the all-time total is kept), bead style, change image, mantra
  language, and share.
- Bead pictures are saved on the phone, so a chosen style still shows offline.
- **Bluetooth mala**: the Bluetooth button at the top left (or Mala settings >
  Bluetooth mala) finds and connects the ESP32 mala. The phone remembers it
  and reconnects when it is back in range; counting goes on with the app in
  the background or the screen locked. Each press
  on the mala counts into the mantra on screen (silently: the mala's button is
  the click), and the mala's screen shows that mantra's count. Holding its
  button for 3 seconds resets the mantra (the all-time total is kept). Beads
  pressed while it was not connected are offered when it reconnects: add them
  or discard them. Also Find my mala (its screen flashes), Disconnect and
  Forget.

## Run it

```sh
flutter pub get
flutter test          # 98 tests
flutter run           # on a connected iPhone or a simulator
```

The simulator has no Bluetooth. To try the mala flow without hardware, run
with a demo mala built into the app; the Bluetooth sheet then has buttons
that press its bead and hold it to reset:

```sh
flutter run --dart-define=MALA_DEMO=true
```

The app is iPhone-only and portrait-only.

Xcode needs the iOS platform installed (Xcode > Settings > Components, or
`xcodebuild -downloadPlatform iOS`). To install on a real iPhone, open
`ios/Runner.xcworkspace` and pick a signing team under
Runner > Signing & Capabilities.

## Code layout

`lib/features/mala` mirrors `lib/features/mala` in WeBuddhist-app so it can
be merged back. Two rules keep that possible:

- WeBuddhist-app allows Dart 3.7, so the code avoids null-aware list elements
  and private named parameters (two lints are turned off in
  `analysis_options.yaml` for this reason).
- Settings use the same SharedPreferences keys as WeBuddhist-app
  (`lib/core/storage/storage_keys.dart`).

Where things are saved:

| What | Where |
| --- | --- |
| Counts per mantra | Hive box `mala_counts`, key `local:{presetId}` |
| Mantra list per language | Hive box `mala_counts`, key `catalogue:v3:local:{lang}` |
| Bead style and image picks | Hive box `mala_counts`, key `appearance:local:{mantraId}` |
| Bead pictures | Hive box `mala_media`, keyed by the image link without its query |
| Settings, last-used mantra | SharedPreferences |
| Paired mala, its last bead number, beads waiting to be added | SharedPreferences (`mala_device_*`) |

## The Bluetooth mala

The firmware is `MalaCounter.ino` (ESP32-C3 Super Mini, SSD1306 OLED, one
button), in its own repository:
[mala-firmware](https://github.com/Jampaa/mala-firmware). Its README lists the
wiring and the Arduino IDE settings. App 1.0.0 works with firmware 1.1.1
(Bluetooth protocol version 1). The app's side of the link is in
`lib/features/mala/data/device/`, and `mala_device_protocol.dart` must match
the firmware:

| Characteristic | UUID | |
| --- | --- | --- |
| Service | `ffb70001-7649-443b-a87c-317a20d5002c` | advertised, so a search finds only malas |
| State | `ffb70002-…` | read, notify: `beads`, `shown`, `resets`, each uint32 little-endian |
| Command | `ffb70003-…` | write: `0x01` + uint32 = show this count; `0x02` = find my mala |
| Firmware | `ffb70004-…` | read: version text |

`beads` counts every press and never goes back, so the app adds the
difference between two readings and a missed notification loses nothing. A
higher number at connection time means beads were counted while apart. The
link has no pairing or encryption: anyone nearby with a BLE app could
connect to a mala that is not connected to its phone.

If iOS ends the app in the background, it stops reconnecting until the app
is opened again. Beads pressed meanwhile are kept on the mala and offered
then.

To debug the link on an iPhone, run with:

```sh
flutter run --dart-define=MALA_BLE_DEBUG=true
```

The search then looks at every device nearby, not only those advertising the
mala service, and logs each one (`[MalaBLE] Seen <id> … name: …, services:
[…], mala: true|false`); the sheet still lists only malas. Connecting logs
the mala's services and characteristics, then every state it notifies. A
mala shown with `services: []` means its advertisement lost the service
UUID, and a normal build (which searches by that UUID) will not find it.

## Not in this app

- Groups, bookmarks, server sync and analytics: they need a WeBuddhist login.
- Mala battery level and vibration: the mala has no battery sensing or
  motor. Their strings and icons are ready (`mala_device_battery`,
  `mala_device_haptics`).
