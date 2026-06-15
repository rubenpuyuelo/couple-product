import 'package:flutter_test/flutter_test.dart';
import 'package:couple_product/features/music/domain/entities/lastfm_settings.dart';

void main() {
  test('project bootstrapped', () {
    expect(1 + 1, 2);
  });

  test('lastfm settings trim stored usernames', () {
    const settings = LastFmSettings(
      listeningUsername: ' alex_music ',
      selfUsername: ' sam_music ',
    );

    expect(
      settings.normalized(),
      const LastFmSettings(
        listeningUsername: 'alex_music',
        selfUsername: 'sam_music',
      ),
    );
  });
}
