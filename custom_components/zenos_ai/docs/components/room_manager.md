# ZenOS-AI Room Manager (RoomReg)

> **2027.1.0 (5.40.0), people:** `pathfind` from or to a person needs them at home and sharing their location. A person with a `zen_presence_room` sensor is placed by it alone (unknown there is refused, unless its own input is active); anyone else by positioning sensors that reported in the last 2 minutes.

> **2027.1.0, labeled sensors:** an entity with a room label and a sensing label updates the room on every change, including when it clears, without being in the wired list. Entities with only the room label are ignored. Relabeling an idle sensor waits for its next change.

> **2027.1.0, wake lights:** off unless armed. An alarm on a device in the room arms it; a phone alarm counts only with the person's `wake_light_own` or `wake_light_shared` setting on, or `mode=wake_arm`. No live wake has run yet.

**Version:** 5.40.1

> **2027.1.0 (5.35.10 to 5.36.2):**
> - **`timer_commission`** finds the timers a room needs and lacks, and sets one up on request. See [Timer commissioning](#timer-commissioning).
> - **One scene rule.** `reflex_wire` builds every cell of its matrix from one shared rule, `rm_reflex_scene`, which ZenLux and the dispatch use too (5.35.10).
> - **One occupied default.** The 10 minute default lives in two macros, `rm_occupied_minutes` and `rm_occupied_duration`, instead of eleven places. A non-numeric `occupied_minutes` falls back to the default, and 60 minutes or more gives a proper duration (5.35.11).
> - **`home_overview` flags a bad `child_rooms` entry** under `roomstate_wiring.child_rooms_invalid` (5.35.13).
> - **Timer rows read `finishes_at`.** Timers in `get +timers` and `home_overview.active_timers` take their countdown from `finishes_at`, not the `remaining` attribute, which Home Assistant leaves at the full length while a timer runs. Rows carry `remaining`, `remaining_seconds`, `finishes_at` and `as_of`; an idle timer is null, not zero (5.36.1).
> - **The tool description routes by question,** so `summary` is the first stop (5.36.2).
>
> **2027.1.0 (5.36.0):** `mode=home_overview` is compact by default. Compact returns the signal, alerts, domain summaries, weather, schedule, health, timers, plant, autovac, inventory and presence as before, with `floors` listing each room by `area_id` only and no Lens Bus evidence (`lenses.status` is `omitted`; the lens dispatch is skipped). Pass `extended=true` for the previous full answer: every room's context under `floors` and the `lenses` evidence block. `mode=summary` is unchanged and faster (it never used the heavy parts). Use `extended` only for deep discovery.
>
> **2026.12.0 (5.32.0 to 5.35.4):** Room Manager publishes household-safe Display readouts: `room_overview` for one registered area, `rooms_overview` for one to eight areas, `room_setup_status` (the coverage map and switch status, read-only) and a house-scoped `home_overview` that leads with the v3 room states and the timer at capture, then the last fired scene. A house with no registered rooms answers `no_rooms`. See [Display](../scripts/zen_dojotools_display_readme.md). The safety-product stock read goes through Inventory.


> **2026.12.0 (5.31.1):** the `+calendar` slice lists a calendar it couldn't read under `unreadable_calendars`, with a note that its events are unknown, not empty.

> **2026.12.0 (5.30.2, 5.31.0):** a rise in urgency alone refreshes the summary. `mode=state_sensor_areas` lists the area each room-state sensor has and, with `confirm_action=true`, fills a missing one (never changing a sensor already in another area), so area-based questions find the room. Run it after adding a room: a template blueprint can't name an area, so the area lives in the registry.

> **2026.12.0 (5.24.0 to 5.30.1):** four more decision questions and scheduled support. Plain occupancy is settled by the room's sensors without a model, and answers about an unchanged room are reused for 3 minutes. `mode=summary` is much faster: it no longer gathers what only `home_overview` reports (weather, power and water, schedule, presence, vacuum, inventory, lenses, notices). With decision mode on, the summary is checked hourly and on room changes, runs only when enough has changed since the last one, and is never older than 4 hours. With To Do missing, the task and schedule parts say so.

> **2026.12.0 (5.21.0, 5.22.0):** Room Manager is an [Oracle](../scripts/zen_dojotools_oracle_readme.md) host (KF6.5 preview): `resummary_warranted`, and per room `room_occupancy` and `hold_review`. `mode=decision` lists its decision templates and `mode=decision_bind` binds the evidence for Oracle. Nothing existing changed, and nothing happens unless the operator turns decision mode on. See [Decisions (KF6.5)](#decisions-kf65).

> **2026.12.0 (5.20.2, 5.20.3):** `setup` creates the `room_occupancy` root drawer in the target cabinet, and moves its data with the location: every `room_occupancy` drawer the household holds is copied to the target and compared value for value before the household originals are removed and the pointer written. A conflict, an unconfirmed copy or an unfinished removal stops `setup` with no pointer written, so the tree is never split between two cabinets.

> **2026.12.0 (5.20.1):** `home_overview` finds the weather entity by `main_weather` first (the Weather tool's label) and still reads `zen_weather`, so one label serves every tool.

> **2026.12.0 (5.20.0):** `mode=hvac_coverage` says which areas each air handler serves and what is not covered. The designation is labels only: an air handler is the label `hvac_air_handler` or `hvac_air_handler_<n>` (the label its Grocy machine group carries, so Plant `mode=managed managed_labels=<label>` shows the equipment, parts and chores), put on every area the unit serves and on its thermostats. Two units can cover one area; the `_part` and `_chore` labels belong to the machine, not to coverage. Registered, non-exterior rooms in no unit's coverage are `uncovered_areas`; a unit with no areas is `units_without_areas`; a climate entity under no unit is `thermostats_unassigned` (spa and thermal loads are skipped). Read, no cert. The optional notice, `hvac_coverage_notice_enabled` (default off, `zenos.room.behavior_control`), adds the coverage line to `home_overview` (`domain_summaries.hvac_coverage`) and a `hvac_coverage_gap` reason (urgency 1, ambient) to `summary`.

> **2026.12.0 (5.19.3):** `summary` reports `occupied_while_away` (urgency 3) and `away_occupied_rooms[]` when the panel is armed Away and a room reads occupied, engaged or asleep (lights or media alone do not count, and a vacuum downgrade is not Away); `all_quiet` is false then. The `autovac` block of `home_overview` gains `run_state` (`active`, `queued`, `idle`), `run_on_away` and `security_downgrade`. Security Manager can also notify on it (`notify_occupied_while_away`, off by default).

> **2026.12.0 (5.19.2):** the `security` block of `home_overview` and `summary` carries a temporary security override when one exists: `temporary_override` (the record), `stuck_overrides` (one that outlived its time and was not ended) and `override_line`, a plain sentence such as "Security is temporarily armed home instead of armed away; it should return about 10:53.", read from Security Manager `lens`. With no override the block is unchanged.

> **2026.11.1 (5.18.4 to 5.19.1):** `mode=summary` is the scored, read-only seed of the `room_manager` component (urgency 0 to 5, reasons, active rooms, attention, open doors and windows, maintenance), behind `zenos.presence.read` like `home_overview`. The component seeds from the tool's own `kfc_manifest`, and `mode=setup` no longer ships a second copy through Scribe. A refused call stays refused: `summary` passes the onboarding gate's refusal through instead of answering it as a summary.

> **2026.11.0 (5.18.0):** the seed mode `home_overview` carries the read cert `zenos.presence.read` (level 1, stages `is`). Under `seed_cert_mode` enforce, a background summary seeded from it (Security Manager's) needs that cert with stage `s`. See [Read certs and parity](../getting_started/security_certification_manual.md#66-read-certs-and-seed-requirements).
**Script:** `zen_dojotools_room_manager`
**Codename:** RoomReg

> **Not the same system as Room Manager v3 / REFLEX.** RoomReg (this doc)
> answers "what is this room, physically" — topology, egress, emergency
> snapshots. Room Manager v3/REFLEX answers "what is this room doing right
> now" — live occupancy/activity state, reactive scenes. See
> [Room Manager v3 & REFLEX](room_manager_v3_reflex.md).

---

> **Response envelope (2026.10.0):** `zen_dojotools_room_manager` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

Zen DojoTools Room Manager is the spatial intelligence hub for ZenOS-AI. It stores and serves physical room topology — portals, adjacency, transmission values, exits, safety equipment — and provides live context slices combining topology with real-time HA state.

Every room-aware ZenOS tool (ZenLux, Media Manager, Climate, Inventory) derives room context from here.

Key capabilities:

* Physical room topology storage (portals, adjacency, transmission)
* Egress and evacuation routing (exits[], emergency exits, drop heights)
* Safety equipment inventory (fire extinguishers, AED, hazmat)
* Live context slices (+light, +topo, +climate, +media, +appliances, +inventory, +chores, +tasks, +calendar, +wiki, +tickets)
* Whole-house situational awareness via `home_overview`
* Crisis snapshot via `mode=emergency` — scenario-aware guidance, shelter classification, hazards, rally point, dispatch address
* Household profile store (address, zip_code, rally_point) via `mode=set`
* Label-intersection entity discovery for tasks and calendars
* Grocy inventory anchor per room

All topology is stored in the household cabinet under key `room_topology`.

---

## First-Time Setup

### Label Requirements

| Label | Applied to | Purpose |
|-------|-----------|---------|
| `room_layout` | HA Area (not entity) | Marks area as physically registered in Room Manager. Applied automatically by `mode=set` and `mode=area_create`. |
| `zen_rm_ignore` | Entity | Suppresses entity from all `home_overview` discovery passes (battery scan, alarm panel, plant snapshot). Apply to entities that exist but should not appear in whole-home rollups. |

### Setup Steps

**Step 0 — Enumerate area IDs** (never guess slugs)

```
zen_dojotools_inspect  mode=area_list
```

**Step 1 — Deploy KFC** (one-time)

```
zen_dojotools_room_manager  mode=setup  confirm_action=true
```

Stamps the Room Manager KFC drawer into the dojo cabinet. Safe to re-run.

**Preflight gate:** `mode=setup` checks that `sensor.zen_dojo_cabinet_resolved` and the Household Cabinet are accessible before touching Scribe. If either is missing, returns `{status: error, missing[], action}` with a specific HA Labels UI action — no partial writes. Uses the canon resolver entity (`states('sensor.zen_dojo_cabinet_resolved')`), not `label_entities()`.

**Step 2 — Register each room** (`room_layout` is applied automatically)

```
mode=set  area=<area_id>  walls=4  description="Main living space"
```

For rooms that don't exist in HA yet, use `area_create` — it creates the HA area, applies `room_layout`, and optionally inits topology in one call:

```
mode=area_create  area_name_new="Room Name"  description="Rear bedroom"
```

**Settling delay:** `area_create` waits 1.5 seconds after HA area creation before writing topology. HA sometimes needs this window to fully register the area — without it, back-to-back `area_create` calls in OOBE can fire topology writes before the area is resolvable.

**Step 3 — Link adjacent rooms**

```
mode=link  area=<area_id>  area_b=<neighbor_id>
```

Optional transmission values: `link_sound_tx=0.30  link_light_tx=0.55`

`adjacent[]` is derived automatically from portals written by `mode=link` — do not build it by hand.

**Step 4 — Opt in to room state**

```
zen_dojotools_room_manager  mode=roomstate_enable  roomstate_enabled=true
```

Room state is **off until you turn it on**. Nothing in setup, onboarding, or an upgrade enables it for you. While it is off, rooms do not change state from evidence (motion, presence, bed sensors, emergency signals), and an explicit `room_control_set` override still applies. Requires `zenos.room.behavior_control`. Turning it off again (`roomstate_enabled=false`) freezes every room at its current state.

---

## Modes

| Mode | Description |
|------|-------------|
| `get` | Room intelligence brief: area metadata, spatial topology, live HA state, opt-in context slices, and `setup_missing` for the room. `area=` required. An area with no devices or entities is reported as empty, not as "not found". |
| `set` | Write or patch room topology. Register new room or update walls, portals, windows, safety items, `grocy_location_id`. Upserts non-destructively. `dry_run=true` previews changes. Error responses are bifurcated: household cabinet missing returns a specific "label not assigned" message; `area=` omitted returns a separate "area required" message. |
| `list` | All registered rooms with `rm_managed` / `layout_labeled` flags. No `area=` needed. |
| `link` | Bidirectional adjacency + interior portal between `area=` and `area_b=`. Refuses an unknown area or the same area twice. Optionally set `link_sound_tx` and `link_light_tx` (0.0–1.0). |
| `unlink` | Remove bidirectional adjacency and portals between two areas. |
| `boundary_link` | Non-passable shared boundary (drywall, partition, floor/ceiling). Writes both sides. Requires `boundary_link_sound_tx` and `boundary_link_light_tx`. |
| `boundary_unlink` | Remove boundary link between two areas. |
| `emergency` | Crisis snapshot for the whole home or a specific room. `scenario=fire\|burglar\|weather\|medical\|general`. Returns `guidance{action,advisory}`, `exits[]`, `shelter{primary/secondary/avoid}` (floor-tagged), `safety_equipment[]`, `hazards[]`, `likely_occupied[]`, `location{name,address,zip_code,gps}`, `rally_point`. Pass `area=` to add `from_room{room_exits,adjacent_exits,nearest_shelter}`. |
| `setup_coverage` | Read-only report of how much of the house Room Manager knows: per area registered, layout, managed, floor and exits, plus the household address and rally point. Returns a color (green, yellow, red), `incomplete[]` and a `next_step`. Same definition as `sensor.zen_room_manager_health`. Informational only; nothing is gated on it. An area labeled `zen_rm_ignore` is left out of the counts and the list and appears under `ignored` (area_id, name) with `ignored_count`. |
| `hvac_coverage` | Which areas each air handler serves and what is not covered; `hvac_coverage_notice_enabled` turns the optional overview line on or off. See the 5.20.0 note. |
| `home_overview` | Whole-house snapshot: `signal{}`, `alerts{}`, `domain_summaries{}`, `floors[]`, `weather{}`, `plant{}`, `home_mode`, `utility_index{}`. Optional: `include_notices=true`, `include_presence=true`. No `area=` needed. |
| `area_create` | Create a new HA area, apply `room_layout` label, and optionally init topology in one call. `area_name_new=` required (5.23.0; it was `area_name`, which crashed every call). `floor_id_new=`, `description=`, `walls=` optional. Pre-flight guard: if the area already exists, returns clean `{status: error}` with a "use area_update or mode=set" hint — no exception, chat survives. Invalid `floor_id_new` also returns clean error with valid floor list. |
| `area_update` | Update floor assignment, topology, and compiled description (`area_note` + adjacency). `area=` required. Rename, icon, and picture must be set via HA Settings → Areas UI (Spook has no `update_area` service — response includes `ha_ui_advisory` when these are requested). Invalid `floor_id_new` returns clean error with valid floor list. |
| `area_delete` | Delete HA area and remove from room_topology. `area=` required. `confirm_action=true` required. |
| `utility` | Manage utility_index in household cabinet. `utility_action=list\|get\|set\|delete`. `utility_type=electric\|gas\|water\|...` required for get/set/delete. |
| `pathfind` | BFS shortest path between two areas or persons. Fields: `start` (area_id or person entity), `destination` (area_id or person entity), `max_hops` (default 20). Returns path as ordered list of area_ids, hop count, and portal sequence. Returns `no_path` if destination is unreachable within `max_hops`. A person resolves through their `*_bps_zone` sensor, matched by the person in its entity_id or by its name parts, with the legacy friendly_name last (5.17.0). |
| `room_occupant_prefs` | Guest-or-household-member prefs for a room, plus an independent `vendor_activity` caution flag. `area=` required. See below. |
| `room_status_set` | Write housekeeping status for a room: `clean`/`dirty`/`in_service`/`occupied`. `area=` and `room_status=` required. Decoupled from any guest-stay lifecycle — HA-local operational state only. See below. |
| `room_status_get` | Read housekeeping status. `area=` optional — omit for all rooms, pass for one. Areas never set return `status: unknown`, not a default of `clean`. See below. |
| `role_audit` | Read-only, no cert. `area=` required. Walks every `zen_mm_*`/`zen_lm_*`/`zen_display_target` role label on entities belonging to the room (by registry `area_id` OR by carrying the room's own slug label) and flags `ambiguous_role` (2+ holders, no `primary` tiebreak), `area_mismatch` (holder's registry area_id disagrees with the room label), and `stale_state` (holder currently unavailable/unknown). `zen_mm_shadow` is exempt — legitimate global/suppressed-by-design entities aren't a real ambiguous-role bug. The cross-domain tagging/registry health check for "why is this room's automation acting weird" without five separate `inspect`/`discover` calls. |
| `timer_commission` | Timers a room needs. No `area=`: read-only report of every room's gaps. `area=` alone: a preview. `area=` + `timer_purpose=` + `confirm_action=true`: deploy that one timer. See [Timer commissioning](#timer-commissioning). `zenos.room.behavior_control` level 1. |
| `decision` | Room Manager's decision templates, for [Oracle](../scripts/zen_dojotools_oracle_readme.md). Zero inference. See [Decisions](#decisions-kf65). |
| `decision_bind` | Called by Oracle, not by an agent: binds the evidence for a decision template. Needs `zenos.presence.read`. |
| `setup` | Deploy Room Manager KFC to dojo cabinet via Scribe. `confirm_action: true` required. Returns preview if omitted. |
| `help` | Full reference: purpose, when_to_call, seed_steps, domain_routing, schema, context_slices, concepts, modes. |

---

## Context Slices

Pass as comma-separated flags to `context_slices=` on `mode=get`. Any combination is valid.

| Slice | Returns |
|-------|---------|
| `+topo` | Open binary sensors (device_class: door/window/garage_door/opening/lock). `open_count`, `total_count`, `open[]` |
| `+light` | `lights_total`, `lights_on[]`, `avg_brightness_pct` (0–100) |
| `+climate` | First climate entity in area. `entity_id`, `hvac_mode`, `setpoint`, `current_temp` |
| `+covers` | `covers[]`, `open[]`, `avg_position` (0–100) |
| `+media` | Active media player. `entity_id`, `state`, `media_title`, `volume_level`. Returns `active_count: 0` when nothing playing. |
| `+appliances` | Active appliance power/pulse sensors. `active_count`, `total_count`, `active[]{entity_id, name}`. Label-driven, not `area_entities()`-based — a sensor must carry both the `appliance` label and a second label matching the target `area_id` slug (e.g. `appliance` + `kitchen`), since these sensors often live on a device whose registry area is a panel's physical location, not the functional room. |
| `+inventory` | Grocy `object_lens` place lens for the area — tagged products, chores, expanded operational objects. Full data in `domain_context.room_manager[area_id].context.inventory` only. Per-entity `room_context` carries a slim `inventory_summary: {tagged_products, chores, status}` + `room_area_id` pointer. Alias: `+grocy` |
| `+chores` | Maintenance chores linked to products stocked in the area. `is_due`, `next_execution`, `cadence`, `assignee`. `context.chores.chore_actions{execute, edit, add}` — pre-built call shapes; pass `item=<chore name>`. `add` also takes `period_days=N`. Chores with a `product_id` also include `replace_action{step_1: chores_execute, step_2: stock_open_item}` — two-step replacement sequence. |
| `+tasks` | Todo entities whose labels intersect the area's HA labels. Each list entry includes `items[]` and `task_actions{complete, edit, add}` — pass `items=[<summary>]`. See Label-Intersection below. |
| `+conductor` | Todo entities labeled `schedule` (AI conductor queue). Always unfiltered — full list regardless of area. |
| `+calendar` | Calendar entities whose labels intersect area labels. 7-day lookahead. |
| `+wiki` | Wiki pages tagged with the area's ID via Lens Bus (`zen_dojotools_lens_dispatch` anchor_type=area_id). Returns `pages[]` with title/path/tags, `count`, `anchor`. Tag room wiki pages with the area slug to surface here. |
| `+tickets` | Open Zammad service desk tickets anchored to the area's ID (via `zen_dojotools_servicedesk mode=tickets_by_anchor`). Returns `tickets[]`, `count`, `anchor`. Tag tickets with the area slug to link them to this room. |

### Digest

`mode=get` always includes a `digest{}` block in the base response, sibling to `context`/`occupancy` — count-only, no `context_slices=` flag needed. Possible keys: `chores_due`, `tickets_open`, `notifications_pending`. Each key is present only if its source has a real anchor for this room (a chore/ticket count was actually computed, or the alertmanager check ran) — a source with nothing to say for this room omits its key entirely rather than reporting a fabricated `0`. If no key qualifies, `digest` itself is `none`.

`notifications_pending` comes from `zen_dojotools_alertmanager mode=list`, filtered to this room's `load_complete_<area_id>_` alert-key prefix.

### Label-Intersection Discovery

Any entity (todo, calendar) tagged with **any label that the area also carries** is automatically surfaced in `+tasks` / `+calendar`. No explicit room assignment needed on the entity — just share a label.

Example: area `hot_tub_deck` carries labels `[hot_tub, back_yard, spa]`. A todo labeled `hot_tub` or `spa` will appear in `+tasks`.

---

## Spatial Topology Schema

### Portals (Interior / Exterior Passages)

Upserted by `to` (area_id) or `name` if provided. `clear_portals=true` resets list.

**Required:**
- `type`: `door` | `archway` | `passage`
- `normally`: `open` | `closed`
- `exterior`: bool
- `exit`: bool
- `emerg_exit`: bool

**Optional:**
- `name`: string — upsert key when multiple portals connect the same area
- `to`: area_id (target area, or null for exterior)
- `sound_tx`: 0.0–1.0 (ref: archway=0.85, door-closed=0.30, solid-core=0.15)
- `light_tx`: 0.0–1.0 (ref: archway=0.80, door-closed=0.02, glass-door=0.55)
- `exit_priority`: `primary` | `secondary` | `tertiary` | `bail_out`
- `note`: string

### Windows

Upserted by `direction` or `name`. `clear_windows=true` resets list.

**Required:**
- `direction`: `N` | `NE` | `E` | `SE` | `S` | `SW` | `W` | `NW`
- `type`: `single` | `double` | `sliding` | `casement` | `fixed` | `skylight`
- `exit`: bool
- `emerg_exit`: bool
- `drop_ft`: number (0 = ground safe, >0 = jump height in feet)

**Optional:**
- `name`: upsert key for multiple windows in same direction
- `exit_priority`: `primary` | `secondary` | `tertiary` | `bail_out`
- `count`: int (number of windows in this direction, default 1)
- `light_tx`: 0.0–1.0
- `note`: string

`emerg_exit: true` marks a designated NFPA-style evacuation route.

### Boundary Links (Non-Passable Boundaries)

Shared walls, floor/ceiling adjacency, soundproofed partitions. Written bidirectionally by `mode=boundary_link`.

Schema: `{to: area_id, sound_tx: 0.0–1.0, light_tx: 0.0–1.0, note: string}`

Use for thermal and acoustic reasoning when rooms are adjacent but not connected by a passage.

### Safety Items

Upserted by `name`. `clear_safety=true` resets list.

**Required:**
- `name`: string (upsert key)
- `type`: `fire_extinguisher` | `first_aid` | `aed` | `eyewash` | `spill_kit` | `other`

**Optional:**
- `location_note`: string (e.g., "wall-mounted NE corner", "under sink")
- `rating`: string (e.g., "ABC", "2A:10B:C", expiry date)
- `grocy_location_id`: link to Grocy location if the item is tracked in inventory

---

## Timer commissioning

`timer_commission` creates a timer helper with Ectoplasm `timer_create` and tags it with Labels (the purpose label plus the room label), so the dispatch finds it exactly as it finds a hand-made one. It needs `zenos.room.behavior_control` level 1, and Ectoplasm's registry lifecycle level 2 still applies to the create. It works on Spook 5.7 or later.

| Timer | Needed or optional | When it applies |
|---|---|---|
| `control_burnout` | Needed | A managed room (one with a room-state sensor). |
| `tv_sleep_timer` | Optional | The room has an entity labeled `tv_sleep_target`. A deployed one carries a 20 minute length. |
| `nightlight_timer` | Optional | The room has a `scene_nightlight` scene, or a `nightlight_<room>` snapshot. |
| `room_timer` | Reported only | It pairs with a `room_timer_class` selector, so it is never deployed here. |

- A deploy must name the timer with `timer_purpose=`, so asking for one never switches on another. A confirm without it is refused.
- A timer that already exists under the expected id but has no labels is labeled, never created twice.
- The TV sleep timer's length is the room's `tv_sleep_minutes` number if there is one, else the timer's own configured length, else 20 minutes. What it turns off is everything labeled `tv_sleep_target` in the room.

---

## Exits

`mode=get` returns `exits[]` — computed list of all egress-capable portals and windows where `exit=true` OR `emerg_exit=true`.

Sort key: `exit_priority` rank (primary=0, secondary=1, tertiary=2, bail_out=3) × 2 + (0 if `emerg_exit` else 1).

Each exit entry includes `source` (`"portal"` or `"window"`), egress fields, and for windows: `drop_ft` (0 = ground safe).

---

## mode=emergency — Crisis Snapshot

The crisis authority for the home. Synthesizes topology, safety inventory, and occupancy into a scenario-aware action brief. **Do not synthesize a crisis response from kata or index — call this first.**

```
mode=emergency  scenario=fire  area=kitchen
```

### Fields

| Field | Default | Notes |
|-------|---------|-------|
| `scenario` | `general` | `fire` \| `burglar` \| `weather` \| `medical` \| `general` |
| `area` | *(none)* | When provided, adds `from_room{}` block scoped to that room. |

### Response Shape

| Block | Content |
|-------|---------|
| `guidance{}` | `action` (EVACUATE / SHELTER / CALL 911 / ASSESS), `priority`, `advisory` string with scenario-specific instructions including rally point or dispatch address. |
| `from_room{}` | Present when `area=` supplied. `room_exits[]`, `adjacent_exits[]` (with `via_area_id/name`), `nearest_shelter[]` (adjacent rooms that are primary or secondary shelter). |
| `exits[]` | All emerg_exit-flagged portals and windows across the home, sorted by priority rank. |
| `shelter{}` | `primary[]`, `secondary[]`, `avoid[]` — floor-tagged. Primary = no exterior portals + no windows. Secondary = no exterior portals + has windows. Avoid = has exterior portals. Each entry includes `floor_id`, `floor_name`. |
| `safety_equipment[]` | Items from `safety[]` classified as equipment (fire_extinguisher, first_aid, aed, eyewash). |
| `hazards[]` | Items from `safety[]` with `rating: hazmat` or `type: hazmat`. |
| `likely_occupied[]` | Rooms with lights on or motion/occupancy/presence sensor active. |
| `location{}` | `name` (from `input_text.zenos_household_name`), `address`, `zip_code`, `gps{lat,lon}` (live from `zone.home`). |
| `rally_point` | Rally point string from household profile. |
| `topology_coverage{}` | `total_rooms` (all HA areas), `configured_rooms` (rooms in topology), `sparse_rooms[]` (rooms with no portal or window data), `complete` (bool), `advisory` (populated when sparse rooms exist — lists room names). |

### Scenario Guidance Summary

| Scenario | Action | Priority | Advisory |
|----------|--------|----------|---------|
| `fire` | EVACUATE | exits | Use exits in priority order. Avoid hazard locations. Call 911. Rally at rally_point. |
| `burglar` | SHELTER | shelter | Move to nearest primary shelter. Lock interior doors. Call 911. Do not confront. |
| `weather` | SHELTER | shelter | Lowest-floor interior room. Away from windows. Stay until official all-clear. |
| `medical` | CALL 911 | location | Address for dispatch surfaced. Stay on line with 911. Send someone to front door. |
| `general` | ASSESS | general | Review exits, shelter, and hazards. Call 911 if needed. |

---

## Household Profile

Stored in the household cabinet under key `household_profile`. Written via `mode=set` — no `area=` required.

```
mode=set  address="123 Main St, Springfield, TX 78000"
mode=set  zip_code="78000"
mode=set  rally_point="mailbox at end of driveway"
```

All three fields can be passed in a single call. The write is a non-destructive merge — unspecified fields are preserved.

| Field | Notes |
|-------|-------|
| `address` | Full street address for emergency dispatch. Store what 911 needs. |
| `zip_code` | Postal code. |
| `rally_point` | Human-readable rally point description. Read-back in every `mode=emergency` response. |
| `default_room` | Default area_id written to `household_profile.default_room`. Used as the implied starting area for pathfinding and other tools when no explicit `area=` is given. Set with `mode=set default_room=<area_id>`. |

GPS coordinates are **not** stored — read live from `zone.home` at query time.

---

## mode=room_occupant_prefs — Who's Relevant Here Right Now

"Who's the relevant person for this room right now, guest or household member, and what are their prefs." Used by domain tools (e.g. Kitchen's mealplan_suggest) so a family dinner gets the same allergen flagging a guest stay does.

```
mode=room_occupant_prefs  area=kitchen
```

**Priority chain:**

1. **Guest stay** — checks `zen_dojotools_rolodex mode=active_stay_prefs` for event-shaped guest presence (Twenty CRM `guestPrefs`). If active, this wins.
2. **Household member fallback** — if no active guest, resolves this room's static `occupants[]` assignment against `zen_dojotools_profile_editor`. No name→cabinet index exists for profile_editor's fixed target slots (`user`, `family`, `expansion_1`–`expansion_5`), so occupant name resolution is a bounded scan (max 7 reads per occupant) matching `first_name`/`preferred_name`. Allergens are unioned across all matched occupants (a missed one is a safety issue); `media_prefs` comes from the first occupant matched — a stated simplification, not a hidden guess.
3. **None** — no active guest and no occupant match.

**`vendor_activity`** is independent of the above chain — a vendor being present doesn't change whose meal/music prefs apply, it's an orthogonal caution signal. Computed via `zen_dojotools_rolodex mode=active_appointment` for a vendor/contact mid-appointment in this room right now, and attached to every branch's response (`guest_stay` / `household_member` / `none`). Use it to avoid firing a scene while a vendor's mid-repair.

### Response Shape

| Field | Notes |
|-------|-------|
| `active` | bool — true if a guest or matched household member was found |
| `source` | `guest_stay` \| `household_member` \| `none` |
| `guest_name` | Guest name (guest_stay) or joined occupant names (household_member) |
| `area_id` | Echoed area |
| `guest_prefs` | `{allergens[], media}` — from Twenty (guest_stay) or profile_editor (household_member) |
| `vendor_activity` | `{active, vendor_name, appointment_summary}` — present on every branch |

---

## mode=room_status_set / room_status_get — Housekeeping Status

Room-level housekeeping state — `clean`/`dirty`/`in_service`/`occupied`. **Deliberately decoupled from any guest-stay/reservation lifecycle** — this is HA-local operational state, not a Twenty object, and not part of the Steel Magnolia PMS reservation model. Storage mirrors `room_topology`'s own shape: a dict keyed by `area_id` on the household cabinet, merge-only writes (matches this file's existing non-destructive-merge convention).

```
mode=room_status_set  area=guest_suite_1  room_status=dirty  room_status_source=turnover
mode=room_status_get  area=guest_suite_1
mode=room_status_get                        # all rooms
```

### Fields

| Field | Required | Description |
|-------|----------|--------------|
| `area` | Yes (both modes*) | HA area. Must resolve to a real area. *`room_status_get` may omit `area` to return every room's status. |
| `room_status` | `room_status_set` only | `clean` \| `dirty` \| `in_service` \| `occupied`. |
| `room_status_source` | Optional | What triggered the change: `turnover` \| `manual` \| `autovac`. Default `manual`. |
| `room_status_note` | Optional | Free-text note (e.g. which chore triggered a `dirty` mark). |

### Response Shape

An area that has never had status set reads back as `{status: 'unknown', updated_at: none, source: none, note: ''}` — **explicit absence beats a silent default**, so an unset room never reports falsely as `clean`. `home_overview`'s response also surfaces this per-room under `housekeeping_status`.

---

## Tax / Real-Estate Fields (v5.4.1)

Per-room fields for depreciation and business-use calculations, set via `mode=set`:

| Field | Values | Notes |
|-------|--------|-------|
| `tax_bucket` | `conditioned` \| `conditioned_storage` \| `conditioned_circulation` \| `conditioned_utility` \| `under_roof_porch` \| `under_roof_garage` \| `under_roof_attic` | IRS/appraisal space classification. Feeds the denominator for `zen_codex_finance_depreciation`'s `asset_allocation_*` business-use-percent suggestions — see [Firefly III — Codex Tier](../plugins/firefly_iii.md#codex-tier). |
| `home_office_claimed` | boolean | Whether this room is claimed as a home-office deduction. |
| `parent_area_id` | area_id | Override for area hierarchy where the physical/logical parent isn't derivable from HA's own area-parent relationship. |

All three are optional and additive — omitting them preserves existing values on `mode=set`, same non-destructive merge behavior as the household profile fields above.

---

## KFC Registration (KF6)

`zen_dojotools_room_manager` self-registers its dojo drawer via `mode=kfc_manifest` (`room_manager` component, no seed — pure rollup) — see [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract).

---

## Decisions (KF6.5)

Room Manager is a host for [Oracle](../scripts/zen_dojotools_oracle_readme.md), the decision service (KF6.5 preview, off until the operator turns decision mode on).

- **`resummary_warranted`** binds the summary seed beside the last `room_manager` kata. It scores the drift since the last full summary: 5 or more is `refresh` and under 2 is `keep`, without a model. An area Room Manager doesn't know is `unsupported_scope`, never widened to the whole house. With no prior kata it's `refresh` without a model.
- **Room evidence** also reads the label `bed_occupancy` (an occupied bed sensor counts as a person; an unreadable one is unknown, never empty) and the household's presence model (`zen_presence_room`; names are not sent to the model).
- **`room_occupancy` and `hold_review`** read the room's own v3 room-state sensor (labeled `zen_room_state`, matched by `room_state_room`), with no summary. The raw room state comes back as `observed`, beside the judgment and never replaced by it. A life-safety state (emergency, smoke, leak, trouble) is never judged: `insufficient_evidence`.

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `resummary_warranted` | Does the house's room picture differ enough from the last room summary that a fresh one is warranted? | `keep` / `refresh` (refreshes the `room_manager` kata) | `area=` optional |
| `room_occupancy` | Is one room (area=) occupied, vacant, or is the evidence ambiguous? Read from the room's own state sensor, without the full summary. The raw state comes back as observed, beside the judgment. A life-safety state is never judged. | `occupied` / `vacant` / `ambiguous` (a choice) | `area=` required |
| `hold_review` | Is a room's Hold (area=) expected, or worth a look? A room not in Hold is not_in_hold without a model. The raw state comes back as observed. A life-safety state is never judged. | `expected` / `investigate` / `not_in_hold` | `area=` required |
| `room_status` | One room in one call: is it occupied, is anything wrong, and who is likely there? `decision.results` adds `issue` and `who`, a kind of person and never an identity. A vacant room with nothing open and no signal is settled without a model. | `occupied` / `vacant` / `ambiguous` (a choice) | `area=` required |
| `disturbance` | Would changing the lights or audio in a room disturb someone in it or next to it? Nobody in reach is `clear` and someone asleep in the room is `may_disturb`, without a model. | `may_disturb` / `clear` | `area=` required, `subject=` optional |
| `guest_ready` | Is a room ready for a guest? Dirty, in service or occupied is `not_ready` without a model. | `ready` / `not_ready` | `area=` required, `subject=` optional |
| `event_disposition` | What should happen with a room event? Safety wording or an active safety state is `notify` without a model. Nothing is sent, and mandatory alerts are unaffected. | `notify` / `briefing` / `none` (a choice) | `subject=` required, `area=` optional |

Every template's model question is one `noul` at 0.6 and 0.35 unless the table says it's a choice (the chosen option wins at 0.5 or more). Anything in between, or a missing reading, is `insufficient_evidence`, never a confident answer. Each answer is advice: nothing is changed by a decision.

**Certs:** `zenos.decision.use`, `zenos.decision.component.room_manager` (level 1, declared in the tool's `tool_manifest`) and `zenos.presence.read`, plus the operator's decision switch. Decide through [Oracle](../scripts/zen_dojotools_oracle_readme.md): `zen_dojotools_oracle mode=decide host=room_manager decision_template=<id>`.

Decide through Oracle, never through Room Manager: Room Manager is queued, and Oracle calls back into it to bind. The summary's reduction step leaves a bound decision answer alone.

---
## home_overview — Whole-House Snapshot

Compact by default; pass `extended=true` for the full per-room context and the Lens Bus evidence (`lenses{}`).
Returns everything needed for AI home-state reasoning in a single call.

### Top-Level Fields

| Field | Content |
|-------|---------|
| `home_mode` | Current ZenOS home mode string, from the `zen_home_mode`-labeled entity. |
| `generated` | ISO timestamp of the snapshot. |
| `registered_room_count` | Total rooms in topology. |
| `floor_count` | Distinct floor count. |

### `signal{}` — Pre-synthesized

| Field | Content |
|-------|---------|
| `attention[]` | Fresh alerts < 4 hours old with `age_h`. Items needing action. |
| `stale_alerts[]` | Alerts >= 4 hours old. Informational. |
| `active_rooms[]` | Rooms with lights on or media playing. `{area_id, display_name, lights_on, media}` |
| `open_sensors[]` | Rooms with open doors/windows/locks. `{area_id, display_name, open_count, open[]}` |
| `all_quiet` | `true` if no fresh alerts and `priority_context='clear'` |

### `alerts{}`

`priority_context`, `priority_count`, `highest_urgency`, `active_alerts[]`, `oldest_since`.

### `domain_summaries{}`

Whole-home rollups: `lights{on_total, total}`, `covers{avg_position}`, `media{active_count}`, `climate{temp_min, temp_max}`.

### `maintenance{}`

`battery_count` (sensors below 20%), `alert_count` (active non-idle alerts).

Entities tagged `zen_rm_ignore` are excluded from battery scan and alarm panel discovery.

### `floors[]`

Per-floor grouping of rooms with room_count and rooms[]. Compact (default): rooms[] is the list of room `area_id`s. With `extended=true`: rooms[] holds each room's full context (topo, light, climate, covers, media, task_lists, calendar_entities).

### `weather{}`

Current conditions from the entity labeled `main_weather` (the Weather tool's label; `zen_weather` is still read), or the first available `weather.*`.

| Field | Content |
|-------|---------|
| `available` | `false` if no weather entity found or unavailable |
| `entity_id` | Source entity |
| `condition` | Current condition string |
| `temperature` | Current temperature |
| `humidity` | Current humidity |
| `wind_speed` | Current wind speed |
| `next_hour` | First forecast slot from `forecast` attribute |
| `detail` | `"weather_forecasts MCP — hourly | daily"` — depth call pointer |

### `plant{}`

Top-line physical plant snapshot. For depth, call `zen_dojotools_plant` directly.

| Field | Content |
|-------|---------|
| `live_kw` | Whole-home live draw in kW (null if no entity resolved) |
| `water_gal` | Current water reading in gallons (null if no entity resolved) |
| `detail` | `"zen_dojotools_plant — electric | water | hvac | gas | circuits | validate"` |

Discovery waterfall mirrors Plant Manager: `zen_plant_site_power` → `label:utility_main` → `label:main_panel` *site_power* for power; `zen_plant_water` → `label:water_usage` → `label:droplet` for water. Entities tagged `zen_rm_ignore` are excluded.

### `utility_index{}`

Utility registry from the household cabinet — same data as `zen_dojotools_plant` `utilities` field. Contains provider, contact, and service entry info for electric, gas, water, etc.

### `notices{}` — `include_notices=true`

Active system alerts, HA state, and a pre-built action queue. Default `false` — opt in explicitly.

| Field | Content |
|-------|---------|
| `zen_alerts[]` | Active ZenOS alerts from the kata cabinet |
| `persistent_notifications[]` | Active HA persistent notifications |
| `ha_repairs[]` | Open HA repair issues |
| `postman_dispatches[]` | Postman messages sent in the last hour |
| `action_queue[]` | Pre-built action entries: `{priority, item, tool, call}` — fire directly without additional resolution |

### `presence{}` — `include_presence=true`

Presence tracker block. Default `false` — opt in explicitly.

| Parameter | Values | Effect |
|-----------|--------|--------|
| `include_presence` | `true` / `false` | Include presence block in response |
| `presence_mode` | `filtered` (default) | Return only `hps`-labeled presence trackers — lean, low noise |
| `presence_mode` | `discover` | Return all BPS (Bluetooth/Presence/Sensor) candidates with `hint` (phone/wearable/mobile_tag/appliance/tablet/unknown) and `suggest` (whether to add `hps` label) — use to guide initial labeling |

Apply `hps` label to phone and wearable device trackers to enroll them in filtered mode.

### `confident_presence{}` — always on, no flag needed

High-confidence current-room lookup. Unlike `presence{}`
above (a raw BPS device-discovery scan, opt-in because it's comparatively
expensive), this only reads however many entities carry the
`zen_presence_room` label — cheap enough to include on every
`home_overview` call by default.

Person-keyed dict, one entry per person who resolves to a real HA
`person.*` entity **and** is currently `home`:

```json
"confident_presence": {
  "person_a": {"room": "garage", "confidence": "medium", "source": "bayesian", "entity": "sensor.person_a_confident_room"},
  "person_b": {"room": "unknown", "confidence": "low", "source": "last_confident_fallback", "entity": "sensor.person_b_confident_room"}
}
```

| Field | Meaning |
|-------|---------|
| `room` | Room slug (matches `room_topology` keys) or `unknown` |
| `confidence` | `high` / `medium` / `low` |
| `source` | `bayesian` (a live Bayesian sensor cleared threshold) or `last_confident_fallback` (no sensor currently confident — falling back to the last known room) |
| `entity` | The underlying `zen_presence_room`-labeled sensor |
| `reason`, `input_room`, `sub_zone` | (5.35.7) Read from the sensor's own attributes when it carries them, `unknown` when it doesn't. `sub_zone` is the finer position inside the room. |

**Reported, not confirmed (5.35.7).** A presence sensor whose own state is unknown or unavailable, but whose `input_room` attribute names a room and whose `input_reason` is `active`, gives that room a `presence_reported` entry in its room evidence: confidence `reported`, a `reason` and a `sub_zone`, and no names. It is evidence only. The occupancy shortcut still needs a live Bayesian source at high confidence, so a reported room settles nothing by itself. Without those attributes nothing new appears.

Untracked people (no `person.*` entity) and tracked-but-away people are
simply **absent** from the dict — not shown with a null/unknown entry.

This field is deliberately opaque to whatever implementation populates
the `zen_presence_room`-labeled sensors it reads — any install
satisfying the label contract (state = room slug, `attributes.confidence`,
`attributes.source`; optionally `reason`, `input_room`, `input_reason` and `sub_zone`) is picked up automatically, no code change needed
here. Same data is also available reverse
(who's in room X) via the Lens Bus `presence` provider's `area_id` anchor
— see `library/lenses.md`.

---

## zen_rm_ignore Label

Tag any entity with `zen_rm_ignore` to suppress it from all `home_overview` discovery passes:

- Battery scan (`battery_count` rollup)
- Alarm panel discovery (`_ho_security`)
- Plant snapshot (`_ho_plant` — power + water waterfalls)

Useful for entities that exist and are functional but should not appear in whole-home rollups — test sensors, duplicate meters, auxiliary devices that would skew aggregates.

The ignore list is read once at `home_overview` start and applied uniformly via `reject('in', _rm_ignored)` filters.

**Areas too (5.35.9).** The same label on an AREA tells Room Manager to leave that area out of `setup_coverage`: the counts, `areas_total`, the `incomplete` list, the color and `next_step`. Use it for virtual areas and anywhere that will never be a managed room. The areas are listed under `ignored` (area_id, name) with `ignored_count`, in `setup_coverage`, the `home_overview` health block and `sensor.zen_room_manager_health`. Home Assistant's own area and entity visibility is untouched, and an unlabeled incomplete area is still flagged. The label must exist in Home Assistant; remove it from an area and the area counts again.

---

## mode=utility — Utility Index

Read and write utility provider info for the home. Data is stored in the household cabinet under `utility_index` and injected into every `zen_dojotools_plant` response.

```
mode=utility  utility_action=set  utility_type=electric
  utility_name="CPS Energy"
  emerg_phone="1-800-555-0100"
  emerg_cutoff_loc="main panel, breaker 1"
  service_entry_loc="south wall of garage"
```

| Parameter | Notes |
|-----------|-------|
| `utility_action` | `list` (default) \| `get` \| `set` \| `delete` |
| `utility_type` | `electric` \| `gas` \| `water` \| any string key |
| `utility_name` | Provider name |
| `emerg_phone` | Emergency line for outages |
| `emerg_email` | Emergency contact email |
| `emerg_cutoff_loc` | Physical location of shutoff (main breaker, valve, etc.) |
| `service_entry_loc` | Where the utility enters the home |
| `utility_notes` | Free-form notes |

`utility_action=list` returns the full `utility_index{}`. `get` returns a single entry by type.

---

## Domain Routing

`mode=get` returns `domain_routing{}` telling downstream tools where to route intents:

| Domain | Tool | Notes |
|--------|------|-------|
| `lighting` | `zen_dojotools_lights` | Pass `area_id`. Reads adjacency for bleed-aware scenes. |
| `media` | `zen_dojotools_media_manager` | Pass `area_id` or area name. |
| `climate` | `zen_dojotools_climate` | Pass `area_id`. `spatial.area_sqm` provides thermal load context. |
| `spa` | `zen_dojotools_spamaster` | Present only if `spa_climate` entity detected in area. All spa intents. |
| `egress` | *(inline)* | Filter `exits[]` from get response. `drop_ft=0` = ground safe. `emerg_exit=true` = evacuation route. |
| `occupant_profile` | `zen_dojotools_profile_editor` | `occupants[]` names → `mode=read` to load persona. |
| `grocy` | `zen_dojotools_inventory` | `spatial.grocy_location_id` is the anchor. |
| `chores` | *(context slice)* | `context_slices=+chores` — chore_actions{execute, edit, add} included at context level |
| `tasks` | *(context slice)* | `context_slices=+tasks` — task_actions{complete, edit, add} included per list |
| `calendar` | *(context slice)* | `context_slices=+calendar` |

---

## Index / `+rm` Pipeline

When `zen_dojotools_index` is called with `output_fields=+rm`, Room Manager context is injected per entity:

- `room_context`: topology + live slices for the entity's area (topo, light, climate, covers, media, grocy anchor)
- `domain_context.room_manager[area_id]`: same context keyed by area_id for cross-area reasoning

This enables the Index → Inspect → Room Manager pipeline: a single Index call surfaces spatially-aware entity context for any area in the home.

---

## Transmission Reference Values

| Portal type | `sound_tx` | `light_tx` |
|-------------|-----------|-----------|
| Open archway | 0.85 | 0.80 |
| Door (open) | 0.70 | 0.70 |
| Door (closed, hollow-core) | 0.40 | 0.02 |
| Door (closed, solid-core) | 0.15 | 0.02 |
| Glass door (closed) | 0.30 | 0.55 |

| Boundary type | `sound_tx` | `light_tx` |
|--------------|-----------|-----------|
| Standard drywall | 0.20 | 0.00 |
| Soundproofed wall | 0.05 | 0.00 |
| Floor/ceiling (concrete) | 0.10 | 0.00 |
| Glass partition | 0.40 | 0.70 |

These are reference values — set what matches your actual build.

---

## Identity Gate (2026-08-16)

Room Manager joins the gated tools. All ~35 modes were surveyed; read stays fully open (matches the universal convention every other gated tool already follows — the cert boundary only ever sits at write/actuation, never read). Two certifications cover the entire write surface, both cert-only (no live-ack tier) and `cert_scope`-deny hard-blocked, same shared `cert_scope_check` mechanism as every other gated tool:

- **`zenos.spatial.room_topology_edit`** — structural edits: `set`, `setup`, `area_create`, `area_update`, `link`, `unlink`, `boundary_link`, `boundary_unlink`, `room_zone_set`, `room_zone_remove`, `landmark_set`, `landmark_remove` (level 1). `area_delete` requires level 2 — the existing per-cert graduated `max_level` mechanism, not a third cert class.
- **`zenos.room.behavior_control`** — `room_status_set`, `roomstate_enable`, `reflex_enable`, `reflex_dry_run`, `wasp_enable`, `reflex_wire` (area= write), and `room_control_set` writes **except** setting Paused itself (stays open — same "increasing safety never needs permission" asymmetry the pre-existing unpause gate already established) and the unpause path itself (untouched, its own separate gate — see the operator's manual, Section 5).

`zenos.room.control_override` (the pre-existing unpause gate) is additive, not replaced by these two. `scene_stage` (a thin delegate to ZenLux) gates there instead — see `components/zenlux.md`. `room_occupant_prefs` is pure read despite the name and was deliberately excluded from both new certs.

Grant either via `zen_dojotools_persona_editor mode=cert_req_grant cert_component=zenos.spatial.room_topology_edit` (or `zenos.room.behavior_control`). See the [Security & Certification System operator manual](../getting_started/security_certification_manual.md) for the full model.

## Room wake (wake_arm)

`mode=wake_arm area=<area_id>` arms a room for its next wake alarm; `wake_armed=false` disarms, and omitting it reads the state. Armed, the room fades into its `home_wake` scene, then disarms. An alarm on a device in the room needs no arming. The first arm creates `input_boolean.<area_id>_wake_armed` (labelled `zen_wake_armed`) through Ectoplasm, which needs Spook and its registry certificate on top of `zenos.room.behavior_control`. Full rules: the wake lights section of the Utilities readme.

## Spatial Reads

`mode=room_zones` lists a room's sub-zones. `mode=room_refresh area=` re-renders one room's sensor, for
checking a change without refreshing the whole house.
