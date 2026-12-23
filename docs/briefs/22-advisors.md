# 22. Advisors with their own agendas (V3-708). After brief 21.

## Today
Seven advisors (`game/advisors.gd`: finance, safety, health and education, transport, utilities, environment, planning) plus the mayor's advisor give advice from real numbers, each with a place; "Show me" moves the camera (`ui/advisor_panel.gd`). They do nothing else.

## Build
- Move the judging rules to `sim/` so they can be tested; keep names and faces.
- **Agenda:** each cares about its own numbers and may disagree (transport wants a flyover, environment objects). Show both sides.
- **Persistence:** an unsolved problem comes back, stronger over time, until solved or dismissed; the advisor's mood is shown.
- **Warn, fire, replace:** a fired advisor is silent until a new one is hired (cost); the new one has a different emphasis.
- **Reward or bribe:** an advisor takes over tasks. It then brings a **specific proposal**: what, where (camera button), price, upkeep, benefits and drawbacks from brief 21 ("upgrade this hospital", "widen this road"). **It builds only after the player presses Approve.** Reward is open and lifts loyalty; a bribe is cheaper and quicker but risks a scandal that lowers the mayor's rating.
- **Fix it for me** on any problem: the same proposal card.
- Off switch for proposals, and a limit on interruptions (default at most one every two game months; urgent ones excepted).

## Files
new `sim/advisors.gd` (from `game/advisors.gd`), `ui/advisor_panel.gd`, `sim/command_bus.gd`, `sim/save_load.gd`, `data/civics.json`, `tests/`.
## Done
- [ ] Every proposal is buildable where it says, and nothing is built without approval.
- [ ] Old saves get the current advisors, content, with no nagging storm.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
