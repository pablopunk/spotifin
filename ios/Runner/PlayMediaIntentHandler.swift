import Intents

/// Handles "Play blink 182 in Spotifin" from Siri's media domain.
///
/// Spotifin opens in the foreground with a user activity that carries the
/// play link, because the Flutter engine only plays reliably once the app
/// scene is running.
final class PlayMediaIntentHandler: NSObject, INPlayMediaIntentHandling {
  static let linkKey = "link"

  func resolveMediaItems(
    for intent: INPlayMediaIntent,
    with completion: @escaping ([INPlayMediaMediaItemResolutionResult]) -> Void
  ) {
    let link = Self.link(for: intent)
    let title = Self.trimmed(intent.mediaSearch?.mediaName)
      ?? Self.trimmed(intent.mediaSearch?.artistName)
    let item = INMediaItem(identifier: link, title: title, type: .music, artwork: nil)
    completion(INPlayMediaMediaItemResolutionResult.successes(with: [item]))
  }

  func handle(
    intent: INPlayMediaIntent,
    completion: @escaping (INPlayMediaIntentResponse) -> Void
  ) {
    let activity = NSUserActivity(activityType: NSStringFromClass(INPlayMediaIntent.self))
    activity.userInfo = [Self.linkKey: Self.resolvedLink(intent)]
    completion(INPlayMediaIntentResponse(code: .continueInApp, userActivity: activity))
  }

  static func resolvedLink(_ intent: INPlayMediaIntent) -> String {
    intent.mediaItems?.first?.identifier ?? link(for: intent)
  }

  static func link(for intent: INPlayMediaIntent) -> String {
    let search = intent.mediaSearch
    let query = trimmed(search?.mediaName) ?? trimmed(search?.albumName) ?? ""
    return PlayMusicLink.url(for: query, artist: trimmed(search?.artistName) ?? "")
  }

  static func trimmed(_ text: String?) -> String? {
    let value = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return value.isEmpty ? nil : value
  }

  /// The play link for an activity Siri handed over, or nil for other activities.
  static func playLink(for activity: NSUserActivity) -> String? {
    guard activity.activityType == NSStringFromClass(INPlayMediaIntent.self) else {
      return nil
    }
    if let link = activity.userInfo?[linkKey] as? String { return link }
    if let intent = activity.interaction?.intent as? INPlayMediaIntent {
      return resolvedLink(intent)
    }
    return PlayMusicLink.url(for: "")
  }
}
