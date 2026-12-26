# Zen DojoTools Utilities

> **2027.1.0 (Timekeeper 1.15.1):** a new room timer goes on that room's timer list; no timer entity is needed.

> **2027.1.0 (Timekeeper 1.8.0 to 1.15.1):** `operation=dismiss` silences a ringing satellite timer; `copy` and `move` carry a timer to another list with the time left; `set_default` sets the household preferred timer list. `mode=alarms` resolves personal devices to household members and reports each person's room and wake light settings.

**Script versions** (per-script `tool_manifest`, canonical): `help` 3.3.0 · `calculator` 1.4.0 · `dice_roller` 1.1.0 · `wait` 1.1.0 · `select_control` 1.3.1 · `boolean` 1.3.1 · `number` 1.3.1 · `text` 1.3.1 · `timekeeper` 1.8.0 · `water_heater` 1.3.1 · `datetime` 1.3.1 · `zones` 1.4.1.

*Calculator, dice, announcements, music search, system help, wait, cabinet audit, and canonical HA domain control tools*

---

> **Response envelope (2026.10.0):** Every script in this bundle returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

Utilities is a collection of general-purpose tools that don't belong to a specific subsystem. It covers math, randomness, TTS, music lookup, system introspection, cabinet auditing, and canonical GET+SET wrappers for HA domains that HA's own MCP built-ins handle inconsistently.

The canonical domain tools (`select_control`, `number`, `text`, `climate`, `water_heater`, `datetime`, `zones`) were promoted from legacy intent scripts in 2026.4. They are preferred over HA built-ins for their domains: they resolve shorthand names, validate inputs against entity constraints, and return structured responses.

---

## Script Index

| Script | Purpose |
|---|---|
| `zen_dojotools_calculator` | Math operations and GUID generation |
| `zen_dojotools_dice_roller` | D&D dice, coin flip, random numbers |
| `zen_dojotools_announce` | TTS announcement router with urgency + dedup gates |
| `zen_sutra_music_search` | Music Assistant search — **internal sutra, not MCP-exposed**. Use `zen_dojotools_media_manager` mode=search or mode=stacks_by_anchor. |
| `zen_dojotools_help` | Global help front door — system overview, help-proxy to any tool, a paged tool directory with one-line summaries |
| `zen_dojotools_wait` | Timed delay (1–120 seconds) |
| `dojotools_volume_auditor` | Cabinet volume accessibility scanner |
| `zen_dojotools_notification_router` | **Deprecated** — legacy push notification router |
| `zen_dojotools_select_control` | CANONICAL: `select` / `input_select` GET+SET |
| `zen_dojotools_boolean` | CANONICAL: `input_boolean` / `switch` GET+SET |
| `zen_dojotools_number` | CANONICAL: `number` / `input_number` GET+SET+arithmetic |
| `zen_dojotools_timekeeper` | CANONICAL: `timer` GET+SET, plus dashboard/worldclock/alarms read-only modes |
| `zen_dojotools_text` | CANONICAL: `text` / `input_text` GET+SET+string ops |
| `zen_dojotools_climate` | CANONICAL: `climate` **and `fan`** GET+SET with topology context, `zenos.actuation.climate_control` identity gate. Own readme: [`zen_dojotools_climate_readme.md`](zen_dojotools_climate_readme.md) |
| `zen_dojotools_water_heater` | CANONICAL: `water_heater` GET+SET |
| `zen_dojotools_datetime` | CANONICAL: `input_datetime` GET+SET |
| `zen_dojotools_zones` | CANONICAL: zone CRUD + haversine bearing |

---

## zen_dojotools_calculator

Math operations and GUID generation.

### Input Fields

| Field | Type | Description |
|---|---|---|
| `number_1` | number | First operand |
| `number_2` | number | Second operand (where applicable) |
| `operator` | select | Operation to perform. Includes `help`. |
| `mode` | select | Alias for `operator`, for cross-tool uniformity; if both are given, `mode` wins. |

### Operators

**Two-operand:** `add`, `subtract`, `multiply`, `divide`, `exponent`, `modulus`, `percent_of`, `increase_by_percent`, `decrease_by_percent`, `round`

**One-operand:** `sqrt`, `cbrt`, `sin`, `cos`, `tan`, `degrees_to_radians`, `radians_to_degrees`, `log`, `ln`, `floor`, `ceil`, `fahrenheit_to_celsius`, `celsius_to_fahrenheit`

**Zero-operand:** `guidgen` — generates a UUID (8-4-4-4-12 hex format)

### Response

```json
{ "number_1": 9, "number_2": null, "operator": "sqrt", "result": 3.0 }
```

Errors return a string in `result`: `"Error: Division by zero"`, `"Error: Square root of negative"`, etc.

---

## zen_dojotools_dice_roller

Dice rolls, coin flips, and random numbers for D&D and anything else that needs randomness.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | select | — | `Dice`, `Random Integer`, `Random Float`, `Coin Flip` |
| `dice_notation` | text | `d6` | XdY format (e.g., `3d6`, `d20`, `2d10`) |
| `min` | number | `1` | Range minimum (random modes) |
| `max` | number | `6` | Range maximum (random modes) |

### Response

```json
{ "mode": "dice", "dice": "3d6", "individual_rolls": [4, 2, 6], "total": 12 }
{ "mode": "coin_flip", "result": "heads" }
{ "mode": "random_integer", "min": 1, "max": 100, "value": 47 }
```

---

## zen_dojotools_announce

TTS announcement router to HA areas. Enforces four gates before firing audio — all gate responses are machine-readable status codes.

### Input Fields

| Field | Type | Required | Description |
|---|---|---|---|
| `area` | area (multi) | Yes | One or more HA areas to announce to |
| `message` | text | Yes | Message to speak (max 255 characters) |
| `urgency` | number (1–10) | **Yes** | Urgency level — determines routing and gate behavior |

### Urgency Routing

| Urgency | Behavior |
|---|---|
| Omitted | Blocked — `status: urgency_required` |
| 1–3 | Blocked — `status: blocked_urgency`. Use `zen_dojotools_postman` for push. |
| 4–8 | Normal voice announcement range |
| 9–10 | Life-safety bypass — skips the sleep gate (smoke, CO, flood, alarm only) |

### Gates (in order)

1. **Urgency required** — `urgency` must be passed. Returns `status: urgency_required`.
2. **Urgency gate** — urgency ≤ 3 → returns `status: blocked_urgency`. Use Postman for push.
3. **Sleep gate** — blocked when `binary_sensor.zen_quiet_hours` is `on` or home mode is `Night`/`Night-Late`. Returns `status: blocked_sleep`. Urgency ≥ 9 bypasses.
4. **Dedup gate** — same caller + message combination within the dedup window (default 300s, configurable in `zen_scheduler_config`) → returns `status: dedup`. Prevents looping components from spamming audio.

TTS entity resolution: `label_entities(slugify(area))` intersected with `tts_output` label. If no TTS entity is found for an area, that area returns `"No TTS target available for area."` without failing the others.

After a successful fire, an entry is written to `zen_announcement_log` in the Kata cabinet (capped at 50 entries).

---

## zen_sutra_music_search (Internal Sutra)

**Not MCP-exposed.** Internal Music Assistant search connector called by `zen_dojotools_media_manager`.

For music discovery use `zen_dojotools_media_manager`:
- `mode=stacks_by_anchor` — ranked evidence + playback hints + profile pref re-ranking
- `mode=search` — lightweight raw MA results without Lens envelope

Direct MA service wrapper. Fields: `query`, `artist`, `album`, `media_type`, `number`, `status` (library_only). Returns the MA grouped response `{tracks, albums, playlists, artists, radio, audiobooks, podcasts}`.

---

## zen_dojotools_help — Global Help Front Door (v3.3.0)

> **2026.12.0 (3.3.0):** the about text describes Room Manager v3's states and authoring through Scribe (`new_thought`, `formalize_scroll`, `publish_kfc`, `enable`) instead of the old KungFu Writer, covers decisions and acts, and adds a short routing guide: which tool answers what. Text only.

`zen_dojotools_help` is now more than the system-overview tool — it's the front door for discovering and proxying to any tool's own help. Five modes:

| Mode | Does |
|------|------|
| `about` (default) | System overview including architecture, design principles, safety notes, the Pantheon roster, module list, escalation contacts, and a real-time inventory of all `zen`-labeled scripts currently loaded in HA. |
| `help` | Proxy to a specific tool's own `mode=help` — pass `tool=<script_name>`. Returns that tool's canonical help schema directly. If the target's response doesn't look like real help (e.g. a tool with no help handler falling through to a live read), returns `status: unsupported` instead of passing live data through. Requires `tool`; without it, returns an error naming `mode=directory` as the discovery path. Only existing `zen_dojotools_`, `zen_stack_`, `zen_sutra_` and `zen_codex_` tools can be proxied; any other script name is refused with a `guarded:` error. |
| `directory` | Lists every `zen_dojotools_*`/`zen_stack_*`/`zen_sutra_*`/`zen_codex_*` script currently loaded (`on`/`off` state) whose `tool_manifest` answers (read out of its envelope), a page at a time. No static list to maintain: a new tool appears as soon as its manifest answers. Help is the default mode of every `zen_*` script, so a tool is listed whether or not its manifest names `help` (since 3.2.1; most stacks list only their verbs). Each entry is `script, display_name, summary, tier, returns, version`; `summary` is the tool's [`tool_manifest` summary](../custom_templates/zenos_manifest_jinja.md), falling back to `display_name`. See [Paging the directory](#paging-the-directory). |
| `troubleshooting` | **Static** — zero live calls, zero fan-out (deliberately: a fan-out-based troubleshooting mode would hit the exact failure class it documents). System-level known platform quirks — currently the `script:` platform's entity_id/unique_id drift class (symptom `ServiceNotFound` from a dynamically-templated action even though the entity looks healthy in `states.script`; cause, fix, and diagnostic path all included) — plus pointers to every other diagnostic surface (`zen_dojotools_systemtools` health report, `zen_dojotools_manifest` audit modes, this tool's own `mode=about`/`mode=directory`, the entity registry, repo/community links). Wired bidirectionally with this tool's own `mode=about` Diagnostics section. Start-here reference for an agent in a vacuum with an unexplained error and no other context. |
| `tool_manifest` | Self-description (UMP contract). |

```yaml
# System overview
zen_dojotools_help:
  mode: about

# Proxy to another tool's help
zen_dojotools_help:
  mode: help
  tool: zen_dojotools_finance

# The tool directory, first page (20 tools)
zen_dojotools_help:
  mode: directory

# Page 2 of the stacks only
zen_dojotools_help:
  mode: directory
  tier: stacks
  page: 2

# Static system-level gotchas + where else to look (no live calls)
zen_dojotools_help:
  mode: troubleshooting
```

`action=` remains as a backward-compatible alias for `about`/`tool_manifest` only — use `mode=` for the full mode set, including `help` and `directory`.

Useful for giving the AI a fresh picture of what's available when its context is stale, or for routing a "how do I use X" question straight to X's own documentation instead of guessing.

### Paging the directory

Since 3.2.0, `mode=directory` answers a page at a time. It sorts the matching scripts and cuts out the page **before** it calls any manifest, so a page costs `page_size` manifest calls, not one per tool in the house. (A full pass over every tool used to take well over a minute.)

| Field | Default | Does |
|---|---|---|
| `page` | 1 | Page number, from 1. A page past the end returns the last page. |
| `page_size` | 20 | Tools per page, 1 to 50. |
| `tier` | all | One tier only: `dojotools`, `stacks`, `sutras` or `codex`. |

The response adds `page`, `page_size`, `pages`, `total`, `tier` and `next`. `next` is the call for the following page (for example `mode=directory page=2 tier=stacks`), or null on the last page. `total` counts every script in scope, so a page can list fewer than `page_size` tools when a script on it does not answer. The summaries are short on purpose: for a tool's details, call the tool with `mode=help` (or `mode=tool_manifest`), or call this tool with `mode=help tool=<script>`.

---

## zen_dojotools_wait

Timed delay. Useful for narrative pacing or spacing out sequential tool calls.

| Field | Type | Default | Range |
|---|---|---|---|
| `duration` | number | `15` | 1–120 seconds |

---

## dojotools_volume_auditor

Cabinet volume accessibility scanner. Reports which labeled cabinets are reachable and which are in `unknown` or `unavailable` state. Read-only — makes no changes.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `required_labels` | text | `cabinet` | Comma- or space-separated label list |
| `require_all` | boolean | `false` | Require ALL labels to match (vs. ANY) |
| `include_hidden` | boolean | `false` | Include hidden/system volumes |

### Response

```json
{
  "status": "success",
  "result": {
    "scanned": 14,
    "accessible": ["sensor.zenos_dojo_cabinet", "..."],
    "issues": {
      "sensor.zenos_index_cabinet": { "reason": "unavailable" }
    }
  }
}
```

Use this when a script can't find a cabinet it expects — it shows which volumes are actually reachable.

---

## zen_dojotools_notification_router — Retired

**No longer exists (2026.7.1).** There was never a backing script behind this name — only a dispatcher compat arm forwarding the tool name. That arm was removed in dispatcher v5.3.0 (2026-07-04); a caller using this name now gets the dispatcher's `unknown_tool` structured fault. Use `zen_dojotools_postman` with `mode: resolve_and_dispatch` directly — it owns the authority stack, `kata_input` derivation, image payloads, actionable response buttons, and full `notification_data` passthrough.

---

## Canonical HA Domain Tools

These nine scripts are the preferred interface for their respective HA domains. They resolve shorthand names (e.g., `"office_occupancy"` → `input_select.office_occupancy`), validate inputs against entity constraints before writing, and return structured responses with `ok: true/false`. Fall back to HA built-ins only if a tool is confirmed non-functional.

All support `mode: tool_manifest` for self-description. All accept `caller_token` echoed in the response.

---

### zen_dojotools_select_control

GET+SET for `select` and `input_select` entities.

| Field | Description |
|---|---|
| `name` | Entity ID or shorthand name |
| `option` | Option to set. Omit to read. |
| `get` | Any truthy value forces read-only mode. |
| `mode` | `read` forces a read-only reply regardless of other fields. `set` requires `option` — returns `missing_option` if omitted instead of silently falling back to a read. `tool_manifest` for self-description. Omitting `mode` and using `option`/`get` directly still works identically. |

Validates `option` against `state_attr(entity_id, 'options')` before applying. Returns `error: invalid_option` with `supported` list if the option is not in the entity's option list. Entity existence is checked against domain membership, not state — a real entity that happens to be `unknown`/`unavailable` is not treated as nonexistent. Write responses re-read the entity after the call and report `ok: false` + a `warning` if the post-write state doesn't match what was requested, rather than echoing back the requested value as if it landed.

---

### zen_dojotools_boolean

GET+SET for `input_boolean` and `switch` entities. Closes a long-standing gap — every other simple domain (select, number, text, covers, lights) had a canonical GET+SET tool; `input_boolean`/`switch` never did, forcing an API end-run through `HassTurnOn`/`HassTurnOff`, which require conversation-exposure that most helpers (especially test/sim entities) don't have.

| Field | Description |
|---|---|
| `name` | Entity ID or shorthand name |
| `state` | `on`/`off`/`true`/`false`/`1`/`0`, or `toggle`. Omit to read. |
| `get` | Any truthy value forces read-only mode. |
| `mode` | `read` forces a read-only reply. `set` requires `state` — returns `missing_state` if omitted. `tool_manifest` for self-description. Omitting `mode` and using `state`/`get` directly still works identically. |

Verb naming (`turn_on`/`turn_off`/`toggle`) models HA's own intents; entity resolution and response shape mirror `zen_dojotools_select_control` exactly.

---

### zen_dojotools_timekeeper

`operation=dismiss` silences a satellite that is ringing for a finished timer, through its "Timer ringing" switch (Voice PE 26.12.0 and later). `name=` is the area or satellite and can be left out when only one is ringing; if several ring it refuses and lists them. It needs `zenos.helper.timer_control`, silences everything ringing on that satellite, and changes no timer record. `mode=dashboard` lists what is ringing.

> **2026.12.0 (1.7.0):** a truthful countdown. An active timer's remaining time is derived from `finishes_at` and one observation time (clamped at zero), not copied from the `remaining` attribute Home Assistant leaves at the full duration. A paused timer keeps its retained value; idle, unavailable and unknown have no countdown (`null`, never zero). The direct read and the dashboard rows share one projection (`remaining`, `remaining_seconds`, `countdown`, `remaining_attribute`, `finishes_at`, `observed_at`), and the dashboard adds `active_count`, `paused_count`, `unavailable_count` and `idle_count`.

> **2026.12.0 (1.6.0, 1.6.1):** native satellite timer lists. 1.6.1: `pause`, `resume`, `cancel`, `finish`, `remove`, `add_time` and `subtract_time` return no data, so they are called without asking Home Assistant for a response, which it refuses. Checked against a real list on Home Assistant 2026.12. Pass `name=timer_list.<entity>`. It needs Home Assistant 2026.12; on an older one the answer is `unsupported` and nothing is sent, and helper timers (`timer.*`) work exactly as before.
>
> - **Read** lists the list's timers (`status=` filters) or one by `timer_id=`. **Control** is `create`, `pause`, `resume`, `cancel`, `finish`, `remove`, `add_time` and `subtract_time`, each on one timer by `timer_id`, behind the same `zenos.helper.timer_control` cert aimed at the list entity. `start` stays helper only (use `create` or `resume`); `cancel` is silent, `finish` rings and `remove` deletes.
> - Every request first checks that the exact action exists: `unsupported`, or `capability_unknown` when it can't tell, sends nothing; a missing or unavailable list is `list_unavailable`. An unknown `timer_id` is `timer_not_found`, and a change is read before and after and reported as `changed`, `no_change` or `verification_unknown`.
> - `dashboard` adds `timer_lists` (up to 10 lists and 100 items; `include_archive` adds finished ones) with partial and overflow markers.

CANONICAL HA DOMAIN TOOL for `timer`, plus three read-only modes with no entity-domain equivalent before this: house-wide dashboard rollup, world clock, and a next-alarm sweep across every alarm-capable device.

| Field | Description |
|---|---|
| `name` | Timer entity ID or shorthand name. Not used in `mode: dashboard`/`worldclock`/`alarms`/`tool_manifest`. |
| `operation` | `start` (optional `duration`, resumes a paused timer if omitted), `pause`, `cancel`, `finish`. Omit to read. |
| `duration` | `HH:MM:SS`, used with `operation: start` only. |
| `get` | Any truthy value forces read-only mode. |
| `include_idle` | `mode: dashboard` only — include idle timers (default omits them). |
| `include_schedules` | `mode: dashboard` only — pass falsy to omit the `schedule.*` rollup section (default included). |
| `utc_offsets` | `mode: worldclock` only — `Label:+/-N`, comma-separated (e.g. `"Tokyo:+9,London:+1"`). No built-in city table — HA's Jinja sandbox has no arbitrary IANA timezone filter, so you supply the current offset rather than risk a hardcoded table silently drifting across DST. |
| `mode` | `read`, `set`, `dashboard` (house-wide active-timer + schedule rollup, no `name` needed), `worldclock`, `alarms` (every device's next-set alarm, soonest first), or `tool_manifest`. |

- **`mode: dashboard`** — every non-idle `timer.*` entity, label-cross-referenced for room/purpose, plus every `schedule.*` helper and its `next_event`.
- **`mode: alarms`** — scans every `sensor.*_next_alarm` entity (Alexa/Echo, phones, watches — anything HA assigns one to) for a parseable future datetime, sorted soonest-first, split into `alarms_set`/`no_alarm`.
- Backed internally by two new Lens Bus stack providers, `zen_stack_timer` and `zen_stack_alarms` (both internal-only, not MCP-exposed — consumers go through `zen_dojotools_lens_dispatch`). `zen_stack_alarms` shows devices with an assigned `area_id`, and (1.1.0) each household member's phone or watch alarm in their bedroom, to household callers only.

#### Wake lights from alarms

A room can fade into a wake scene before an alarm. It happens only when the room is **armed**; an alarm set on a phone says nothing about intent and does nothing by itself.

1. **Label the alarm.** Put `zen_wake_alarm` on each next-alarm sensor that may wake a room: a phone, or a speaker or display placed in the room.
2. **Save a wake scene.** A light scene labelled `home_wake` that belongs to the room. The room fades into this scene, from whatever its lights show at the time.
3. **Arm it**, in any of these ways:

| What arms the room | Notes |
|---|---|
| An alarm on a device placed in the room | Setting it is the request. |
| Room Manager `mode=wake_arm area=<area_id> wake_armed=true` | Uses the next wake alarm in that room, a phone included, then disarms. |
| `wake_light_own` on | That person's phone alarm arms their bedroom. |
| `wake_light_shared` on | Another sleeper's phone alarm arms this person's bedroom too. |

The two personal settings are set with `zen_dojotools_profile_editor` (which also sets `primary_live_space`). Both are off unless turned on, and off blocks nothing. Turning one on in a shared bedroom answers with a warning to tell your partner.

The first `wake_arm` for a room creates its helper, `input_boolean.<area_id>_wake_armed`, through Ectoplasm. That needs Spook and Ectoplasm's registry certificate in addition to `zenos.room.behavior_control`. Disarming needs no certificate.

The fade starts 20 minutes ahead as a single scene call with a long transition; an alarm set later than that fades over the time left. A held or paused room is left alone, and a light switched off during the fade stays off. How smooth the fade is depends on what the bulbs support. A short priority line, "Wake event in <room> in N min", appears about 30 minutes ahead; details are in Room Manager `+alarms`.

---

### zen_dojotools_number

GET+SET+arithmetic for `number` and `input_number` entities. Enforces entity `min`/`max`. Has a real read path — calling with just `name` reads the entity instead of falling through to `set` with no value.

| Field | Description |
|---|---|
| `name` | Entity ID or shorthand name |
| `value` | Direct value to set |
| `operation` | `set` (default), `add`, `sub`, `mul`, `div`, `inc`, `dec` |
| `amount` | Operand for add/sub/mul/div |
| `cast` | `float` (default) or `int` |
| `mode` | `read` forces a read-only reply. `set` requires `value` (or `operation`+`amount`) — returns `missing_value` if omitted. `tool_manifest` for self-description. Omitting `mode` still works identically. |

Returns `error: out_of_range` with `min`/`max`/`requested` if the computed value would exceed the entity's bounds.

---

### zen_dojotools_text

GET+SET+string operations for `text` and `input_text` entities. Enforces 255-character HA platform limit (overflow truncated). Has a real read-only path — a bare read-style call no longer silently writes `''` over the entity.

| Field | Description |
|---|---|
| `name` | Entity ID or shorthand name |
| `value` | Text to store |
| `operation` | `set` (default), `clear`, `append`, `prepend`, `replace` |
| `search_text` | Substring to find (used with `operation: replace`) |
| `replace_text` | Replacement string (used with `operation: replace`) |
| `mode` | `read` forces a read-only reply. `set` requires `value` (or the relevant `operation` fields) — returns `missing_value` if omitted. `tool_manifest` for self-description. Omitting `mode` still works identically. |

Entity existence is checked against domain membership, not state — an entity whose real value happens to be the literal string `'unavailable'` is not treated as nonexistent/locked out of writes.

---

### zen_dojotools_climate — moved

Climate (GET+SET for `climate` and `fan` entities) has its own file and readme as of 2026.12.0: [`zen_dojotools_climate_readme.md`](zen_dojotools_climate_readme.md).

---

### zen_dojotools_water_heater

GET+SET for `water_heater` entities. Inspects `supported_features` before applying — fails closed on unsupported feature. Multiple setters may be sent in one call.

Supported features bitmask: `TARGET_TEMPERATURE=1`, `OPERATION_MODE=2`, `AWAY_MODE=4`, `ON_OFF=8`.

| Field | Description |
|---|---|
| `name` | Entity ID or shorthand name |
| `temperature` | Target temperature — clamped to entity min/max (not rejected) |
| `mode` | Operation mode (e.g., `eco`, `heat_pump`) — validated against `operation_list` |
| `away` | Away mode — `on`/`off` |
| `power` | Power — `on`/`off` (requires `ON_OFF` feature) |
| `get` | Any truthy value forces read-only |

GET response includes `current_temperature`, `state`, and the full `capabilities` block.

---

### zen_dojotools_datetime

GET+SET for `input_datetime` entities. Resolves shorthand or full entity IDs. Accepts any datetime string parseable by `as_datetime()` including ISO 8601 with timezone offset.

| Field | Description |
|---|---|
| `name` | Entity ID or shorthand name |
| `value` | Datetime string (ISO 8601 recommended). Omit to read. |
| `get` | Any truthy value forces read-only |
| `mode` | `read` forces a read-only reply. `set` requires `value` — returns `missing_value` if omitted. `tool_manifest` for self-description. Omitting `mode` still works identically. |

GET response includes `has_date` and `has_time` flags.

---

### zen_dojotools_zones

> **2026.12.0 (1.4.0, 1.4.1):** `bearing` takes zones and explicit coordinates only. A target or origin that isn't a `zone.*` with coordinates (a person, a device tracker, anything else) is refused (`invalid_target`, `invalid_origin`), explicit coordinates must be a complete in-range numeric pair (0 is valid), and a home without coordinates is `home_unavailable`, never the equator. A bearing between two nearby points (under about a mile apart) no longer fails.

Full zone CRUD and haversine bearing for HA zones. Zones defined in `configuration.yaml` are read-only — only dynamically created zones (via UI or this tool) support write operations. The `zone.home` zone cannot be deleted.

| Mode | Required Fields | Description |
|---|---|---|
| `read` | — | List all zones |
| `read` | `entity_id` | Inspect single zone (lat, lon, radius, persons, editable) |
| `create` | `name`, `latitude`, `longitude` | Create zone (radius defaults to 100m) |
| `update` | `entity_id` | Update any combination of name, lat, lon, radius, icon, passive |
| `delete` | `entity_id`, `confirm=true` | Delete zone (must be editable). Requires `confirm=true` — returns `confirm_required` with zone name if omitted. |
| `bearing` | `entity_id` | Haversine distance + compass direction from `zone.home` to target |
| `bearing` | `entity_id`, `origin_entity_id` | Zone-to-zone bearing |
| `bearing` | `entity_id`, `origin_latitude`, `origin_longitude` | Arbitrary-coordinates-to-zone bearing |

Optional fields for `create`/`update`: `icon` (MDI slug), `passive` (boolean — hidden from frontend).

`confirm=true` is required for `delete`. Omitting it returns `confirm_required` with the zone's friendly name so the caller can surface a confirmation before proceeding. This guard was added when `zone.edit` → `zone.update` was corrected as part of the Spook v6 compatibility sweep.
