/// Jellyfin Cast receiver selection and server reachability checks.
///
/// The receiver fetches streams from the server itself (see
/// [JellyfinReceiverProtocol]), so the phone only picks the receiver app and
/// checks the server address is one a Chromecast can reach.
abstract final class JellyfinCastAdapter {
  /// Spotifin's own receiver (`cast_receiver/`, hosted on Vercel) speaks the
  /// same commands as Jellyfin's but plays direct streams from a native Cast
  /// queue, so it starts faster and preloads the next track.
  static const String spotifinReceiverAppId = '41043E83';

  /// Jellyfin's production Web Receiver, kept as a fallback.
  static const String jellyfinReceiverAppId = 'F007D354';

  static String receiverAppId({bool jellyfin = false}) =>
      jellyfin ? jellyfinReceiverAppId : spotifinReceiverAppId;

  /// Whether the server URL can plausibly be fetched by a Chromecast.
  ///
  /// Chromecasts resolve DNS via Google servers and require HTTPS with a
  /// valid certificate plus a LAN-routable host. Plain `http://`,
  /// `localhost`, and `.local`-style hosts fail on the receiver even though
  /// the phone itself can play them.
  static bool isServerReachableByCast(Uri serverUrl) {
    if (serverUrl.scheme != 'https') return false;
    final host = serverUrl.host.toLowerCase();
    if (host.isEmpty ||
        host == 'localhost' ||
        host.startsWith('127.') ||
        host == '[::1]') {
      return false;
    }
    return true;
  }

  /// User-visible reason when the server cannot be used for Cast, if any.
  static String? serverBlockerMessage(Uri serverUrl) {
    if (serverUrl.scheme != 'https') {
      return 'This Jellyfin server uses plain HTTP and cannot be reached '
          'by Chromecast. Use an HTTPS address to cast.';
    }
    final host = serverUrl.host.toLowerCase();
    if (host.isEmpty ||
        host == 'localhost' ||
        host.startsWith('127.') ||
        host == '[::1]') {
      return 'This Jellyfin server address is only reachable from this '
          'phone. Chromecast needs a server address reachable on your '
          'Wi-Fi network.';
    }
    return null;
  }
}
