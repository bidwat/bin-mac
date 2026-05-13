import Foundation

// MARK: - Enums

enum ItemType: String, Codable, CaseIterable, Hashable {
    case idea      = "IDEA"
    case task      = "TASK"
    case person    = "PERSON"
    case reminder  = "REMINDER"
    case event     = "EVENT"
    case reference = "REFERENCE"
    case note      = "NOTE"

    var label: String { rawValue }

    // Maps backend lowercase to display case
    init?(apiValue: String) {
        self.init(rawValue: apiValue.uppercased())
    }
}

enum Actionability: String, Codable, Hashable {
    case now        = "NOW"
    case soon       = "SOON"
    case eventually = "EVENTUALLY"
    case never      = "NEVER"
}

// MARK: - Models

struct ImageAttachment: Identifiable, Hashable {
    let id: UUID
    let url: URL?
    let label: String
    let aspect: String  // "portrait" | "landscape" | "square"
    let paletteIndex: Int  // for placeholder color generation
}

struct BinItem: Identifiable, Hashable {
    let id: UUID
    var rawText: String
    var cleanedText: String?
    var type: ItemType
    var actionability: Actionability
    var entities: [String]
    var createdAt: Date
    var images: [ImageAttachment]
    var isProcessing: Bool
    var resurfacingScore: Double
    var reminderDate: Date?

    var displayText: String { cleanedText ?? rawText }

    var ageText: String {
        let diff = Date().timeIntervalSince(createdAt)
        switch diff {
        case ..<60:       return "just now"
        case ..<3600:     return "\(Int(diff / 60))m"
        case ..<86400:    return "\(Int(diff / 3600))h"
        case ..<172800:   return "1d"
        default:          return "\(Int(diff / 86400))d"
        }
    }

    var hasImages: Bool { !images.isEmpty }
}

// MARK: - Collection

struct BinCollection: Identifiable, Hashable {
    let id: String
    let label: String
    let count: Int
    let type: ItemType
    let subCollections: [String]
}

// MARK: - Digest

struct DigestItem: Identifiable, Hashable {
    let id: UUID
    let type: ItemType
    let actionability: Actionability
    let cleanedText: String
    let reason: String
    let score: Double
    var itemId: UUID?
}

// MARK: - Digest Question

struct DigestQuestion: Identifiable {
    let id: UUID
    let itemRef: BinItem
    let question: String
    let options: [String]
}

// MARK: - Memory

struct MemoryEntry: Identifiable {
    let id: UUID
    var statement: String
    var confidence: Double
    let source: String   // "onboarding" | "inferred"
    let age: String
}

// MARK: - Onboarding

struct OnboardingQuestion {
    enum Kind {
        case options([String])
        case text(placeholder: String)
    }
    let question: String
    let kind: Kind
}

let onboardingQuestions: [OnboardingQuestion] = [
    .init(question: "What's one area of your life you feel most disorganized in?",
          kind: .options(["Work & projects", "Ideas & creativity", "People & relationships", "Personal life", "All of the above"])),
    .init(question: "How do you usually think about things?",
          kind: .options(["Big picture — themes and concepts", "Day-to-day — tasks and details", "Both, depending on the day"])),
    .init(question: "Where do ideas go when you have them?",
          kind: .options(["I forget them honestly", "Phone notes app", "Notebooks I never reread", "Scattered across everything"])),
    .init(question: "Is there something you've been meaning to do but keep forgetting?",
          kind: .text(placeholder: "Type anything — or skip")),
    .init(question: "What would make Bin most useful for you?",
          kind: .options(["Never losing an idea again", "Being reminded at exactly the right time", "Seeing patterns in how I think", "All three"])),
]

// MARK: - Sample Data

enum SampleData {
    static let items: [BinItem] = [
        BinItem(id: UUID(), rawText: "ok what if bin had a mode where it just listens passively",
                cleanedText: "Passive listening mode — ambient recording during meetings, extracting commitments automatically without deliberate capture.",
                type: .idea, actionability: .soon, entities: ["passive listening", "meetings"],
                createdAt: Date().addingTimeInterval(-120), images: [], isProcessing: false, resurfacingScore: 0.84),
        BinItem(id: UUID(), rawText: "email trevor about the figma file",
                cleanedText: "Email Trevor about the Figma file he was supposed to send last week.",
                type: .task, actionability: .now, entities: ["Trevor", "Figma"],
                createdAt: Date().addingTimeInterval(-2460), images: [], isProcessing: false, resurfacingScore: 0.91),
        BinItem(id: UUID(), rawText: "met julia at the design conf",
                cleanedText: "Julia — met at design conference. Works on accessibility tools for Android. Worth staying in touch.",
                type: .person, actionability: .eventually, entities: ["Julia", "Android"],
                createdAt: Date().addingTimeInterval(-10800),
                images: [
                    ImageAttachment(id: UUID(), url: nil, label: "conference badge", aspect: "portrait", paletteIndex: 0),
                    ImageAttachment(id: UUID(), url: nil, label: "her app screenshot", aspect: "portrait", paletteIndex: 1),
                ],
                isProcessing: false, resurfacingScore: 0.76),
        BinItem(id: UUID(), rawText: "half-life metaphor for memory",
                cleanedText: "The half-life decay model mirrors actual neurological memory — neural pathways decay with disuse. Bin's architecture is biologically grounded.",
                type: .note, actionability: .never, entities: ["memory", "neuroscience"],
                createdAt: Date().addingTimeInterval(-86400),
                images: [
                    ImageAttachment(id: UUID(), url: nil, label: "diagram from book", aspect: "landscape", paletteIndex: 2),
                    ImageAttachment(id: UUID(), url: nil, label: "research paper cover", aspect: "portrait", paletteIndex: 3),
                    ImageAttachment(id: UUID(), url: nil, label: "whiteboard", aspect: "landscape", paletteIndex: 1),
                ],
                isProcessing: false, resurfacingScore: 0.62),
        BinItem(id: UUID(), rawText: "renew the figma seat before the 28th",
                cleanedText: "Renew Figma team seat before April 28th.",
                type: .reminder, actionability: .now, entities: ["Figma", "Apr 28"],
                createdAt: Date().addingTimeInterval(-86400), images: [], isProcessing: false, resurfacingScore: 0.95,
                reminderDate: Calendar.current.date(from: DateComponents(year: 2026, month: 4, day: 28))),
        BinItem(id: UUID(), rawText: "bin widget on lock screen",
                cleanedText: "Lock screen widget: one resurfaced item per day — 'your thought of the day.' Personal, ambient, no action required.",
                type: .idea, actionability: .eventually, entities: ["widget", "lock screen"],
                createdAt: Date().addingTimeInterval(-172800),
                images: [ImageAttachment(id: UUID(), url: nil, label: "iOS widget mockup", aspect: "square", paletteIndex: 4)],
                isProcessing: false, resurfacingScore: 0.58),
        BinItem(id: UUID(), rawText: "https://www.inkandswitch.com/local-first/",
                cleanedText: "Local-First Software — Ink & Switch. Strong framing for why data ownership matters. Read before deciding on Supabase offline strategy.",
                type: .reference, actionability: .soon, entities: ["Ink & Switch", "Supabase"],
                createdAt: Date().addingTimeInterval(-259200), images: [], isProcessing: false, resurfacingScore: 0.71),
        BinItem(id: UUID(), rawText: "what if there was a bin for teams",
                cleanedText: "Bin for Teams — shared capture layer. AI organises by project and person. Zero-maintenance async brainstorming.",
                type: .idea, actionability: .soon, entities: ["teams", "collaboration"],
                createdAt: Date().addingTimeInterval(-345600), images: [], isProcessing: false, resurfacingScore: 0.67),
        BinItem(id: UUID(), rawText: "write the onboarding copy",
                cleanedText: "Write onboarding copy for Bin's interview screens.",
                type: .task, actionability: .now, entities: ["onboarding", "copy"],
                createdAt: Date().addingTimeInterval(-432000), images: [], isProcessing: false, resurfacingScore: 0.78),
    ]

    static let collections: [BinCollection] = [
        .init(id: "c1", label: "Bin App Project", count: 14, type: .idea, subCollections: ["Resurfacing Engine", "Capture UX", "Technical Architecture"]),
        .init(id: "c2", label: "People to Contact", count: 7, type: .person, subCollections: ["Conference Meets", "Warm Intros"]),
        .init(id: "c3", label: "Health & Fitness", count: 5, type: .note, subCollections: ["Morning Routine"]),
        .init(id: "c4", label: "Design Research", count: 9, type: .reference, subCollections: ["Accessibility", "Visual Systems", "Competitive"]),
        .init(id: "c5", label: "Product Ideas", count: 11, type: .idea, subCollections: ["Widgets", "Integrations", "Team Features"]),
    ]

    static let digestItems: [DigestItem] = [
        .init(id: UUID(), type: .idea, actionability: .soon,
              cleanedText: "Passive listening mode — ambient meeting recording.",
              reason: "Added 12 days ago, not revisited since.", score: 0.91, itemId: nil),
        .init(id: UUID(), type: .person, actionability: .eventually,
              cleanedText: "Julia from the design conference — accessibility tools.",
              reason: "You've added 3 notes mentioning accessibility this week.", score: 0.84, itemId: nil),
        .init(id: UUID(), type: .task, actionability: .now,
              cleanedText: "Write the onboarding copy for Bin's interview screens.",
              reason: "Marked NOW, no activity in 6 days.", score: 0.78, itemId: nil),
    ]

    static let memoryEntries: [MemoryEntry] = [
        .init(id: UUID(), statement: "Working on an app called Bin — capture and resurfacing tool", confidence: 0.97, source: "onboarding", age: "today"),
        .init(id: UUID(), statement: "Big picture thinker, less focused on day-to-day detail", confidence: 0.91, source: "onboarding", age: "today"),
        .init(id: UUID(), statement: "Frequently loses ideas because they don't trust the capture system", confidence: 0.88, source: "inferred", age: "today"),
        .init(id: UUID(), statement: "Interested in building for other 'disorganized' people", confidence: 0.85, source: "inferred", age: "2 days ago"),
        .init(id: UUID(), statement: "Often forgets to follow up with people after meeting them", confidence: 0.79, source: "inferred", age: "3 days ago"),
        .init(id: UUID(), statement: "Active in design and product community", confidence: 0.74, source: "inferred", age: "1 week ago"),
        .init(id: UUID(), statement: "Has fitness goals that fall by the wayside", confidence: 0.52, source: "inferred", age: "2 weeks ago"),
    ]
}
