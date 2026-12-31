# Drink catalog as a file, built for ~20.000 drinks

**Why:** the user researches drinks with another AI and wants to add many more
than today's 682 without the app getting slower (2026-12-31). They picked
approach B: the catalog becomes one data file in the app, plus the runtime
changes that keep search, Home and Quick-Add fast at that size.

## Goals

- Target size about 20.000 drinks with no noticeable slowdown in search,
  Home, Quick-Add or launch.
- New research is added by editing one JSON file in the format the research
  AI writes, sizes ("Gebinde") included.
- Nothing changes for the user: same drinks, same values, same screens.

Non-goals: paged category lists, a server catalog, Android (untouched; see
Android below). Anti-goal: a broken first launch (a bad file or a duplicate
name must never crash or empty the drink list).

## Approaches

- **A, runtime only:** stored search key, narrower queries, launch checks
  gated; catalog stays Swift code. Cheaper, but thousands of Swift literals
  slow the build and every catalog object stays in memory.
- **B, A plus a catalog file (picked):** the catalog moves to
  `drink_catalog.json`; research lands without conversion; Android can later
  read the same file. Costs a bigger change and typos are caught by the CI
  self-check instead of the compiler.
- Dropped: loading the catalog from Supabase (empty app offline on first
  launch).

## Design

**File.** `Alcoholtracker/drink_catalog.json`, app target only (synchronized
group, bundle root). Same shape as Android's asset, plus optional packages:

```json
{ "version": 8,
  "drinks": [ { "name": "Guinness Draught", "category": "beer",
                "volumeML": 440, "abv": 4.2, "calories": 167,
                "iconName": "mug.fill",
                "packages": [ { "label": "Dose", "ml": 440 },
                              { "label": "Flasche", "ml": 330 } ] } ] }
```

Generated once from today's Swift arrays and `packageSizes` by a one-off
script; the generated file must reproduce all 682 entries field by field
(checked before the Swift arrays are deleted). The empty, unused
`Alcoholtracker/drinks.json` is removed. The file's `version` replaces
`catalogVersion`.

**Model** (lightweight migration, inline defaults): `DrinkTemplate` gains
`searchKey: String = ""` (set in `init` from the name, same folding as today:
case, accents, ß/ss) and `packagesRaw: String = ""` (e.g. `Dose:440|Flasche:330`)
with a parsed `packages` accessor. `DrinkDatabase.packageSizes` and
`packageVolumes` go; callers read the template.

**Seeding.** Fast path: stored version equals the file's version and the
store is not empty (`fetchCount`) means return without decoding the file or
fetching templates. Otherwise decode (`Decodable` struct, not `@Model`, so no
catalog stays in memory), fetch existing once, insert missing names, update
icon and packages of non-custom entries, apply the v7 corrections (unchanged),
fill `searchKey` on every row that has none (custom drinks too). It runs on
the main actor in chunks with `Task.yield()` between them, so a first launch
with 20.000 inserts does not freeze the UI, and the app awaits it before the
community sync (no same-name race). Previews keep a synchronous call.

**Launch.** `CompatibilityCheckService` runs once per app build instead of on
every launch; community drinks are sanitized when inserted
(`BarcodeService.sanitized*`), which is what that check repaired later.
Backups fetch only custom templates. Unused `DrinkDatabase.search` and
`favourites` are deleted.

**Screens.**
- Home stops holding all templates: favourites fetch only the templates in
  the last 30 days' drinks; achievements fetch custom templates on demand.
- Quick-Add keeps its list of all templates (the category sections need it)
  but groups them once per opening instead of on every redraw; search
  compares stored keys (category keys computed once).
- Quick Mix queries only spirits, liqueurs and shots.
- Bottle mode, Schluck-Zähler and Onboarding search with the same stored keys.

**CI self-check.** `RuntimeSelfCheck` loads the bundled file and fails on:
count under 682, a duplicate name, an unknown category, ABV outside 0...80
(the sanitizer's cap, so it would silently clamp), volume outside 5...3000,
empty icon, a package under 100 ml, version under 8, a template whose
`searchKey` does not match its name. It also logs the time to search 20.000
synthetic keys, the first real number for the user's question.

## Android

Not touched. Its extractor (`android/tools/extract_drink_catalog.py`) parses
DrinkDatabase.swift and will find no entries after this change; its asset
stays at v6 until the user asks to update Android, when the extractor becomes
a copy of this file.

## Ceiling

Quick-Add still loads every template when it opens (estimated ~100-200 ms at
20.000). Beyond that, per-category fetching with an "Alle anzeigen" list is
the next step.

## Left to the builder

Chunk size, exact predicates, where the build-number gate is stored, the
synthetic search benchmark's shape.
