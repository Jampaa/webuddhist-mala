import 'package:flutter/material.dart';
import 'package:webuddhist_mala/features/mala/presentation/widgets/mantra_marquee.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(String text, {bool reduceMotion = false, bool animate = true}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              child: MantraMarquee(
                text: text,
                style: const TextStyle(fontSize: 20),
                animate: animate,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const _long =
    'Om Mani Padme Hum Om Mani Padme Hum Om Mani Padme Hum Om Mani Padme Hum';

void main() {
  testWidgets('text that fits still scrolls', (tester) async {
    await tester.pumpWidget(_host('Om'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('text that overflows keeps scrolling', (tester) async {
    await tester.pumpWidget(_host(_long));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('reduced motion stops overflowing text from scrolling', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_long, reduceMotion: true));
    await tester.pump();

    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('play animation off holds the text still', (tester) async {
    await tester.pumpWidget(_host(_long, animate: false));
    await tester.pump();

    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('turning play animation back on resumes scrolling', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_long, animate: false));
    await tester.pump();
    await tester.pumpWidget(_host(_long));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  group('marqueeFirstX', () {
    const width = 200.0;
    const period = 150.0;
    const startX = width * marqueeStartFraction;

    test('starts at the start point', () {
      expect(marqueeFirstX(width: width, offset: 0, period: period), startX);
    });

    test('moves left from the start point while scrolling in', () {
      expect(
        marqueeFirstX(width: width, offset: 20, period: period),
        startX - 20,
      );
      expect(marqueeFirstX(width: width, offset: startX, period: period), 0);
    });

    test('wraps seamlessly after passing the left edge', () {
      expect(
        marqueeFirstX(width: width, offset: startX + 30, period: period),
        -30,
      );
      expect(
        marqueeFirstX(width: width, offset: startX + period, period: period),
        0,
      );
      expect(
        marqueeFirstX(
          width: width,
          offset: startX + period + 10,
          period: period,
        ),
        -10,
      );
    });
  });

  testWidgets('switching text restarts it from the start point', (
    tester,
  ) async {
    // The marquee in _host is 200 wide.
    const start = Offset(200 * marqueeStartFraction, 0);
    final marquee = find.descendant(
      of: find.byType(MantraMarquee),
      matching: find.byType(CustomPaint),
    );

    await tester.pumpWidget(_host(_long));
    expect(marquee, paints..paragraph(offset: start));

    // Small steps: the marquee caps each frame's step, so one long pump
    // would barely move it. ~1s at 40 px/s moves it about 40 px left.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      marquee,
      paints..paragraph(
        offset: isA<Offset>().having(
          (o) => o.dx,
          'dx',
          lessThan(start.dx - 20),
        ),
      ),
    );

    await tester.pumpWidget(_host('Om Ah Hum Om Ah Hum Om Ah Hum'));
    expect(marquee, paints..paragraph(offset: start));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('a mantra written over several lines scrolls as one line', (
    tester,
  ) async {
    await tester.pumpWidget(_host('Om Ah Hum', animate: false));
    final oneLine = tester.getSize(find.byType(MantraMarquee)).height;

    await tester.pumpWidget(
      _host('Namo ratna trayaya\nOm Ah Hum', animate: false),
    );
    expect(tester.getSize(find.byType(MantraMarquee)).height, oneLine);
  });
}
