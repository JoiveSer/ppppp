import 'package:flutter_test/flutter_test.dart';
import 'package:kontur_player/listening_clock.dart';

Duration ms(int value) => Duration(milliseconds: value);

void main() {
  test(
    'counts advancing audio and excludes seeks, stalls and track switches',
    () {
      final clock = ListeningClock();
      expect(clock.sample('a', ms(1000), ms(0)), Duration.zero);
      expect(clock.sample('a', ms(1200), ms(200)), ms(200));
      expect(clock.sample('a', ms(6000), ms(400)), Duration.zero);
      expect(clock.sample('a', ms(6000), ms(600)), Duration.zero);
      expect(clock.sample('a', ms(900), ms(800)), Duration.zero);
      expect(clock.sample('a', ms(1100), ms(1000)), ms(200));
      expect(clock.sample('b', ms(1300), ms(1200)), Duration.zero);
      expect(clock.sample('b', ms(4000), ms(3900)), Duration.zero);
      clock.reset();
      expect(clock.sample('b', ms(4200), ms(4100)), Duration.zero);
    },
  );
}
