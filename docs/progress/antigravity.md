# Antigravity progress note

## Current Job
Job 23: City achievements and rewards that unlock nothing but are recorded and saved (there is no locking of buildings).

## Status
- Files connected:
  - `sim/achievements.gd`: extended `AchievementSystem` with `LOCKS_BUILDINGS = false`, unlock month tracking (`unlock_months`), reward grants (`_grant_reward`), civic titles (`earned_titles`), total grants (`total_grants_earned`), recent unlocks (`recent_unlocks`), card progress (`progress_for`), screen-ready summary (`summary`), and save/load serialization (`to_dict`, `from_dict`).
  - `sim/wide_world.gd`: updated `WideWorld.to_dict()` and `from_dict()` to serialize `achievement_records` while keeping legacy `achievements` key for backward compatibility.
  - `data/achievements.json`: preserved all 51 achievements with enriched categories and non-locking reward definitions (`grant`, `title`, `trophy`).
  - `tests/test_city_rewards.gd`: integration test suite verifying non-locking rewards, no milestone building changes, cheat-city lock, save/load roundtrip, and legacy save migration without retroactive cash payout.
- What is pushed: this run's commit.
- Half done: none (Job 23 fully connected, checked, and ready).
- Exact next step: Push branch `ag2/achievements` and open draft pull request to `claude/final`.
