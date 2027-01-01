import AppIntents

@available(iOS 16.0, *)
struct PlayLibraryIntent: AppIntent {
  static var title: LocalizedStringResource = "Shuffle Library"
  static var description = IntentDescription(
    "Shuffles the full Spotifin library, including the first song."
  )
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    DeepLinkStore.push("spotifin://play-library-shuffle")
    return .result()
  }
}

@available(iOS 16.0, *)
struct PlayLibraryInOrderIntent: AppIntent {
  static var title: LocalizedStringResource = "Play Library in Order"
  static var description = IntentDescription(
    "Plays the full Spotifin library in date-added order, newest first."
  )
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    DeepLinkStore.push("spotifin://play-library-in-order")
    return .result()
  }
}

@available(iOS 16.0, *)
struct PlayMusicIntent: AppIntent {
  static var title: LocalizedStringResource = "Play Music"
  static var description = IntentDescription(
    "Plays a playlist, artist, album or song from your Spotifin library."
  )
  static var openAppWhenRun: Bool = true

  @Parameter(
    title: "Music",
    requestValueDialog: IntentDialog("What do you want to play?")
  )
  var query: String

  static var parameterSummary: some ParameterSummary {
    Summary("Play \(\.$query)")
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    DeepLinkStore.push(PlayMusicLink.url(for: query))
    return .result()
  }
}

enum PlayMusicLink {
  static func url(for query: String, artist: String = "") -> String {
    var components = URLComponents()
    components.scheme = "spotifin"
    components.host = "play"
    components.queryItems = [URLQueryItem(name: "q", value: query)]
    if !artist.isEmpty {
      components.queryItems?.append(URLQueryItem(name: "artist", value: artist))
    }
    return components.string ?? "spotifin://play?q="
  }
}

@available(iOS 16.0, *)
struct SpotifinShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: PlayLibraryIntent(),
      phrases: [
        "Shuffle my library in \(.applicationName)",
        "Play my library shuffled in \(.applicationName)",
      ],
      shortTitle: "Shuffle Library",
      systemImageName: "shuffle"
    )
    AppShortcut(
      intent: PlayLibraryInOrderIntent(),
      phrases: [
        "Play my library in order in \(.applicationName)",
        "Play library in order in \(.applicationName)",
      ],
      shortTitle: "Play in Order",
      systemImageName: "list.number"
    )
    AppShortcut(
      intent: PlayMusicIntent(),
      phrases: [
        "Play music in \(.applicationName)",
        "Play something in \(.applicationName)",
        "Play on \(.applicationName)",
      ],
      shortTitle: "Play Music",
      systemImageName: "play.fill"
    )
  }
}
