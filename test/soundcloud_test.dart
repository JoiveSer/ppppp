import 'package:flutter_test/flutter_test.dart';
import 'package:kontur_player/soundcloud.dart';

void main() {
  test('accepts public tracks, playlists and official short URLs', () {
    expect(
      publicSoundCloudLink(
        ' https://www.soundcloud.com/forss/flickermood?utm_source=copy ',
      ),
      Uri.parse('https://soundcloud.com/forss/flickermood'),
    );
    expect(
      publicSoundCloudLink('https://soundcloud.com/forss/sets/example'),
      Uri.parse('https://soundcloud.com/forss/sets/example'),
    );
    expect(
      publicSoundCloudLink('https://on.soundcloud.com/shortcode'),
      Uri.parse('https://on.soundcloud.com/shortcode'),
    );
    for (final input in [
      'javascript:alert(1)',
      'https://soundcloud.com.evil.test/forss/track',
      'https://soundcloud.com@evil.test/forss/track',
      'https://evil.test@soundcloud.com/forss/track',
      'https://soundcloud.com:8443/forss/track',
      'https://soundcloud.com/forss',
      'https://soundcloud.com/forss/a%2Fb',
    ]) {
      expect(publicSoundCloudLink(input), isNull, reason: input);
    }
  });

  test('takes only a vetted SoundCloud player URL from oEmbed', () {
    final player = soundCloudWidgetFromEmbed(
      '<iframe width="100%" src="https://w.soundcloud.com/player/'
      '?url=https%3A%2F%2Fapi.soundcloud.com%2Ftracks%2F293&amp;auto_play=false"></iframe>',
    );
    expect(
      player.queryParameters['url'],
      'https://api.soundcloud.com/tracks/293',
    );
    expect(player.queryParameters['auto_play'], 'false');
    expect(
      () => soundCloudWidgetFromEmbed(
        '<iframe src="https://example.test/player/"></iframe>',
      ),
      throwsFormatException,
    );
  });
}
