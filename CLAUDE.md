# Bin — iOS App

## Development Plan

See **`PLAN.md`** in the repo root for the full living checklist of completed and remaining work. Update it as tasks complete.

Current status (2026-05-12):
- ✅ All UI screens built (SwiftUI, Bin design language)
- ✅ Auth: Apple Sign-In + email/password → Supabase → Keychain; entitlements wired
- ✅ Real API wiring: feed, capture (text/voice/image), search, memory, collections, digest
- ✅ Step 5 (UI behavior gaps): DetailView actions, EventKit reminders, DigestView endpoints, MemoryView confirm
- ✅ Step 6 (polish): dynamic resurfacing time, empty/error states, load-more pagination
- ✅ Backend: pnpm installed, dev server running on :3000, Vercel CLI ready, migration script ready
- ⏳ Remaining manual: Supabase migrations (run_migrations.sh), Vercel deploy + env vars, font bundling

---

## What This Is

Bin is a capture-everything app for disorganized people. The core promise: throw anything in (voice, text, image, URL), never organize it, and AI surfaces it back at the right time. See `backend/bin-backend-migration/bin-product-document.md` for the full product spec.

This Xcode project is the **native iOS app**. The backend (Next.js + Supabase + OpenAI) lives at `backend/bin-backend-migration/` and is being deployed to Vercel (replacing Railway). The iOS app is a client that consumes the backend API.

---

## Repo Layout

```
Bin/                           ← Xcode project root (this repo)
  Bin/                         ← Swift source target
    BinApp.swift               ← App entry point (currently blank template — replace)
    ContentView.swift          ← Placeholder — replace entirely
    Item.swift                 ← Placeholder SwiftData model — delete, replace with API models
  Bin.xcodeproj/
  BinTests/
  BinUITests/
  backend/
    bin-backend-migration/     ← Full Next.js monorepo (reference only, not built here)
      bin-product-document.md  ← Product truth — read before building any feature
      docs/migration/
        ios-native-bridge.md   ← iOS integration decisions (auth, push, widgets, deep links)
        backend-map.md         ← All API routes and package ownership
        repository-scope.md    ← What to carry forward vs leave behind
      apps/web/src/app/api/    ← Live backend routes
      packages/ai/src/prompts/ ← AI prompt source of truth
      packages/supabase/       ← DB types and migrations
```

---

## iOS Architecture Decisions

**Stack**: SwiftUI + async/await + `URLSession`. No third-party networking library unless justified.

**State**: `@Observable` (iOS 17+) with `@Environment` for app-wide state. No third-party state manager.

**Auth**: Supabase Auth. Store session in Keychain via `KeychainSwift` or native `SecItem`. Send `Authorization: Bearer <access-token>` on every API call. See `ios-native-bridge.md` for the auth contract.

**Persistence**: No SwiftData for app data — items live on the backend. SwiftData is removed. Use `UserDefaults` only for lightweight settings (onboarding complete flag, auto-reminder preference, etc.).

**Push**: Apple Push Notification service (APNs) directly — not Expo push. Register device token and send to the backend device token endpoint once that endpoint is added.

**Calendar/Reminders**: EventKit directly. Request permission, create entries locally, store local mapping of Bin item ID → native event/reminder ID.

**Widgets**: WidgetKit extension. Share auth via App Group. Read from `GET /api/widgets/items`. Tap deep-links to `bin://item/<id>`.

**Deep links**: URL scheme `bin://` — `bin://capture`, `bin://digest`, `bin://item/<id>`, `bin://collection/<id>`.

---

## Backend API Contract

Base URL is configured via an environment variable/secret — never hardcode.

All requests authenticated with:
```
Authorization: Bearer <supabase-access-token>
```

### Key Capture Endpoints
| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/items` | Create item from text |
| POST | `/api/items/voice` | Upload audio (multipart) |
| POST | `/api/items/image` | Upload image (multipart) |
| POST | `/api/items/url` | Capture URL/share |

### Key Read Endpoints
| Method | Path | Purpose |
|--------|------|---------|
| GET | `/api/items` | Feed (paginated, supports type filter) |
| GET | `/api/items/[id]` | Item detail |
| POST | `/api/search` | Semantic + keyword search |
| GET | `/api/digest/latest` | Current day's digest |
| GET | `/api/memory` | User memory profile |
| GET | `/api/questions/pending` | Clarifying questions queue |

See `backend/bin-backend-migration/docs/migration/backend-map.md` for the full route list.

---

## Screen Inventory

Build these screens in order:

1. **Onboarding / Auth** — Apple Sign-In + Google Sign-In via Supabase Auth
2. **Onboarding Interview** — 5-7 conversational questions, one per screen (`POST /api/onboarding/answer`)
3. **Feed** — single-page reverse-chronological list + filter chips (All, Ideas, Tasks, People, Reminders, Events, References)
4. **Capture Bar** — large mic button + text field pinned to bottom; optimistic local card while backend processes
5. **Item Detail** — clean text, type badge, entity chips, raw toggle, action buttons
6. **Search** — expands inline above feed, debounced 300ms, hybrid semantic + keyword
7. **Collections** — horizontal scroll row of AI-generated clusters, tap to filter feed
8. **Digest** — full-screen daily digest with surfaced items, summary paragraph, clarifying question cards
9. **Memory** — "What Bin knows about me" list with confidence bars, delete option
10. **Settings** — timezone, auto-reminder toggle, auto-event toggle, notification preferences
11. **Widget Extension** — WidgetKit capture widget (text + mic)

---

## Item Data Model

```swift
struct BinItem: Identifiable, Decodable {
    let id: UUID
    let rawText: String
    let cleanedText: String?
    let source: ItemSource         // text, voice, image, url, widget
    let type: ItemType?            // task, reminder, idea, person, event, reference, note
    let actionability: Actionability? // now, soon, eventually, never
    let entities: ItemEntities?
    let resurfacingScore: Double
    let processed: Bool
    let createdAt: Date
    let lastSurfacedAt: Date?
    let clusterIds: [UUID]
}

enum ItemType: String, Decodable {
    case task, reminder, idea, person, event, reference, note
}

enum Actionability: String, Decodable {
    case now, soon, eventually, never
}
```

---

## Design System

UI was designed in Claude Design. The visual language: dark-mode-first, high contrast, minimal chrome. The feed is the entire app — no tabs, no nav hierarchy. The capture bar is the hero element. Refer to Claude Design exports for exact colors, typography, and component specs.

**Type badge colors** (map to SwiftUI `Color`):
- `task` — blue
- `reminder` — orange  
- `idea` — purple
- `person` — teal
- `event` — red
- `reference` — gray
- `note` — secondary label

---

## Development Rules

- **No SwiftData** for Bin content — items are server-side. The existing `Item.swift` SwiftData model is a placeholder; delete it.
- **Optimistic UI** — capture bar inserts a local pending card immediately; replace on API response or show error.
- **Never hardcode API base URL** — use `Bundle.main.infoDictionary` or a `Config.swift` that reads from `.xcconfig`.
- **No force unwrap** in production code. Guard and handle errors explicitly.
- **Minimum deployment target**: iOS 17 (required for `@Observable`).
- Tests live in `BinTests/`. UI tests in `BinUITests/`. Write at least unit tests for networking layer and data model decoding.
- Before pushing: `xcodebuild test -scheme Bin -destination 'platform=iOS Simulator,name=iPhone 16'`.

---

## Phase Roadmap (iOS)

| Phase | Goal |
|-------|------|
| 1 | Auth + Feed + Capture (text + voice) — app feels real |
| 2 | AI-processed item display (type badge, entities, raw toggle) + filter chips |
| 3 | Search + Collections |
| 4 | Push notifications (APNs) + EventKit reminders/calendar + Digest screen + Widget |
| 5 | Resurfacing engine integration + Clarifying questions UI + Memory screen + Onboarding interview |

Phase 4 is the minimum shippable product. Phase 5 completes v1.

---

## Backend Is Not Built Here

Do not run `pnpm install` or touch backend code during iOS development. The backend is deployed on Railway and Supabase. If you need to inspect a route or schema, read the source in `backend/bin-backend-migration/` — do not modify it unless explicitly asked.
