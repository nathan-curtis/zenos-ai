# ZenOS-AI Media Manager (NyxMau5)

> **2027.1.0 (6.12.0):** `room=person.<name>` targets the room that person is in now. A person with a `zen_presence_room` sensor is placed by it; anyone else needs `hps`-labeled BPS zone sensors that reported in the last 2 minutes. It needs `tracking.gps_zone` on the person's profile, and is refused when they are away, unplaced or in two rooms. Room Manager `pathfind` uses the same lookup. The away and two-room cases are not yet proven live.

> **2027.1.0:** (6.11.0) `mode=ump_check room=` is a read-only check of the room's running Universal Media Player against the [UMP spec](zen_mm_universal_spec.md), naming each fix.

> **2027.1.0:** (6.10.1) `now_playing` with no `room` and no `entity_id` answers a paged whole-home list of what is actually playing. A room that resolves to no player is a typed error.

**Version:** 6.11.0

> **2027.1.0 (6.10.0):** the whole-home `discover`, the room `discover` and `resolve_debug` share one read of who is in a room and what each player can do, so they cannot disagree. See [Role diagnostics](#role-diagnostics). A listen request that falls onto an announce-only player is refused `listen_not_commissioned`. The [Universal Media Player spec](zen_mm_universal_spec.md) is 1.3.0, with a build-and-verify guide.
>
> **2026.12.0 (6.6.6 to 6.9.0):** `resolve_debug` and the whole-home `discover` say what each player is and flag role conflicts, and a request for one room can no longer wake an AVR zone on another floor. See [Role diagnostics](#role-diagnostics) and [Zone-safe routing](#zone-safe-routing). When a request names an `intent` (listen, watch, announce) with no `entity_id` and no player in the room carries that intent label, the call still works through the room's fallback chain and also returns a `commissioning_advisory`: what it resolved to and how, what still works, and the safe next read (`resolve_debug` for that room and intent). It is read only and labels nothing.
**Script:** `zen_dojotools_media_manager`
**Codename:** NyxMau5

> **2026.11.1 (6.6.1, 6.6.2):** `queue_move_up`, `queue_move_down`, `queue_move_next`, `activity_snapshot` and `prefs_apply` need `zenos.media.playback_control` (`prefs_apply` moved from `prefs_edit`, since it applies prefs to real players), and a refused call no longer runs the queue-move or collection steps. The `zen_tts` label is created with an icon Home Assistant has (`mdi:speaker-message`).

---

## Overview

Zen DojoTools Media Manager is the whole-home AV control layer and **Lens Bus media provider** for ZenOS-AI. It surfaces structured media evidence to the Library and agents, controls all media players via label-driven resolution, and reports live playback state — including full Music Assistant context — to Room Manager and the agent prompt.

No two media setups are alike. MM is designed around this: discover your sources once, save your preferences in Profile Editor, and every future Lens call and room-context read auto-applies them forever. **Set once, use many.**

Key capabilities:

* Lens Bus media provider — music evidence with playback hints, `stacks_by_anchor` room-context injection
* `now_playing` — full playback snapshot consumed by Room Manager `+media` context slice and agent prompts
* Whole-home AV discovery and label-driven entity resolution
* Source and sound mode selection across all room hardware
* Per-user and per-household `media_source_prefs` — preferred sources float to top, excluded sources stripped
* `discovered_sources` returned on every search response — shows what MM found in this install
* HA label taxonomy for hardware role assignment
* Room Manager acoustic topology integration (sound bleed awareness)

---

## "Set Once, Use Many" — Onboarding Flow

No media center is the same. MM guides Friday toward saving your settings so every future call auto-applies them:

1. **`mode=health`** — returns `discovered_sources` list (what MA providers are live in this install)
2. **`mode=discover`** — whole-home AV map; confirms hardware roles are labeled; surfaces `setup_advisory` if labels are missing
3. **Save prefs** — tell Profile Editor (`zen_dojotools_profile_editor`) what sources you prefer and which to exclude: write `media_prefs` to the household cabinet (or `media_prefs_<person_slug>` per person)
4. **Every future call auto-applies** — `stacks_by_anchor`, `search`, `now_playing` all read `media_prefs` on every call and re-rank/filter sources automatically. Nothing to pass — the prefs are live.

`profile_target` layers per-person prefs on top of household base prefs. When a person is calling, their prefs win tiebreaks.

---

## Lens Provider Surface

MM registers as `stack=media` on the Lens Bus. The Library dispatches to it via `zen_stack_media`. **Never call MM directly for knowledge queries — route through the Library.**

```yaml
# Via Library (correct)
section: stacks
stack: media
mode: search
query: "dark jazz"
```

### Lens Modes

| Mode | What It Does |
|------|-------------|
| `stacks_by_anchor` | Anchor-based music evidence. `area_id` anchors inject `room_context` only (what's playing, provider, volume) — they do NOT drive the query. First semantic anchor (mood, activity, concept) drives the MA search. Evidence confidence boosted when item provider matches room's current provider (`room_provider_match`). |
| `search` | Direct music search via MA. `media_source_prefs` applied: preferred sources float, excluded sources stripped. `discovered_sources` returned in every response. `library_only: true` forces MA library scope. **Scoped search** (HA 2026.10.0+): pass `within_media_content_id` and `within_media_content_type` from a prior result (an artist, say) to search inside it through `media_player.search_media`. See [Scoped Search](#scoped-search). |
| `now_playing` | Full playback snapshot. Pass `room=` (area_id) or `entity_id=`. Returns: state, title, artist, album, uri, provider, volume, shuffle, repeat, artwork_url, group_members, `search_metadata` (MA track match with artists + album_uri), `lyrics_hint` (call shape for lyrics — lyrics fetch is async, hint instead of inline). |
| `register` | Register MM in the Lens registry. |
| `unregister` | Remove from Lens registry. |
| `health` | Live health check. Returns `discovered_sources` (all MA providers found), config state, dependency guards. |
| `audit` | Audit MM's Lens registration and source coverage. |
| `tool_manifest` | UMP self-description. |

### Evidence Envelopes

Every `stacks_by_anchor` response contains evidence leaves with `playback_hint` — the caller gets both the item and the call shape to play it. The agent can hand the hint directly to Music Assistant without constructing the call.

```json
{
  "evidence": [
    {
      "title": "Neon Cathedral",
      "artist": "Macklemore",
      "provider": "spotify",
      "confidence": 0.87,
      "playback_hint": {
        "tool": "zen_dojotools_media_manager",
        "mode": "play_media",
        "media_id": "spotify:track:...",
        "media_type": "track"
      }
    }
  ],
  "room_context": {
    "entity": "media_player.living_room_homecinema",
    "state": "playing",
    "title": "Lo-fi Beats",
    "provider": "spotify",
    "volume": 0.35
  }
}
```

### `media_source_prefs` Schema

Stored in household cabinet as `media_prefs` (or `media_prefs_<person_slug>` for per-person):

```json
{
  "preferred": ["spotify", "tidal"],
  "excluded": ["tunein"],
  "profile_target": "person.friday_user"
}
```

---

## `now_playing` — Room Manager Integration

Room Manager calls `mode=now_playing` as part of the `+media` context slice. Full playback block — including provider, `search_metadata`, and `lyrics_hint` — lands in the room context dict. This replaces the old thin state-read (entity + title + volume only).

When the resolved player is a Universal Media Player whose active child is a `zen_mm_metadata_provider` entity, the answer also carries `metadata`: `provider_entity`, `provider_state`, `source_app` and `position_updated_at`. It is `none` otherwise. The playback fields (title, artist, artwork, position) come from the UMP as usual, so Room Manager `+media` inherits them with no extra call.

Guard pattern:
```jinja
{% if states('script.zen_dojotools_media_manager') not in ['unavailable', 'unknown'] %}
```

Fallback if MM unavailable: `{'status': 'idle', 'room': <area_id>}`.

---

## First-Time Hardware Setup

### Step 1 — Create labels

```
mode=setup
```

Creates 16 label definitions in HA:
- 9 hardware role labels (`zen_mm_*`)
- 5 intent/capability labels (`watch`, `listen`, `announce`, `video`, `voice`)
- 1 system label (`zen_tts`)
- 1 priority label (`primary`)

Idempotent — safe to re-run. Does not modify existing entity assignments.

### Step 2 — Discover

```
mode=discover
```

No `room` parameter = whole-home survey. Returns per-area summary showing:
- Which hardware roles are labeled per room
- Count of unlabeled media players
- Which entity would be chosen by the auto-resolution chain
- `setup_advisory` if no `zen_mm_*` labels exist yet

### Step 3 — Suggest labels

```
mode=label_suggest  room=<room_name>
```

Analyzes entity names and integration type. Returns `zen_mm_*` role suggestions with confidence ratings. Does **not** apply labels — review and apply via `zen_dojotools_labels`.

### Step 4 — Apply labels

Use `zen_dojotools_labels` to tag entities with the suggested roles. Example:
```
zen_dojotools_labels  action_type=tag  target_entities=media_player.living_room_tv  label_list=zen_mm_television,watch
```

### Step 5 — Save source prefs

Run `mode=health` to see `discovered_sources`. Tell Profile Editor which you prefer. Done — every future Lens call re-applies automatically.

### Step 6 — Verify

```
mode=discover  room=<room_name>
```

Confirms all roles are resolved and `setup_advisory` is clear.

---

## Label Taxonomy

### Hardware Roles (`zen_mm_*` — tool-owned)

Apply one of these per device. `mode=setup` creates the definitions; you apply them to entities.

| Label | Device Type | Resolution Priority |
|-------|-------------|---------------------|
| `zen_mm_universal` | Primary command surface (TV with built-in smarts, universal controller) | Top of chain |
| `zen_mm_television` | TV or display. Source list = streaming app names when on. | — |
| `zen_mm_av_tuner` | AV receiver. Volume, sound mode, physical inputs. | — |
| `zen_mm_audio_output` | Dedicated audio zone: amp, zone player, audio-only device. | — |
| `zen_mm_video_output` | Streaming device: Chromecast, Fire Stick, Apple TV. | — |
| `zen_mm_speaker` | Standalone in-room speaker (not grouped). | — |
| `zen_mm_speaker_group` | Grouped speaker entity (`group_size` > 1). | — |
| `zen_mm_music_assistant` | Music Assistant proxy entity. | — |
| `zen_mm_voice_assistant` | Voice interface (Alexa, Google Home). Companion only — not primary AV. | — |
| `zen_mm_metadata_provider` | Supplemental app or session metadata source (for example a YouTube-on-TV entity). A UMP's `active_child_template` may select it for the title; the TV stays the control. Never a default target, an engagement signal or a co-playing player. | — |

### Intent / Capability Labels

Apply to any entity that serves this purpose. Multiple tools (Postman, Dispatcher) route intents via these labels.

| Label | Purpose |
|-------|---------|
| `watch` | Designated for video/streaming content |
| `listen` | Designated for music/audio playback |
| `announce` | Designated for announcements and TTS delivery |
| `video` | Entity provides video display or output |
| `voice` | Entity is a voice interface |
| `zen_tts` | ZenOS TTS output for the room. One per room preferred. Used by Postman and announcement flows. |
| `primary` | Highest-priority entity within a labeled group. Wins tiebreaks. |

---

## Modes

### Lens Provider (route through Library)

| Mode | Description |
|------|-------------|
| `stacks_by_anchor` | Anchor-based evidence. Area anchors = room context only. Semantic anchors drive search. |
| `search` | Direct MA music search with source prefs applied. |
| `now_playing` | Full playback snapshot: state, title, artist, album, uri, provider, volume, shuffle, repeat, artwork_url, group_members, search_metadata, lyrics_hint. |
| `health` | Health check + discovered_sources. |
| `audit` | Lens registration audit. |
| `register` / `unregister` | Lens registry management. |
| `tool_manifest` | UMP self-description. |

### Discovery and Setup

| Mode | Description |
|------|-------------|
| `discover` | No `room`: whole-home AV map — all areas, role coverage, unlabeled count, default resolution. With `room`: full role map with state, source lists, group membership. |
| `setup` | Creates all 16 label definitions in HA. Idempotent. |
| `label_suggest` | Analyzes room entities by name and integration. Proposes `zen_mm_*` assignments. Returns suggestions only — does not apply. |
| `zone_plan` | (6.7.0) What an actuating call for a room would touch, and any foreign zones. Read-only. See [Zone-safe routing](#zone-safe-routing). |
| `resolve_debug` | Traces entity selection chain for a room + optional intent/role/source. Returns `selection_chain`, selected entity, reason, warnings. Read-only. |

### Device Control

| Mode | Description |
|------|-------------|
| `source_get` | Current source + full `source_list` for a device. Call before `source_set` to see exact source strings. |
| `source_set` | Switch input source. Exact string match required — copy from `source_list`. Use `target_role=zen_mm_television` for streaming apps, `target_role=zen_mm_av_tuner` for physical inputs. Consults `zen_dojotools_display mode=status` first (read-only, fails soft) — response's `display_surface_interrupted` flags whether a Display Surface session on that target got switched away, but the switch always proceeds regardless; this tool has no authority over display sessions and doesn't gain any by asking. A target that is off is woken first (`powered_on` in the result). |
| `sound_mode_get` | Current `sound_mode` + full `sound_mode_list`. Call before `sound_mode_set`. |
| `sound_mode_set` | Set AVR or TV sound mode. Use `target_role=zen_mm_av_tuner` for the receiver. |
| `power_on` / `power_off` | Turn a media player on or off. Needs `zenos.media.playback_control`, and an available `media_player.*` that reports the power feature. No role label is required. `power_on` refuses in a Paused room; `power_off` does not. Already in the wanted state: no call, `changed: false`. After a call it waits up to 45 s (`power_off` 20 s), since a TV can take a minute to report in, and reports `state_before`, `state`, `changed` and `confirmed` (an unconfirmed change is an error). `dry_run=true` previews. A streaming TV wakes, but this does not start a named show. **For a TV, pass `target_role=zen_mm_television` or `intent=watch`.** `room=` alone resolves the room's default surface, which may be a Universal Media Player whose own `turn_on` powers a different device; when the target is one, the result names its `active_child`, the room's `other_power_targets` (shadow players left out) and a `hint`. The hint names `zen_mm_television` only when the room has one; otherwise it points at `other_power_targets` and `entity_id=`. |
| `state_get` | Full device snapshot: source, sound mode, volume, mute, media title, group membership, adjacent room co-playing detection, acoustic zone context. |
| `volume_set` | Set the volume of one player, 0-100. Needs the `zenos.media.playback_control` certification. |
| `queue_command` | `command=` one of `play`, `pause`, `stop`, `next`, `previous`, `seek`, `shuffle`, `repeat`, `crossfade`, `clear_queue`. As of 6.6.0, `play`, `pause`, `stop`, `next` and `previous` go to the player the room resolves to (the one `now_playing` and `volume_set` use, which prefers a player that is playing) with a plain `media_player` action, when that player isn't the Music Assistant one and you named it with `entity_id=`, it is playing, or it is paused. In a room with a universal player that is the UMP, which hands the command to its active child, so pausing the TV pauses the TV, not the receiver. The result says `routed: media_player`. `seek`, `shuffle`, `repeat`, `crossfade` and `clear_queue` always go to Music Assistant, and with nothing playing or paused, `play` resumes the room's music there. |
| `play_media` | Play media via Music Assistant. When `media_id` is blank and `query` is provided, `query` is passed directly as `media_id` to MA — MA resolves by name. |

### Queue, Library and Groups

| Mode | Description |
|------|-------------|
| `queue_transfer` | Moves the whole queue to `target_entity_id`; `clear_source` empties the source. |
| `queue_snapshot` | Returns the queue (up to 500 items) as data you can store in a cabinet. |
| `queue_restore` | Puts a snapshot (`snapshot_data`) back on a player. |
| `queue_sync` | Starts the current track on `target_entity_id` at about the same position, roughly 1.5 seconds behind. |
| `get_library` | Browses the Music Assistant library by `media_type` and `query`, paged. |
| `collection_album`, `collection_artist`, `collection_playlist`, `collection_podcast` | What is inside a Music Assistant `uri`, paged by `limit` and `page` with `total` and `has_more`, browsed through the room's player. An artist returns its albums and up to 5 tracks from a search on the name. Music Assistant cannot browse a podcast, so that one answers not available. |
| `collection_recommendations` | The music provider's personalised suggestions. |
| `group_volume_get`, `group_volume_set` | Reads or sets (0-100) the volume of a speaker group. |

`queue_transfer`, `queue_restore`, `queue_sync` and `group_volume_set` need `zenos.media.playback_control`.

### Preferences

| Mode | Description |
|------|-------------|
| `prefs_get` | Read all stored preferences for a room — see every context and what source/volume it maps to. |
| `prefs_set` | Teach a preference: `room` + `home_context` + `source` (+ optional `volume` + `target_role`). Stores role as the resolver — not entity ID — so it survives entity renames. |
| `prefs_apply` | Apply stored preference for a room. Reads the `zen_home_mode`-labeled entity automatically if no `home_context` given. Re-resolves device from stored role label live. Wakes a target that is off first (never in a Paused room), and skips a source or volume step the device doesn't support (`status: partial`, `source_skipped` / `volume_skipped`). Supports `dry_run=true`, which changes nothing. |
| `room_default_get` | Read stored default role for a room. Shows what it resolves to and what auto-chain would pick. |
| `room_default_set` | Store a `target_role` as the room's default resolver. Pass `target_role=auto` to clear back to automatic chain. |

### Reference

| Mode | Description |
|------|-------------|
| `help` | Full reference: label taxonomy, Lens surface, example flows, tips. |

---

## Role diagnostics

(6.6.6, 6.6.7) Read only: routing, labels and playback are unchanged.

- **`resolve_debug`** lists what each player in the room is, from its own attributes and labels (`endpoint_roles`: a Music Assistant player, a Universal Media Player, a speaker group, a receiver or other, with its state and role labels), `role_conflicts`, `shadow_recommendations` (the labels the documented taxonomy would add, nothing applied) and `route_plan` (what the request resolves to now and what it would prefer). With two or more Music Assistant players in the room nothing is recommended: it is ambiguous, never a first guess.
- **The whole-home `discover`** reports the same conflicts room by room (`music_assistant_players`, `listen_targets`, `role_conflicts`) and `role_conflict_rooms`.
- **One shared read (6.10.0).** `discover` (whole-home and room) and `resolve_debug` all use one macro, `mm_room_evidence` in `media_manager_helpers.jinja`. Membership is the area's players plus players that carry the room's label only. Every entity that matches a role is listed (`all_entities`), `zen_mm_shadow` is a role of its own, and the counts are separate: `media_player_count`, `area_only_count`, `label_only_count`, `endpoint_reference_count` and `unique_endpoint_count`.
- **Who can be the listen target.** A Music Assistant player is a candidate unless it is a shadow, a metadata provider, a speaker group not labeled `listen`, or designated **announce only** (it carries `announce` and not `listen`). Capability is not designation: nothing is promoted or labeled for you. `music_assistant_without_listen`, `would_prefer`, `route_plan.ambiguous` and the label recommendation count only eligible players. `resolve_debug` adds `listen_eligibility` and `route_plan.listen_status`.
- **`listen_not_commissioned`.** When a listen request falls back onto an announce-only player, nothing is sent and the answer is a typed refusal. Add the `listen` label to the player that should play music. `announce`, an explicit `entity_id` and every read mode are unchanged.
- **Conflict codes:** `listen_not_music_assistant` (listen resolves to a player that isn't a Music Assistant player while the room has one), `multiple_listen_targets`, `music_assistant_without_listen`, `duplicate_player_names` (a name can't pick one, so use the `entity_id`; informational in the whole-home `discover`, not a role conflict) and `listen_target_unavailable`.

## Zone-safe routing

(6.7.0) Before a single-room actuation the tool works out what the resolved target would really touch: the entity itself, a Universal Media Player's `active_child`, and the group members of either. An AVR zone (a player labeled `zen_mm_av_tuner` or `av_tuner`) on a **different floor** than the requested room is a foreign zone: a request for a back-porch room must not wake the living room's main zone.

- A call with a room, no `entity_id` and an intent other than `announce` that would touch a foreign zone is refused `zone_unsafe`, with the plan.
- `allow_cross_zone=true` lets one call through. `entity_id=` is the explicit override. A room with no floor isn't judged, and read modes are never guarded.
- `mode=zone_plan room=<room> [intent=|target_role=|entity_id=]` shows the same plan for any room, read only.

## Entity Resolution Chain

When no `target_role` is specified, the tool walks this chain and returns the first match:

1. Stored room default (`room_default_set`)
2. `zen_mm_universal`
3. `zen_mm_television`
4. `zen_mm_av_tuner`
5. `zen_mm_audio_output`
6. `zen_mm_video_output`
7. `zen_mm_speaker_group`
8. `zen_mm_speaker`
9. Any unlabeled `media_player.*` in the area (fallback)

Use `resolve_debug` to trace why a specific entity was (or wasn't) selected.

---

## Source Lists

Source list values come directly from `state_attr(entity_id, 'source_list')`. **Exact string matching required** — no fuzzy matching. Device must be on for streaming apps to appear in the list.

Typical source types by role:

| Role | Source type |
|------|-------------|
| `zen_mm_television` | Streaming app names (`Netflix`, `Disney+`, `Plex`) when powered on |
| `zen_mm_av_tuner` | Physical inputs (`HDMI 1`, `Optical`, `Coax`) |
| `zen_mm_video_output` | Streaming apps (`Prime Video`, `Apple TV+`) |

Always call `source_get` before `source_set` to retrieve the exact strings.

---

## Room Manager Integration

`state_get` reads acoustic topology from the household cabinet (Room Manager `room_topology` key):

* Pulls portals and boundary links for the room
* For adjacent rooms with `sound_tx >= 0.65`: checks if that room is in a guarded state (`hold`, `sleep`, `sleeping`, `pause`)
* Returns advisory if high-transmission neighbor is held or sleeping
* Returns co-playing media in adjacent rooms (entity, state, media title, volume)

This is passive — no writes to Room Manager. Configure transmission values via `zen_dojotools_room_manager mode=link`.

**Room Manager v3 PAUSED-awareness** (2026-08-07, corrected 2026-08-09): `play_media` and `activity_apply` refuse to start new media in a room whose `room_control_manager` select reads `Paused` — a human has told Room Manager v3 to leave that room alone (`error: room_locked`-style response naming the paused entity). Read-only/query modes and queue navigation on already-playing media are untouched; only the "begin something new" entry points check this. A room with no `room_control_manager` select deployed is a safe no-op — never blocks.

### Activity Orchestration

An activity is a named, per-room preset stored under household cabinet key `media_activities_<room>`. `activity_apply` wakes the Universal Media Player first if it is off, since an off player has no source list for the channel check (a Paused room is never woken). `activity_set` teaches one (`activity_name`, `channel`, and optionally `light_context`, `lock_room`, `media_id`); with `dry_run=true` it saves nothing and says what it would save, and it writes nothing after its own refusal. Activities are for a Universal Media Player that routes sources; on a music-only one `activity_apply` reports `channel_skipped`. There is no delete mode: to remove a room's activities, delete its `media_activities_<room>` drawer with FileCabinet; `activity_get`/`activity_snapshot` read them back; `activity_apply` runs the whole scene in one call instead of just switching a source:

* **`channel`** — source string, passed to the room's `zen_mm_universal` `select_source`. What that entity has to do with it is the [Universal Media Player spec](zen_mm_universal_spec.md).
* **`media_id`** — played via the room's `zen_mm_music_assistant`-labeled entity (falling back to the UMP) using `zen_sutra_music_assistant mode=play_media` directly — **not** a self-call back into `zen_dojotools_media_manager`, which deadlocks (a `mode: queued` script self-invoking from inside its own run returns an empty `{}` response, no error).
* **`light_context`** — fires `zen_dojotools_lights mode=prefs_apply room=<room> home_context=<this>`, provided that context was already taught there via `mode=prefs_set`.
* **`lock_room`** — calls `zen_dojotools_room_manager mode=room_control_set room_control_state=Automation` for the room before applying, taking it out of Room Manager's live occupancy cascade so the activity's choice isn't immediately overridden by the next occupancy event. Also writes a `media_activity_current_<room>` cabinet marker, read by `room_control_set`'s own courtesy-pause check: if the room leaves `Automation` by any path (`activity_end`, a human clearing it by hand, another tool), that check pauses the room's media and clears the marker — a room's music never silently keeps playing after its lock is gone.

`activity_end` is the generic undo — clears `room_control_set` back to `Auto` (handing the room back to RM's live cascade) and stops playback. Not activity-specific: works regardless of which activity, if any, is currently applied, since Room Manager only ever holds one lock state per room at a time.

---

## Preferences Architecture

Preferences are stored in the household cabinet under key `media_prefs` (household) or `media_prefs_<person_slug>` (per-person). Storage is role-based, not entity-ID-based — `prefs_apply` re-resolves the stored role label live at apply time. This means entity IDs can change (upgrades, renames, replacements) without breaking stored preferences.

`home_context` values match the home-mode states (the `zen_home_mode`-labeled entity). If no context is passed at apply time, the current mode value is used automatically.

`media_source_prefs` (`preferred`/`excluded` source lists) are applied automatically on every Lens search and stacks_by_anchor call — no caller action required after initial setup.

---

## Helpers Required

| Helper | Purpose |
|--------|---------|
| `zen_home_mode` label | Current home mode, read by `prefs_apply` for context auto-read. Flynn applies it to `input_select.zen_home_mode`; move the label to use a different entity. |

Preferences are stored in the household cabinet — no additional `input_text` or `input_number` helpers required.

---

## Scoped Search

`mode=search` with `within_media_content_id` + `within_media_content_type` (both required; an id without a type returns an error) searches inside a prior result instead of across the library, e.g. an artist's `media_content_id` to list its albums and tracks. It calls HA's `media_player.search_media` on the room's `zen_mm_music_assistant` player (or the resolved `entity_id` when the room has none) rather than `music_assistant.search`, and returns a different shape (inside the envelope's `result`, like every Media Manager response):

```json
{
  "status": "success",
  "tool": "zen_dojotools_media_manager",
  "action": "search",
  "search_path": "scoped",
  "entity_id": "media_player.<ma_player>",
  "within_media_content_id": "<id searched inside>",
  "within_media_content_type": "artist",
  "results": [
    {"title": "", "media_content_id": "", "media_content_type": "", "media_class": "album",
     "uri": null, "can_play": true, "can_search": true, "artist": null, "artists": [],
     "album_uri": null, "source": "media_player.<ma_player>"}
  ],
  "caller_token": ""
}
```

- `media_class` (`artist`, `album`, `track`, `playlist`, `podcast`, `directory`, `music`) tells you what an item is. `media_content_type` is a generic backend tag.
- `can_search` true means the item can be searched inside in turn.
- Needs HA 2026.10.0 or newer. On an older core it returns `status: error`, `code: capability_unavailable`. If the core version can't be read (Container/Core installs have no update entity), the search is attempted anyway.
- A failed service call returns `status: error` naming the player. Check `zen_dojotools_ha_log_viewer` for the cause.

## Music Assistant Notes

- `music_assistant.play_media` does **not** support `response_variable` — do not add it
- `music_assistant.queue_command` does **not** exist in this install — all queue control routes through standard `media_player.*` HA services (`media_play`, `media_pause`, `media_stop`, `media_next_track`, `media_previous_track`, `media_seek`, `shuffle_set`, `repeat_set`, `clear_playlist`)
- The Music Assistant sutra finds its config entry from the `zen_mm_music_assistant` player's device: `config_entry_id` on HA 2026.8+, the older `config_entries` before that. Pass `ma_config_entry_id` to override.
- Tag the correct entity with `zen_mm_music_assistant` — the Music Assistant proxy, not a universal or dead player
