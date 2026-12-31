# Drink catalog as a file Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move the 682-drink catalog into a bundled JSON file and make search, Home, Quick-Add and launch scale to ~20.000 drinks.

**Architecture:** `drink_catalog.json` is the single source; `DrinkDatabase` decodes it only when its version changed, inserting in chunks on the main actor. `DrinkTemplate` stores its search key and packages, so no screen recomputes them and no catalog stays in memory. Screens fetch only what they show.

**Tech Stack:** SwiftUI, SwiftData, Swift 5 mode with default MainActor isolation, iOS 18.

**Spec:** `docs/superpowers/specs/2026-12-31-drink-catalog-file-design.md`

## Global Constraints

- iOS only; `android/` untouched.
- No local compiler: verify with one batched `swift -frontend -parse <files>`; behaviour is proven by `RuntimeSelfCheck` checks, which run in the simulator in the build-ipa CI (any FAIL fails the build).
- SwiftData schema changes only as inline defaults (`var x: T = default`).
- No em-dashes, theme tokens only, German UI strings, keep each file's line endings.
- Catalog values must stay identical to v8 today (682 entries, same name/category/volume/abv/calories/icon, same packages).
- File version is 8 (the catalog content already shipped to main as v8 in Swift).

## Review Focus

1. Update from v6/v7 with custom drinks: custom rows have `searchKey == ""` and must still be found by search after the update (backfill in seed; Task 3 self-check).
2. Bundle file missing or undecodable: no crash, existing rows untouched, version not recorded so the next launch retries (Task 3 self-check on a bad file).
3. A custom drink with the same name as a catalog drink: neither duplicated nor overwritten (Task 3 self-check).
4. Seeding finishes before the community sync reads existing names (Task 3, awaited order in `AlcoholtrackerApp`).
5. Home favourites refresh right after a drink is logged, without reopening the app (Task 5).

---

### Task 1: Generate the catalog file

**Files:**
- Create: `Alcoholtracker/drink_catalog.json`
- Delete: `Alcoholtracker/drinks.json` (0 bytes, unused)
- Scratch only (not committed): `<scratchpad>/make_catalog.py`

**Interfaces:**
- Produces: JSON `{ "version": 8, "drinks": [ { "name", "category" (DrinkCategory raw value), "volumeML", "abv", "calories", "iconName", "packages"?: [ { "label": "Dose"|"Flasche", "ml" } ] } ] }`, entries in today's `defaults` order.

- [ ] **Step 1:** Write `make_catalog.py`: parse every `DrinkTemplate(...)` call of the `defaults` arrays (balanced parens, like `android/tools/extract_drink_catalog.py`) and the `packageSizes` literal; emit the JSON with `ensure_ascii=False`, NFC names, 1-space indent like the Android asset.
- [ ] **Step 2:** Verify in the same script: 682 entries, names unique after NFC, 29 entries with packages, and spot values `Guinness Draught` = beer/440/4.2/167 with packages `Dose 440, Flasche 330`, `Smirnoff Ice Original` abv 10.0, `Chartreuse Gelb` abv 43.0. Expected output: `ok 682 29`.
- [ ] **Step 3:** Commit `feat(ios): drink catalog as a JSON file (generated from DrinkDatabase)`.

### Task 2: Template stores search key and packages

**Files:**
- Modify: `Alcoholtracker/Models/DrinkTemplate.swift` (model + `DrinkCategory.bottleSizes` doc comment)
- Modify: `Alcoholtracker/Views/QuickAdd/QuickAddSheet.swift` (drop `static func searchKey`, use the model's)
- Modify: `Alcoholtracker/Views/QuickAdd/QuickMixSheet.swift`, `AmountInputSheet.swift`, `BottleModeSheet.swift`
- Modify: `Alcoholtracker/RuntimeSelfCheck.swift` (new section 7f)

**Interfaces:**
- Produces on `DrinkTemplate`: `var searchKey: String = ""`, `var packagesRaw: String = ""`, `static func searchKey(_ text: String) -> String` (fold case + diacritics with `Locale(identifier: "de_DE")`, then `ß` to `ss`), `static func packagesRaw(_ packages: [(label: String, ml: Double)]) -> String` (`"Dose:440|Flasche:330"`), `var packages: [(label: String, ml: Double)]` (parses, skips malformed parts), `var packageVolumes: [Double]`, `var matchKey: String` (`searchKey.isEmpty ? Self.searchKey(name) : searchKey`). `init` sets `searchKey`.

- [ ] **Step 1: Self-checks (7f)** in `RuntimeSelfCheck`:
  `checkInt("tpl_searchKeyFolds", DrinkTemplate.searchKey("Weißbier Jäger") == "weissbier jager" ? 1 : 0, 1)`;
  `checkInt("tpl_packagesRoundTrip", DrinkTemplate(name: "x", category: .beer, volume: 440, abv: 4, calories: 0).with { $0.packagesRaw = "Dose:440|Flasche:330" }.packageVolumes == [440, 330] ? 1 : 0, 1)` (write it with a local `let t`, no `with` helper);
  `checkInt("tpl_packagesMalformed", <template with packagesRaw "Dose:abc|:330|Flasche:500">.packageVolumes == [500] ? 1 : 0, 1)`;
  `checkInt("tpl_initSetsKey", DrinkTemplate(name: "Kölsch", ...).searchKey == "kolsch" ? 1 : 0, 1)`.
- [ ] **Step 2:** Implement the interfaces above.
- [ ] **Step 3:** Callers: `QuickAddSheet`/`QuickMixSheet` use `DrinkTemplate.searchKey` and `$0.matchKey`; `AmountInputSheet.presets(for:)` uses `template.packages`; `BottleModeSheet` passes `template.packageVolumes` as `extra`.
- [ ] **Step 4:** `swift -frontend -parse` on the touched files: no output.
- [ ] **Step 5:** Commit `feat(ios): templates store their search key and packages`.

### Task 3: Seed from the file

**Files:**
- Modify: `Alcoholtracker/Services/DrinkDatabase.swift` (delete all catalog arrays, `defaults`, `catalogVersion`, `packageSizes`, `packageVolumes`, `search`, `favourites`)
- Modify: `Alcoholtracker/AlcoholtrackerApp.swift` (`seedDrinkDatabase` becomes async, awaited before `syncCommunityDrinks`)
- Modify: `Alcoholtracker/RuntimeSelfCheck.swift` (section 7g)

**Interfaces:**
- Consumes: Task 1 file, Task 2 `searchKey`/`packagesRaw`.
- Produces in `DrinkDatabase`:
  `struct CatalogEntry: Decodable, Sendable { name, category: String, volumeML: Double, abv: Double, calories: Int, iconName: String, packages: [Package]? }` with `struct Package: Decodable, Sendable { label: String; ml: Double }`;
  `struct Catalog: Decodable, Sendable { version: Int; drinks: [CatalogEntry] }`;
  `static func loadCatalog(from url: URL? = Bundle.main.url(forResource: "drink_catalog", withExtension: "json")) -> Catalog?` (nil and a log line on a missing or bad file);
  `static func run(_ catalog: Catalog, in context: ModelContext)` (one synchronous pass, no gate, records nothing; used by the self-check);
  `static func seedIfNeeded(in context: ModelContext)` (gate + `run` + record; previews and `PersistenceController.preview`);
  `static func seed(in context: ModelContext) async` (gate + the same pass over 500-entry slices with `await Task.yield()` between them + record; the app);
  shared helpers: `static func needsSeed(in context: ModelContext) -> Bool`, `static func apply(_ entries: ArraySlice<CatalogEntry>, existing: inout [String: DrinkTemplate], in context: ModelContext)`, `static func finish(_ catalog: Catalog, in context: ModelContext)` (v7 corrections, search-key backfill, one save).
- Gate (decision): the file can only change with a new app build, so `needsSeed` is true when `UserDefaults` key `catalog.seededBuild` differs from `CFBundleVersion`, or `fetchCount` of templates is 0. No decode and no full fetch on the fast path. Record = write the current build to `catalog.seededBuild` after a successful pass; a failed decode records nothing. `PersistenceController`'s store reset removes `catalog.seededBuild` instead of `DrinkDatabaseVersion`.
- Per pass: fetch existing once (dictionary by name); insert names not present (exact String match); for non-custom existing rows set `iconName` and `packagesRaw` from the file; apply the v7 `corrected` map exactly as today (values from the file); set `searchKey` on every row where it is empty.

- [ ] **Step 1: Self-checks (7g)**, each on a fresh in-memory `ModelContainer(for: DrinkTemplate.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))`:
  - `catalog_fileLoads`: `loadCatalog()` non-nil, `version >= 8`, `drinks.count >= 682`.
  - `catalog_valid`: names unique (`Set` of `String`), every `DrinkCategory(rawValue:)` non-nil, abv in 0...80, volumeML in 5...3000, iconName non-empty, every package ml >= 100.
  - `catalog_seedInsertsAll`: after `run`, `fetchCount == drinks.count`.
  - `catalog_seedIdempotent`: a second `run` keeps the same count.
  - `catalog_customSameNameKept`: a custom "Guinness Draught" (500 ml) inserted first stays the only row of that name and keeps 500.
  - `catalog_backfillKey`: a row inserted with `searchKey = ""` has `"guinness draught"`-style key after seeding.
  - `catalog_badFileNoCrash`: `loadCatalog(from: <temp file with "{">)` is nil and seeding with it leaves a 1-row store at 1 row.
  - `catalog_guinness`: seeded Guinness has volume 440 and `packageVolumes == [440, 330]`.
  All of these call `run`, never the gated entry points, so the self-check never writes `catalog.seededBuild`.
- [ ] **Step 2:** Implement; delete the Swift catalog.
- [ ] **Step 3:** `AlcoholtrackerApp`: `.task` runs `await DrinkDatabase.seed(in: mainContext)` before `CompatibilityCheckService` and `syncCommunityDrinks`.
- [ ] **Step 4:** parse check; `grep -c "DrinkTemplate(name:" Alcoholtracker/Services/DrinkDatabase.swift` prints `0`.
- [ ] **Step 5:** Commit `feat(ios): seed the catalog from drink_catalog.json`.

### Task 4: Launch work stays flat

**Files:**
- Modify: `Alcoholtracker/AlcoholtrackerApp.swift` (gate + sanitized community insert)
- Modify: `Alcoholtracker/Services/HistorySyncService.swift` (`buildBackup`)

**Interfaces:**
- Produces: `CompatibilityCheckService.normalizeStoredData` called only when `Bundle.main.infoDictionary?["CFBundleVersion"]` differs from `UserDefaults` key `compat.lastBuild` (written after it ran).

- [ ] **Step 1:** Gate the call as above.
- [ ] **Step 2:** `syncCommunityDrinks` builds templates with `BarcodeService.sanitizedVolumeML`, `sanitizedABV`, `sanitizedCategory`.
- [ ] **Step 3:** `buildBackup` fetches `FetchDescriptor<DrinkTemplate>(predicate: #Predicate { $0.isCustom })`.
- [ ] **Step 4:** parse check; commit `perf(ios): launch work no longer scans the catalog`.

### Task 5: Screens fetch what they show

**Files:**
- Modify: `Alcoholtracker/Views/Home/HomeView.swift`
- Modify: `Alcoholtracker/Views/QuickAdd/QuickAddSheet.swift`, `QuickMixSheet.swift`, `BottleModeSheet.swift`, `Components/SipTemplatePicker.swift`
- Modify: `Alcoholtracker/Views/Onboarding/OnboardingView.swift`

**Interfaces:**
- Consumes: `matchKey`, `DrinkTemplate.searchKey`, `DrinkTemplate.favourites(from:drinks:limit:)`.

- [ ] **Step 1: Home.** Remove `@Query allTemplates`. Add `@State private var homeFavourites: [DrinkTemplate] = []`, refreshed in `.task(id: <ids and counts of monthDrinks' templateIDs>)` by fetching `#Predicate<DrinkTemplate> { ids.contains($0.id) }` and ranking with `favourites(from:drinks:limit: 4)`. Achievements get `context.fetch(... #Predicate { $0.isCustom })` inside their existing task.
- [ ] **Step 2: Quick-Add.** `@State private var groups: [DrinkCategory: [DrinkTemplate]]` filled from `allTemplates` in `.task` and `.onChange(of: allTemplates.count)`; search filters on `$0.matchKey`; category keys come from a `static let` dictionary built once from `DrinkCategory.allCases`.
- [ ] **Step 3: Quick Mix.** `@Query(filter: #Predicate<DrinkTemplate> { $0.categoryRaw == "spirits" || $0.categoryRaw == "liqueur" || $0.categoryRaw == "shot" }, sort: [SortDescriptor(\.usageCount, order: .reverse)])`; drop the in-memory category filter.
- [ ] **Step 4:** Bottle mode, Schluck-Zähler and Onboarding filters use `$0.matchKey.contains(DrinkTemplate.searchKey(query))`.
- [ ] **Step 5:** parse check; commit `perf(ios): screens fetch only the drinks they show`.

### Task 6: Measure, document, review

**Files:**
- Modify: `Alcoholtracker/RuntimeSelfCheck.swift` (7h), `FEATURES.md`, local `CLAUDE.md`

- [ ] **Step 1: Benchmark (7h).** Build 20.000 synthetic keys (`"marke \(i) pils"`), time 20 searches of `"marke 1999"` style queries with `ContinuousClock`, print `DIAG catalog_search20k_ms=<avg>` (logged, not asserted, like the existing DIAG lines).
- [ ] **Step 2:** FEATURES.md: catalog line names `drink_catalog.json`; CLAUDE.md: "built-in starter catalog is `Alcoholtracker/drink_catalog.json`, seeded by `DrinkDatabase.seed`; Android's extractor still reads the old Swift arrays".
- [ ] **Step 3:** One batched parse check over every touched Swift file, `git diff --check`, no `—` in added lines.
- [ ] **Step 4:** Commit, then overseer review of the whole branch; fix findings; ask the user before pushing.
