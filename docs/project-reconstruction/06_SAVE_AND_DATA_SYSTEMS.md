# Save and Data Systems

## Storage and schema

`SaveManager` stores one Godot `ConfigFile` at `user://progress.cfg` ([path and keys](../../scripts/core/save_manager.gd#L5)). The schema is grouped as:

| Section | Keys | Meaning |
|---|---|---|
| `game` | `current_level_index`, `highest_unlocked_level` | Zero-based campaign index and furthest unlocked index. |
| `settings` | `sound_enabled`, `haptics_enabled` | Boolean audio/haptic preferences. |
| `records` | `unique_campaign_levels`, `total_clears`, `cubes_removed`, `daily_clears`, `last_daily_date`, `daily_challenge_date`, `daily_challenge_level` | Campaign completion set, aggregate clear/removal counts, daily counters and cached today's selection. |

Achievement IDs are not written independently; they are derived from current stats by `PlayerRecords.unlocked_achievements()` ([thresholds](../../scripts/core/player_records.gd#L50)). There is no schema version, migration system, cloud profile, per-level best time/move count, backup rotation, or cross-device sync.

## Load, validation and write timing

`_load_config()` creates an empty `ConfigFile`, calls `load(SAVE_PATH)`, discards the returned error code, and returns the object. Missing files therefore naturally fall back to defaults. Loading also does not surface corruption in a user-facing way. Individual data readers type-check values and clamp level indices; unique level records are filtered to valid indices and deduplicated. Save failures are reported via `push_error()` ([load/save](../../scripts/core/save_manager.gd#L136)).

Campaign progress is saved on completion, selecting a level and choosing next. Settings are written when toggled. Player records are written on completion. Daily challenge selection is cached for the current date ([progress/settings/daily methods](../../scripts/core/save_manager.gd#L22)). There is no periodic flush or explicit application pause/quit save handler identified; the major writes happen immediately when actions occur.

On campaign completion, the manager advances `highest_unlocked` by at most one next index, persists current/highest, records completion, then displays overlay. Replaying already-cleared levels increments `total_clears` and `cubes_removed` again, but unique campaign level count only grows the first time. Daily clear totals are idempotent per stored date key in `record_completion()`, although the generic total clears and cubes removed still increment each completion ([recording](../../scripts/core/save_manager.gd#L90)).

## Daily date semantics

Date keys come from device local system time. The daily puzzle index uses a day number and a modular formula bounded by `highest_unlocked+1` ([date and selector](../../scripts/core/player_records.gd#L15)). This is deterministic for users sharing the same date and same unlock cap, but can vary across time zones/devices if their local date differs. Since the save is local and no server is involved, changing system date can affect which puzzle is considered daily and the apparent one-per-day boundary. This is a design/integrity limitation, not a demonstrated exploit test.

## Data-loss and update risks

- **Interrupted write:** `ConfigFile.save()` writes the one active file; no journal, temporary-file swap, backup or recovery fallback exists in project code. An interruption could leave unreadable data; exact engine filesystem atomicity is not established here.
- **Corruption:** load error is ignored, so defaults may be used and the next save could replace recoverable old data. No recovery UI is present.
- **Schema changes:** no explicit schema version means future key/type changes rely on tolerant defaults only; migration behavior is missing.
- **Uninstall/device change:** Android preset has `user_data_backup/allow=false`; local save is not cloud-synced. Removing the app or changing device can lose progression. This is confirmed configuration, not a test of OEM backup behavior ([preset](../../export_presets.cfg#L57)).
- **Test contamination:** `TestCampaign` explicitly writes progress to `(2,3)`, toggles haptics, writes clamped 999 values, then resets progress to `(0,0)`. It does not preserve/restore whatever save the user had before the test ([test lines](../../tests/test_campaign.gd#L85)). It was not run in this audit.
- **Daily cache:** stored selection is reused if date and unlock bounds still match. Unlock changes can recalculate today's level, consistent with the condition in source.

## Reset and account behavior

No in-game reset-save action exists. No account/login or remote services were found. The app is intended to operate offline; no analytics/consent SDK was found in project sources or presets. That absence is not a complete dependency-binary audit.

## Recommended persistence direction

Before public release, add a versioned schema, make read errors observable without destroying recoverable data, verify write durability, provide a confirmed reset and documented local-data policy, and decide intentionally whether progress should survive app reinstall/device migration. Add save tests that use an isolated user-data directory or injected storage backend; do not let the standard test command overwrite the developer's active profile. See [technical issues](08_ISSUES_AND_RISKS.md) and [roadmap](09_IMPROVEMENT_ROADMAP.md).
