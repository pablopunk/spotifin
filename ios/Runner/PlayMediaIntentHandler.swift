import Intents

/// Handles "Play blink 182 in Spotifin" from Siri's media domain.
///
/// Siri resolves the spoken name into one media item, then Spotifin opens in
/// the foreground with a user activity that carries the query, because the
/// Flutter engine only plays reliably once the app scene is running.
final class PlayMediaIntentHandler: NSObject, INPlayMediaIntentHandling {
  static let queryKey = "query"

  func resolveMediaItems(
    for intent: INPlayMediaIntent,
    with completion: @escaping ([INPlayMediaMediaItemResolutionResult]) -> Void
  ) {
    let query = Self.spokenQuery(intent)
    let item = INMediaItem(
      identifier: query,
      title: query.isEmpty ? nil : query,
      type: .music,
      artwork: nil
    )
    completion(INPlayMediaMediaItemResolutionResult.successes(with: [item]))
  }

  func handle(
    intent: INPlayMediaIntent,
    completion: @escaping (INPlayMediaIntentResponse) -> Void
  ) {
    let activity = NSUserActivity(activityType: NSStringFromClass(INPlayMediaIntent.self))
    activity.userInfo = [Self.queryKey: Self.resolvedQuery(intent)]
    completion(INPlayMediaIntentResponse(code: .continueInApp, userActivity: activity))
  }

  static func resolvedQuery(_ intent: INPlayMediaIntent) -> String {
    intent.mediaItems?.first?.identifier ?? spokenQuery(intent)
  }

  static func spokenQuery(_ intent: INPlayMediaIntent) -> String {
    let search = intent.mediaSearch
    let candidates = [search?.mediaName, search?.artistName, search?.albumName]
    return candidates.lazy
      .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
      .first { !$0.isEmpty } ?? ""
  }

  /// The play link for an activity Siri handed over, or nil for other activities.
  static func playLink(for activity: NSUserActivity) -> String? {
    guard activity.activityType == NSStringFromClass(INPlayMediaIntent.self) else {
      return nil
    }
    if let query = activity.userInfo?[queryKey] as? String {
      return PlayMusicLink.url(for: query)
    }
    if let intent = activity.interaction?.intent as? INPlayMediaIntent {
      return PlayMusicLink.url(for: resolvedQuery(intent))
    }
    return PlayMusicLink.url(for: "")
  }
}
