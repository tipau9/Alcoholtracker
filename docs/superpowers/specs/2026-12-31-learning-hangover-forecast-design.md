# Kater-Prognose lernt von dir + Morgen-Check

**Why:** the hangover forecast is one fixed formula for everyone. The app asks
every morning how the evening was, but that answer is about the evening, not
the hangover, and never flows back into the forecast. The user asked for these
two features "richtig gut" (2026-12-31); safety/home features are out of scope.

## What the user sees

1. **Morgen-Check, in the app:** the existing morning card on Home first asks
   "Wie geht's dir heute?" with four answers: Topfit, Leicht angeschlagen,
   Verkatert, Richtig übel. After that the existing "Wie war gestern Abend?"
   mood row follows in the same card. Both skippable.
2. **Morgen-Check, as a notification:** after an evening with at least two
   alcoholic drinks, one notification the next morning: "Wie geht's dir heute?".
   Long-press shows the four answers as buttons: answering works from the lock
   screen without opening the app. Answering anywhere removes the card and the
   notification. Fires at the latest of: 10:00 after the last drink, sober time
   plus 30 min, last drink plus 6 h. Only when notifications are allowed and
   the app's notification switch is on.
3. **The forecast learns:** each answer is stored with the score the forecast
   had for that night. The difference (what you felt minus what was predicted)
   becomes a personal correction, weighted towards recent nights and pulled
   towards zero while there are few answers. The Home card and the day detail
   show "An dich angepasst" once at least three answers exist and the
   correction matters.
4. **Day detail (History):** shows forecast vs. your answer for that day
   ("Prognose: Spürbarer Kater, dein Morgen: Leicht angeschlagen") and lets you
   set or change the answer for past days.

## Rules

- Safety floors stay: the correction can lower a forecast but never below the
  peak-BAC floors (from 1,2 per mille at least "leicht", from 2,0 at least
  "spürbar"), and the 3,0 per mille medical alarm is never touched.
- Correction capped at about one tier either way.
- Stored per logical day (06:00 boundary, like the water log), in
  UserDefaults like WaterLog, synced inside the existing account backup JSON
  (optional field, no Supabase schema change), cleared on account switch.

## Approaches considered

- **Chosen: score correction from stored (answer, predicted score) pairs.**
  Cheap, works from a notification action without the database, explainable.
- Refit the formula's weights per user: needs far more nights than people log;
  overfits.
- Reuse the mood answer as hangover signal: mood mixes "good evening" with
  "felt bad"; would teach the wrong thing.

## Builder's calls

Four answers mapped to scores 0,6 / 1,6 / 2,5 / 4,4 (tier midpoints, last one
between "hart" and "sehr schwer"); shrinkage k = 2, recency half-life 90 days,
cap +-1,5 score points; stored scores are not recomputed when the formula
changes later.

Non-goal: the Android app writes the account backup without `hangoverLog`;
an Android sync of the same account drops it from the server until the next
iOS sync re-uploads the local answers (iOS-only feature, Android untouched).
