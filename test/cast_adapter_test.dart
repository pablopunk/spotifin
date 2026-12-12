import 'package:flutter_test/flutter_test.dart';
import 'package:spotifin/services/cast/jellyfin_cast_adapter.dart';

void main() {
  test('defaults to the Spotifin receiver with Jellyfin as fallback', () {
    expect(JellyfinCastAdapter.receiverAppId(), '41043E83');
    expect(JellyfinCastAdapter.receiverAppId(jellyfin: true), 'F007D354');
  });

  test('rejects plain-http and local servers for Cast', () {
    expect(
      JellyfinCastAdapter.isServerReachableByCast(
        Uri.parse('https://music.example.com/jellyfin'),
      ),
      isTrue,
    );
    expect(
      JellyfinCastAdapter.isServerReachableByCast(
        Uri.parse('http://192.168.1.10:8096'),
      ),
      isFalse,
    );
    expect(
      JellyfinCastAdapter.isServerReachableByCast(
        Uri.parse('https://localhost:8096'),
      ),
      isFalse,
    );
    expect(
      JellyfinCastAdapter.serverBlockerMessage(
        Uri.parse('http://192.168.1.10:8096'),
      ),
      contains('plain HTTP'),
    );
  });
}
