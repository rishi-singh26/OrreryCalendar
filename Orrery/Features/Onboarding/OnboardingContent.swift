//
//  OnboardingContent.swift
//  Orrery
//
//  The cards on the Welcome and What's New sheets.
//
//  For a release with something to announce, add an entry to `releases` with its version
//  number. A release without one shows the previous entry's cards.
//

struct OnboardingCard: Identifiable, Equatable {
    var id: String { title }
    let symbol: String
    let title: String
    let subtitle: String
}

struct OnboardingRelease {
    let version: String
    let cards: [OnboardingCard]
}

enum OnboardingContent {
    /// Has to stay true to the privacy policy.
    private static let noDataCollection = OnboardingCard(
        symbol: "hand.raised",
        title: "No Data Collection",
        subtitle: "No accounts, ads or tracking. Orrery doesn't collect your data."
    )

    static let welcome: [OnboardingCard] = [
        OnboardingCard(
            symbol: "calendar",
            title: "Travel Through Time",
            subtitle: "Scrub the timeline or pick any date, past or future."
        ),
        noDataCollection,
        OnboardingCard(
            symbol: "globe",
            title: "Explore the Planets",
            subtitle: "See where each planet stood, and turn it around in 3D."
        ),
        OnboardingCard(
            symbol: "moon.stars",
            title: "Follow the Moon",
            subtitle: "The Moon's phase for any date you choose."
        ),
        OnboardingCard(
            symbol: "bookmark",
            title: "Save and Share",
            subtitle: "Bookmark dates that matter and share them as cards."
        )
    ]

    static var releases: [OnboardingRelease] {
        var cards = [
            OnboardingCard(
                symbol: "square.and.arrow.up",
                title: "Planet Share Cards",
                subtitle: "Share any planet as a card, with its details for the date."
            ),
            noDataCollection
        ]
        if DeviceType.isIphone {
            cards.append(OnboardingCard(
                symbol: "moon.stars",
                title: "Moon Details",
                subtitle: "Tap the Moon to see more about it."
            ))
        } else {
            cards.append(OnboardingCard(
                symbol: "rectangle.3.group",
                title: "A New Layout",
                subtitle: "The chart, timeline and details, arranged for the bigger screen."
            ))
        }
        return [OnboardingRelease(version: "2026.1", cards: cards)]
    }

    /// What's New shows the newest release that isn't above `version`.
    static func cards(
        for kind: OnboardingKind,
        version: String?,
        releases: [OnboardingRelease] = OnboardingContent.releases
    ) -> [OnboardingCard] {
        guard kind == .whatsNew, let current = version.flatMap(AppVersion.init) else { return welcome }
        let newest = releases
            .compactMap { release in AppVersion(release.version).map { (version: $0, cards: release.cards) } }
            .filter { $0.version <= current }
            .max { $0.version < $1.version }
        return newest?.cards ?? welcome
    }
}
