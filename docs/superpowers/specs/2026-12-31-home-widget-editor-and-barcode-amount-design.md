# Home: one widget editor; barcode scan asks the amount

**Why:** the user named "Widgets anpassen" as broken in many ways and wants it
fixed (2026-12-31); picked the barcode amount fix and the lookup indicator
from the "Drink hinzufügen" list. Favourites stay as they are; the three
event cards stay three cards (one-row idea dropped).

## 1. Widget editor

Problems found: Kater tile never switchable (5 tiles, grid hides it when the
other 4 are off); tiles only all-or-nothing in the long-press mode; Magen-Status
missing there, Wasser-Tracker missing in the sheet; Essen/Messung/Erbrochen not
customisable at all; full-size sections dragged without auto-scroll; swiping the
"Darstellung" sheet away dropped its changes; two places with different powers.

- **One place:** the top-bar slider button and the long press on the BAC value
  both open the editor in place of the Home content.
- **Editor = native list in edit mode:** every section is one compact row
  (symbol, name, switch, system drag handle; auto-scroll and VoiceOver
  reordering come with it). The tile block is one row with a switch chip per
  tile (Bis zum Grenzwert, Wasser, Kalorien, Drinks heute, Kater-Prognose).
- **New sections in the order:** Magen-Status and "Essen, Messung, Erbrochen"
  (the three cards, still three cards on Home) join the movable sections,
  default at the top where they were. Missing ids of a stored order are inserted
  at their default position, not appended.
- **Event cards default on** for existing profiles (stored as
  `hideSessionEvents: Bool = false`, outside the widget list whose missing
  entries mean "off").
- **"Darstellung"** (button in the editor header) keeps Ansicht and
  Warnschwelle only and saves on every dismissal, swipe included.
- The custom jiggle/drag code goes.

## 3. Barcode

- After the scan a "Suche Produkt..." banner shows while looking up.
- A product already known on this device skips the product sheet and opens the
  amount sheet directly (no duplicate template per scan).
- Otherwise the product sheet confirms the product with its real package size
  ("PACKUNG", button "Weiter", no BAC preview for the whole package); the
  product is saved and contributed with that size, then the normal amount sheet
  (presets, slider, start-time chips) logs what is actually drunk.
- Amount sheet: a template whose nominal size is larger than one serving of
  its category (e.g. 0,7 l vodka) starts at the first serving preset instead
  of the whole package, unless a size for it is remembered.
- Each sheet is presented from the previous one's onDismiss (no presentation
  while a dismissal is in progress).

## 4. Follow-up batch (user: "fix das alles", bottom bar excluded)

- One start amount everywhere (`ServingSizeMemory.startVolume`): remembered
  size, else the nominal volume, except spirits/liqueur, wine/fortified and
  sparkling bottles larger than two servings (start at 40 / 200 / 100 ml).
  Used by the amount sheet, the add list (amount line and BAC badge) and a
  tap on a Home favourite (how favourites are operated stays unchanged).
- Amount sheet: "Hinzufügen" and the BAC preview pinned at the bottom (above
  the keyboard while typing); "Fertig" next to the ml field while the number
  pad is up; scrolling dismisses the keyboard.
- Own brand: category selectable, "PACKUNG", "Weiter", then the amount sheet
  like a scanned product; name prefilled from the search text.
- Search ignores case, accents and ß/ss; from three letters it also matches
  the category name.
- Add list rows and favourite cards are buttons (press effect, haptic,
  VoiceOver); the long press did the same as a tap and is gone.
- Home counts only alcoholic drinks ("Drinks heute" tile, day stats incl.
  "Letzter Drink", history header with "N alkoholfrei"); the event cards
  appear with the first alcoholic drink.
- The bottom bar of the add sheet stays as it is (user checked it).
