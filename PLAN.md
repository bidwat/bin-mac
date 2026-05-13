# Bin — Development Plan & Checklist

> **Living document** — update this file as tasks complete. Claude Code maintains this automatically.
> Last updated: 2026-05-12

---

## Part A — Backend

### A1 — Local Dev Setup ✅
- [x] `apps/web/.env` created with Supabase + OpenAI + Cron secrets
- [x] `pnpm install` — dependencies installed, `onlyBuiltDependencies` set to silence approval prompt
- [x] `pnpm dev` running — Next.js server on http://localhost:3000 (node PID confirmed)
- [x] `combined_migrations.sql` created at project root for easy SQL editor paste

### A2 — Deployment (Vercel) ✅
- [x] `vercel.json` at monorepo root with custom build command + 2 daily crons
- [x] Vercel CLI installed (`~/.local/bin/vercel 53.4.0`)
- [x] Deployed to production: **https://bin-backend-six.vercel.app**
- [x] All env vars added via Vercel API (Supabase, OpenAI, cron secrets, Sentry)
- [x] `BIN_API_BASE_URL` (Release) in `Bin.xcodeproj` set to `https://bin-backend-six.vercel.app`

### A3 — Backend Gap: GET /api/clusters ✅
- [x] `apps/web/src/app/api/clusters/route.ts` created

### A4 — Supabase Migrations ✅
- [x] Supabase CLI installed (`brew install supabase/tap/supabase`, v2.98.2)
- [x] Project linked: `supabase link --project-ref vuzbsxaackfwxwbafwlx`
- [x] All 14 migrations applied (`supabase db push` — 001–011 already existed, 012–014 newly applied)

---

## Part B — iOS Frontend

### Step 1 — Auth ✅
- [x] `Config.swift` — supabaseURL + supabaseAnonKey
- [x] `Info.plist` (project root) — mic, reminders, photo permissions; ATS local networking; config keys
- [x] `project.pbxproj` — INFOPLIST_FILE, CODE_SIGN_ENTITLEMENTS, Supabase build settings
- [x] `Bin/Bin.entitlements` — `com.apple.developer.applesignin: [Default]` wired to both Debug + Release
- [x] `Services/AuthService.swift` — email/password + Apple Sign-In + Keychain
- [x] `Views/AuthView.swift` — dark Bin-styled sign-in UI
- [x] `BinApp.swift` — AuthService injected as environment
- [x] `ContentView.swift` — 3-gate: AuthView → OnboardingView → MainTabView
- [x] `Services/APIService.swift` — @MainActor, all endpoints, reads AuthService token

### Step 2 — Real API: Feed + Capture ✅
- [x] `AppState.swift` — `loadFeed()` / `loadFeedThrows()`, `addTextItem()`, `addVoiceItem()`, `addImageItem()`
- [x] `Views/FeedView.swift` — AVAudioRecorder (.m4a), PhotosPicker for image capture

### Step 3 — Image Display ✅
- [x] `Views/Components.swift` — `ItemImage`: AsyncImage when URL present, PlaceholderImage fallback

### Step 4 — Wire Read Endpoints ✅
- [x] `AppState.swift` — `loadCollections()`, `loadDigest()`, `loadMemory()`
- [x] `Views/FeedView.swift` SearchSheet — real `APIService.search()`, debounced 300ms
- [x] `OnboardingView.swift` — `submitOnboardingAnswer(questionIndex:answer:)`

### Step 5 — UI Behavior Gaps ✅
- [x] `DetailView` DONE/ARCHIVE → real API + remove from feed + pop
- [x] `DetailView` REMIND LATER → EventKit `EKReminder` (uses `reminderDate` or tomorrow 9am)
- [x] `DigestView` DONE/LATER/DISMISS → differentiated API calls; question answers wired
- [x] `FeedView` ReminderSheet "Yes/Always" → EventKit reminder creation
- [x] `MemoryView` delete → `confirmationDialog` before API call
- [x] `CollectionsView` VIEW ALL → sets `appState.collectionFilter`, switches to feed tab

### Step 6 — Polish ✅
- [x] Dynamic resurfacing time in DetailView (derived from score: tomorrow / 2-3d / 1w / 2w / 1mo / 2mo)
- [x] Feed empty state ("Nothing in Bin yet." / "No task items.")
- [x] Feed error banner (shown on refresh failure, dismissable)
- [x] Collections empty state ("Collections are building…")
- [x] Load-more pagination (cursor-based, trigger at bottom of scroll)
- [ ] Bundle Cormorant Garamond, DM Sans, IBM Plex Mono fonts ← **manual** (download from Google Fonts, drag into Xcode target)

---

## Remaining Manual Steps (only things requiring browser/GUI)

| # | Action | Command / Where |
|---|--------|-----------------|
| ~~1~~ | ~~Apply DB migrations~~ | ✅ Done |
| ~~2~~ | ~~Deploy to Vercel~~ | ✅ https://bin-backend-six.vercel.app |
| ~~3~~ | ~~Add Vercel env vars~~ | ✅ Done via API |
| ~~4~~ | ~~Update Release API URL~~ | ✅ Set to https://bin-backend-six.vercel.app |
| 5 | Bundle custom fonts | Download Cormorant Garamond, DM Sans, IBM Plex Mono from fonts.google.com; drag `.ttf` files into Xcode Bin target; add to `Info.plist` `UIAppFonts` array |
