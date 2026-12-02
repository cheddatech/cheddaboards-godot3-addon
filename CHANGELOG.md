# Changelog

Versions track the Godot 4 SDK with a `-3x` suffix. Earlier backport history (v2.1.0-3x through v2.2.3-3x) lived in the template repo before this addon moved to its own repository; the version header comments in `CheddaBoards.gd` carry the full history.

## v2.6.2-3x — 2026-12-02

Brings the backport to parity with the Godot 4 SDK v2.6.2 (covers 2.6.0, 2.6.1 and 2.6.2 in one step): cloud saves, and display names for everyone. Additions only; games that don't use them behave as before. Needs the CheddaBoards API from 1 Dec 2026, already live.

### Added
- **Cloud saves (early access).** A player with a linked account (Google / Apple sign-in) can keep their game save on CheddaBoards and pick it up on another device. Guests are not included: their save already lives on their device, and every cloud call fails fast for them. Cloud saves are switched on per developer for now and are planned to open to all games; email info@cheddaboards.com to get them. Once your account has them they are on for all your games. For a game without them, `list_cloud_saves()` fails with "not enabled".
- **`save_cloud(slot, data, summary, public)`, `load_cloud(slot)`, `list_cloud_saves()` and `delete_cloud_save(slot)`**, with `cloud_saved`, `cloud_loaded`, `cloud_saves_listed`, `cloud_save_deleted`, `cloud_save_failed` and `cloud_load_failed`. `data` is a Dictionary, Array or String; it is sent as JSON (gzipped when smaller) and comes back as the same type. Saves are shared with the Godot 4 SDK: a save written by either one loads in the other.
- **Two devices.** Every save carries the version this device last loaded or saved. If the cloud copy has moved on, nothing is overwritten and `cloud_conflict(slot, local_meta, cloud_meta)` fires. Answer it with `resolve_cloud_conflict(slot, keep_local)`. `has_cloud_conflict(slot)` and `is_cloud_newer(slot)` let a game check before it asks the player.
- **Saving often is fine.** The SDK sends one write at a time, waits out the game's minimum gap between writes, and only sends the newest data.
- **Public slots.** `save_cloud(..., true)` makes a slot readable by anyone, and `load_public_save(nickname, slot)` reads another player's (emits `public_save_loaded`). Works signed in or not.
- **Helpers:** `cloud_saves_available()`, `get_cloud_save_meta(slot)`, `get_cloud_limits()`.
- **`get_shown_name()`**: the signed-in player's display name if they have one, otherwise their nickname. Use it wherever you show "who am I".

### Changed
- **Display names are standard.** They used to need "International names" turned on per game in the dashboard; that switch is gone. Every player can set a display name, in any language, in every game. A board entry carries `displayName` only when the player has set one; `get_entry_name(entry)` returns it, or the nickname otherwise.
- **`international_names` is always `true`.** It is kept so existing games run unchanged. You no longer need `get_game_info()` before showing a display name box.
- `logout()` forgets which cloud versions this device has seen (the next sign-in may be a different account). An expired session keeps them.

### Fixed
- `debug_status()` prints the real SDK version (it said v2.2.1-3x).

### Fonts
Still yours to supply: Godot 3's default font has no Japanese, Chinese or Korean glyphs. Add a CJK font (for example Noto Sans JP) to your `DynamicFont`'s fallbacks.

## v2.5.0-3x — 2026-11-25

Brings the backport to parity with the Godot 4 SDK v2.5.0: international display names. Additions only, nothing existing changes. Needs the CheddaBoards API from 25 Nov 2026 (canister v0.18.0, proxy v1.12.0), already live.

### Added
- **`set_display_name(name)` and `clear_display_name()`**, with `display_name_changed(display_name)` (empty means cleared) and `display_name_error(reason)`. A display name is an optional second name in any language, one per account, not unique, and only works in games with **International names** turned on in the dashboard. A name set before the player's first score is held by the API and applied with that first score. The server normalises the name (2-16 characters, one alphabet, no emoji); show the value from `display_name_changed`.
- **`get_display_name()`** returns the player's own display name (`""` if none).
- **`get_entry_name(entry)`** for board rows: the entry's `displayName` when present, otherwise its nickname.
- **`get_game_info()` now emits `game_info_loaded(info)`** and sets **`international_names`**.

### Fonts
Godot 3's default font has no Japanese, Chinese or Korean glyphs. Add a CJK font (for example Noto Sans JP) to your `DynamicFont`'s fallbacks before turning International names on. Guide: https://docs.cheddaboards.com/concepts/display-names

## v2.4.0-3x — 2026-11-10

Brings the backport to parity with the Godot 4 SDK v2.4.0. Adds public API and changes one behaviour (below). Drop-in for existing games unless you relied on that.

### Behaviour change
- **`login_anonymous()` is ignored while a linked session is active.** It used to flip the SDK to "guest" (`has_account()` false) while every request still carried the linked account's session, so games that call `login_anonymous()` at startup showed a restored linked player as a guest, with no way to log out, while their scores kept going to the account. The call is now logged and skipped, and `login_success` still fires with the linked nickname. To really switch to a guest, call `logout()` first.

### Added
- **The game ID is read from the API key.** Keys are `cb_<game-id>_<random>`, so `set_api_key()` alone is now enough; assigning `api_key` directly works too. `set_game_id()` is optional and still wins if you call it with a value, and a mismatch with the key is logged. `set_game_id("")` means "no override" and falls back to the key.
- **`logout(true)` starts a brand-new guest.** Pass `true` to also throw away the saved device ID, so the next `login_anonymous()` is a new anonymous player. Useful on shared devices and for testing link and merge flows. The default is `false`, so plain `logout()` is unchanged.
- **`reset_device_id()`.** Deletes the saved device ID, resets per-player state and generates a new one. This is what `logout(true)` calls.

## v2.3.2-3x — 2026-10-27

Brings the backport to parity with the Godot 4 SDK v2.3.2. No breaking changes to signals or public method signatures.

### From v2.3.1
- **Switching players resets per-player state.** `set_player_id()` with a different ID clears the cached profile, nickname, backend-existence flag, pending rename and play session, so one player's name can no longer leak into the next. `logout()` resets the same set.
- **Stale responses are dropped.** Per-player requests record which player they were sent for; a response (or queued request) for a previous player is ignored instead of being applied to the new one.

### From v2.3.0
- **Device code links survive a reload.** The pending code is saved to `user://cheddaboards_pending_link.cfg` and resumed on startup, so a player who approves on their phone after the game reloads still gets signed in.
- `login_with_device_code(force_new = false)` reuses a live pending code instead of minting a new one. Pass `true` to force a fresh code.
- New: `has_pending_device_code()`, `get_device_verification_url()`, `get_device_code_seconds_remaining()`.
- `logout()` cancels any pending device code.
- `get_game_stats()` fetches `/game` (the `/game/stats` route never existed).
- A failed achievement batch now emits `request_failed("unlock_achievement_batch", msg)` and `achievements_loaded([])` instead of going silent.

### From v2.2.7
- Score submits no longer rename the player: the nickname is only sent when one has been set.
- `change_nickname()` gates on confirmed backend existence rather than the profile cache. A name set before the player exists rides the first submit and is re-synced from the profile (max 2 attempts).
- Rename responses that don't echo the nickname fall back to the requested name.
- Profiles with no nickname are no longer backfilled with a generated default.
- `get_achievements()` reads achievements from the player profile (the old route never existed).
- Tolerant batch-achievement response parsing.

### From v2.2.6
- Identical in-flight or queued read requests are de-duplicated.
- `get_leaderboard()` default limit is now 100 (was 1000). Pass a larger limit explicitly if needed.
- Batch achievement unlocks emit `achievement_unlocked` / `achievements_loaded` again.

### Fixes specific to the 3.x port
- Startup log reported "v2.2.3-3x"; it now reads from the new `VERSION` constant.

### Not ported
- The Godot 4 DeviceCodeLogin popup and Setup Wizard.

## v2.2.5-3x — 2026-09-03

First release from this repository. Brings the backport to parity with the Godot 4 SDK v2.2.5.

### From v2.2.5
- **Direct canister reads**: `get_scoreboard()` now fetches straight from the CheddaBoards canister over HTTP (raw.icp0.io) instead of the proxy. Same JSON, same signals — nothing changes in game code. If the direct read fails (network filter, gateway hiccup), the SDK automatically retries through the proxy, and after repeated direct failures it sticks to the proxy for the rest of the session.
- **Request queue hardening**: double-dispatch guard in the queue processor, ERR_BUSY requeue in the executor, and deferred retry dispatch — fixes a race observed in the Godot 4 SDK where proxy retries could collide with in-flight requests.

### From v2.2.4 (completing the backport — nickname validation shipped in v2.2.3-3x)
- `account_upgrade_failed` now actually fires on migration failures (it was declared but never emitted).
- Linked accounts report their real provider — Apple sign-ins are no longer labelled "google".
- Device code requests seed the player's current in-game nickname, so accounts created via linking are born with the name the player chose instead of "Player_N"; on fresh accounts the chosen name is restored after migration.
