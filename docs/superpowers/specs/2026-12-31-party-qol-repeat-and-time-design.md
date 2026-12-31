# Party QoL: repeat last drink everywhere, start-time chips

**Why:** at a party (dark, loud, one hand, tipsy) logging must not need
unlocking, typing or fiddling with a time wheel.

**Approved in conversation (picked from a list of six; Control Center,
app-icon quick actions and a water reminder were dropped as covered or not
needed yet):**
1. **Siri / Shortcuts / Action button:** the existing "Letzten Drink nochmal"
   intent is offered as an App Shortcut ("Noch einen in promille." etc.). The
   intent moves into `SharedStateStore.swift`, the one file both targets
   compile, so the widget button and the app share one implementation.
2. **Live Activity drink button:** repeats the last drink instead of a fixed
   0,5 l beer; label shows that drink's name; beer only when there is none.
3. **Start time:** four chips "Jetzt / vor 15 min / vor 30 min / vor 1 Std"
   above the existing wheel in the amount sheet; the wheel stays for an exact
   time (user asked to keep a precise option).

**Builder's calls:** pending drinks are also imported on the 30 s session tick,
so Siri or Live Activity adds show up while the app is open; chip selection is
derived from the picked time (deselects once it no longer matches).

"Last drink" is the one with the latest time, not the last one entered: a
backdated drink is not repeated. Builder's call, keeps the shared session
format unchanged.
