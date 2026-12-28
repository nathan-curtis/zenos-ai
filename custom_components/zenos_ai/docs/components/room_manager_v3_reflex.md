# ZenOS-AI Room Manager v3 & REFLEX

**Version:** rev 6 (2026-08-24) — `room_signal_fire` (evidence-simulating manual mode), `presence_hold` tier, `entertaining_cascade_enable`/`_check`, cascade redesign (child-engaged retired, child_emergency/child_paused cascade unconditionally), `zenos.room.control_override` restored as its own distinct unpause cert, per-state sensor icons, real fixes to the wasp self-latch/`asleep_hold`/`child_release` and several `room_control_set` race conditions. Same-day follow-ups: `asleep_hold` extended to the redundant-timer "held for any reason" guard in `zen_room_manager_dispatch.yaml`; a bounded 8s wall-clock bridge on `_child_occ_hi` closes the dark-flash-then-scene gap between a child's real state change and `child_release`'s compensating burnout timer; new `child_cascade_arm` trigger/action pair (mirrors `child_release`) cancels a grandparent's own stale local `room_timer` the moment a child starts cascade-sustaining it, same redundant-timer class as wasp/asleep_hold, single-hop by construction so it stays portable to any cascade depth. Previous: rev 5 (2026-08-08) — `room_control_manager` isolation, wasp-hold rewrite, entertaining/guest hold, asleep window
**Files:** `blueprints/template/zenos/room_state.yaml`, `packages/zenos_ai/room_manager_v3/zen_room_manager_dispatch.yaml`
**Codename:** REFLEX

---

## Overview

Room Manager v3 is the live, per-room occupancy/activity state engine.
REFLEX is the reactive layer riding on top of it. Together they answer
**"what is this room doing right now, and what should happen because of
it"** — a different question from `zen_dojotools_room_manager` (RoomReg,
see [room_manager.md](room_manager.md)), which answers "what is this room,
physically, and how does it connect to the house."

The engine itself — the cascade/decay/timer logic that decides what
`sensor.<room>_state` reads right now — runs entirely as one Home
Assistant automation and one script, reacting to real signals in real
time; there's no MCP call that computes a room's state, only ones that
read or configure it. Setup, diagnostics, and REFLEX scene-wiring ARE
chat-callable, through `zen_dojotools_room_manager`'s v3-adjacent modes
(`label_discover`, `trigger_audit`, `coverage_map`, `wasp_enable`,
`roomstate_enable`, `reflex_enable`, `reflex_dry_run`, `reflex_wire`,
`room_signal_fire`, `entertaining_cascade_enable`, `entertaining_cascade_check`) —
see [Coverage & Diagnostics](#coverage--diagnostics) and
[Wiring REFLEX Scenes](#wiring-reflex-scenes) below. Operators interact
with the live engine through:

- The room's `room_control_manager` select (`Auto` / `Paused` / `Automation` / `Cleaning` / `Asleep` / `Occupied` / `Engaged` / `Hold` / `Vacant`) — cabinet-backed, fully isolated from the legacy `room_control` select that Node-RED still owns
- HA Labels (Settings → Labels) — every opt-in feature is a label, not a config field
- `sensor.<room>_state` — the read surface, one per deployed room

For the full architectural treatment (cascade design, event bus, the
consolidation history), see [Architecture Ch. 25](../architecture/25_room_manager_v3.md).
For the plain-language walkthrough, see the [Room Manager Operator's Manual](../getting_started/room_manager_operators_manual.md).

---

## The One Automation, The One Script

| Entity | Role |
|---|---|
| `automation.zenos_room_manager_dispatch` | Every trigger (motion, media, locks, timers, resync events) in one automation, `mode: parallel`, branched internally by `trigger.id` |
| `script.zen_reflex_controller` | Mode-dispatched helper script: `signal_dispatch` \| `room_timer_reconcile` \| `cleaning_control_resync` \| `control_burnout_resync` \| `self_label_resync` |

Both are entirely label/naming-convention driven — deploying a new room
never requires touching either file.

---

## Deploying a New Room

1. **Declare helpers in the room's package file** (only what you want — every one of these is optional):
   ```yaml
   timer:
     <room>_room_timer:
       # THE shared clock. One timer backs decay for occupied, engaged,
       # AND asleep — room_timer_class (below) says which tier currently
       # owns it. Skip this and all three tiers become live-signal-only,
       # no grace period (a safe, simpler default, not a broken one).
       name: "<Room> Room Timer"
     <room>_control_burnout:
       # Safety net only. If room_control_manager is set to Automation
       # and nobody releases it before this timer expires, it snaps
       # back to Auto by itself. No effect on anything else.
       name: "<Room> Control Burnout"
     <room>_tv_sleep_timer:
       # Backs the opt-in TV Sleep Timer construct (Section 6 of the
       # operator's manual) — counts down while Asleep + media playing.
       name: "<Room> TV Sleep Timer"
   input_number:
     <room>_asleep_minutes:
       # Per-room override of the shared clock's asleep-class duration
       # (system default is 8h/480min). Only matters if room_timer is
       # also declared — this is what room_timer_class=asleep decays
       # against instead of the global default.
       name: "<Room> Asleep Timeout"
       min: 1
       max: 720
       initial: 30
   input_select:
     <room>_room_timer_class:
       # Paired with room_timer above — records which of the three
       # decay-backed tiers currently owns the shared clock. The
       # dispatch script is the only writer; you never set this by hand.
       name: "<Room> Room Timer Class"
       options: [occupied, engaged, asleep]
       initial: occupied
   ```

   **`room_control_manager` (the manual-override select) needs its own
   declaration** — it's a template `select`, not an `input_select` helper
   like the legacy `room_control` it replaced (see §22 "Full Disconnect"
   for why the swap happened). Its state comes from the household
   cabinet (found by its `Zen Household Cabinet` label), not from HA's own
   entity storage, and picking an option doesn't set the state directly: it
   calls `room_control_set`, which does the write. The `template:` item has
   its own trigger, so the select re-reads whenever the household cabinet
   changes or Home Assistant starts. The options list is where the "Hold can
   only exit to these five values" rule is enforced: while the current value
   is `Hold` the select offers only Hold, Auto, Vacant, Paused and Asleep.
   `room_control_set` itself only checks that the value is one of the nine
   valid states:
   ```yaml
   template:
     - trigger:
         - trigger: state
           entity_id: sensor.zenos_default_household_cabinet
         - trigger: homeassistant
           event: start
       select:
         - name: "<Room Title> Control Manager"
           unique_id: <room>_control_manager_cab_select
           icon: mdi:tune
           state: >-
             {%- import 'zenos_ai/zenos_cabinets.jinja' as CABS -%}
             {%- set _hh = label_entities('Zen Household Cabinet') | select('match', 'sensor\\.') | list | first | default('', true) -%}
             {{ CABS.cabinet_drawer_value_mounted(_hh, 'room_control/<room>', 'Auto') | from_json if _hh != '' else 'Auto' }}
           options: >-
             {%- import 'zenos_ai/zenos_cabinets.jinja' as CABS -%}
             {%- set _hh = label_entities('Zen Household Cabinet') | select('match', 'sensor\\.') | list | first | default('', true) -%}
             {%- set _rcm_cur = CABS.cabinet_drawer_value_mounted(_hh, 'room_control/<room>', 'Auto') | from_json if _hh != '' else 'Auto' -%}
             {%- if _rcm_cur == 'Hold' -%}
               {{ ['Hold', 'Auto', 'Vacant', 'Paused', 'Asleep'] }}
             {%- else -%}
               {{ ['Auto', 'Vacant', 'Occupied', 'Engaged', 'Asleep', 'Hold', 'Paused', 'Automation', 'Cleaning'] }}
             {%- endif -%}
           select_option:
             - action: script.zen_dojotools_room_manager
               data:
                 mode: room_control_set
                 area: <room>
                 room_control_state: "{{ option }}"
                 caller_token: "<room>_control_manager_select"
   ```
   Then tag the entity itself with two labels: `room_control_manager` and
   the room's own label (same as everything else in this system). The
   `<room>_control_manager_cab` unique_id suffix matters — reusing the
   legacy select's `unique_id` silently blocks re-registration in the
   entity registry (see the orphaned-registry note in the
   [Steel Magnolia release notes](../releases/steel_magnolia.md)).

   <!-- ART (optional): control_flow_map.png — retro "level map"
        restyling of the Mermaid diagram below: small sprite icons
        (hand, joystick, mail envelope, filing cabinet, TV screen)
        connected by a dotted path like an 8-bit overworld map.
        Suggested size: ~500x200px, a companion beside the Mermaid
        diagram, not a replacement — keep the real diagram as the
        authoritative one. -->

   ```mermaid
   sequenceDiagram
       participant You as Human / AI
       participant Select as select.<room>_control_manager
       participant RM as zen_dojotools_room_manager<br/>mode=room_control_set
       participant Cabinet as Household Cabinet<br/>key: room_control/<area>
       participant Sensor as sensor.<room>_state

       You->>Select: pick "Asleep"
       Select->>RM: select_option calls room_control_set<br/>{area, room_control_state}
       RM->>RM: validate the value, check the cert,<br/>live ack to clear Paused
       RM->>Cabinet: write the room's own key
       RM->>Sensor: zen_room_refresh {room}
       Sensor-->>Sensor: manual override tier wins,<br/>state = asleep
   ```
   The select never writes its own state — it only ever asks. Everything
   that actually changes state goes through
   `zen_dojotools_room_manager mode=room_control_set`, the one choke point.
   It validates the value, and it requires `zenos.room.behavior_control` for
   every write of a value other than Paused. Clearing a room out of Paused
   additionally needs a live acknowledgement and `zenos.room.control_override`;
   both are required. It writes the room's own `room_control/<area>` key (a
   per-room key, so two writes never race over one shared drawer) and then
   fires `zen_room_refresh` so the sensor recomputes at once. The older
   path, a `zen_event` of kind `room_control_request` handled by the dispatch
   automation, is no longer what shipped room files use.

2. **Deploy the state sensor** via the shared template blueprint:
   ```yaml
   template:
     - use_blueprint:
         path: zenos/room_state.yaml
         input:
           room: <room>
           friendly_name: "<Room Title> Room State"
           unique_id: <room>_room_state_v3
           trigger_entities:
             - <every entity this room's cascade reads — see below>
   ```
   Signals of the covered classes (`motion`, `occupied`, `bed_occupancy`,
   `engaged`, `wasp_door`, `window`, `garage_door` and window coverings) are
   matched automatically: the sensor has purpose triggers scoped by the
   room's own label, so they need no entry here. `trigger_entities` is the
   list for everything else, and a class outside the covered set will not
   cause the sensor to re-evaluate unless it is listed: `asleep`,
   `asleep_hold`, `hold`, the latches, `hvac_vent`, `vent_temperature`,
   `zone_presence`, the room timer, the control select, `entertaining_hold`,
   `guest_hold`, `autosleep_schedule`, and every duration input_number you
   declared in step 1. (Home Assistant's state trigger cannot take a label,
   which is why those still need a literal list.) `zen_dojotools_room_manager
   mode=trigger_audit` shows which is which for a room.

3. **Apply labels.** This is the entire "configuration" surface:

| Label | Applied to | Effect |
|---|---|---|
| `<room>` (matches area_id) | The state sensor + every helper | Ties everything to this room. Auto-applied to the sensor by `self_label_resync` on next resync; helpers need it too. |
| `zen_room_state` | The state sensor | Marks it as the room's authoritative state sensor — auto-applied by `self_label_resync`, which finds each live sensor by its `room_state_room` attribute, whatever it's named. It also takes the label back from a dead leftover: an unavailable entity with no `room_state_room` whose room has a live sensor (only that label; room labels and registry rows stay). |
| `motion` | Motion binary_sensor(s) | Drives `occupied`; motion *edges* also drive nightlight while asleep |
| `occupied` | Presence binary_sensor(s) | Drives `occupied` |
| `engaged` | media_player(s), monitored docks | Drives `engaged` on start; on stop, arms the shared timer's engaged→occupied decay |
| `asleep` / `bed_occupancy` | Sleep-detection sensor(s) | Drives `asleep` |
| `hold` | Any binary_sensor/cover | Resolves the room to `hold` while true, no clock, instant fall-through on close ("fridge door mode") |
| `wasp_door` | A door contact sensor | Real wasp-in-a-box, a latch — see [Architecture §25.7](../architecture/25_room_manager_v3.md) for the full formula. Motion/occupancy live AND every `wasp_door` for the room reads closed → `hold`, and the room stays held after presence stops, because nobody has left through a door. Any `wasp_door` opening clears it (then a short blind period, `wasp_blind_seconds`, default 5 s, before it can set again); a manual override clears it too; it never clears on a timeout. Requires the room-level `wasp_enabled` opt-in. |
| `wasp_enabled` | The room's Area, OR any entity carrying the room's label | Room-level opt-in gate — a room needs this AND at least one `wasp_door`-tagged entity before `hold` can ever fire from wasp. Deliberately opt-in: a room connected by an open archway instead of a real door (no way to distinguish "someone's inside with the door shut" from "there is no door") would misfire constantly if wasp were on by default. Read/write via `zen_dojotools_room_manager mode=wasp_enable area=<room>` — omit `wasp_room_enabled=` to read, pass `true`/`false` to write. |
| `smoke` / `carbon_monoxide` / `moisture` / `siren` | Detector entities | Arms `emergency_latch` — human/agent ack-only clear |
| `vibration` | Any binary_sensor with a `vibration.detected`/`vibration.cleared` event source | Purpose-neutral by design — this label alone only makes the dispatch resync promptly on vibration edges. To actually feed `occupied`/`engaged`, ALSO apply that label to the same entity (works today with zero code change: `_occ_source_ents`/`_engaged_source_ents` already treat any labeled entity's `on` state as truthy). See `zen_room_manager_dispatch.yaml` ~L590-606. |
| `vibration_completion` | Any `vibration`-labeled entity, opt-in | Enables the anomaly-gated "load complete" detector (`zen_room_manager_vibration_completion.yaml`) — 20-minute minimum sustained-run duration before a completion is considered genuine, mirrors `washing_machine.yaml`'s real cycle-duration gate. Emits `zen_dojotools_event_emitter` (`kind: vibration_load_complete`) on genuine completion. State tracked per-entity in the household cabinet drawer `vibration_tracking`, not a dedicated helper — nothing to create beyond the label. **Only entry in this table that needs no room_state sensor at all** — standalone, works pre-Step-3. |
| `ext_lock` | Exterior lock entities | Live read, no dispatch/timer involved — `room_state.yaml` L388/853-855 computes `ext_unlocked_active` (bool), `ext_unlocked_count`, `ext_lock_count` directly off `label_entities('ext_lock') \| intersect(_room_ents)` on every render. Act on a room's locks via `zen_dojotools_locks` (new, v1.0.0) — `mode=set room=<room> action=lock\|unlock` targets every lock in an area via `area_entities()`, no label required for the action tool itself (only the room_state aggregate needs the label). |
| ~~`privacy_door`~~ | — | **Dead, as of 2026-08-15.** Used to try to `input_boolean.turn_on/off` the triggering lock entity itself (wrong domain, silently failed) via `zen_room_manager_dispatch.yaml` L138-142 — removed rather than left broken. `room_state.yaml` never consumed it either. If you find this label on a real entity, retag it `ext_lock`. |
| `room_control_manager` | The room's control select | Enables `Paused`/`Automation`/`Cleaning`/manual-tier overrides. Zero shared entity/label/code path with legacy `room_control`. |
| `room_timer` + `room_timer_class` | Timer + paired select | Enables decay-backed occupied/engaged/asleep — one shared clock for all three. `asleep` class default is 8h (was 30m). **Stale-class self-heal:** a plain hold-release deliberately doesn't restart an `asleep` timer, which can leave the stored `room_timer_class` stuck on `asleep` with the timer cancelled; the motion and door arm gates would then silently never re-arm. On the next motion/door event, if the room isn't wasp-latching, isn't genuinely held/asleep per its **live** state sensor, and its timer is idle, the dispatcher resets the stale class to `''` first, so that same event arms normally. |
| `entertaining_hold` | `input_boolean.zen_entertaining` + the room's own label | Opt-in per room. Outranks `engaged`/`occupied`/`vacant`, outranked by `asleep`/manual override/emergency. |
| `guest_hold` | `input_boolean.zen_guest_mode` + the room's own label | Same tier/ranking as `entertaining_hold`, independent source. |
| `presence_hold` | A continuous-presence (mmWave, not PIR motion) sensor + the room's own label | Same tier/ranking as `entertaining_hold`/`guest_hold`, independent source. Like the generic `hold` label, it resolves to the literal `hold` state. |
| `autosleep_disable` | Any entity carrying the room's label | Kills automatic asleep-firing for this room entirely. Manual `room_control_manager` "Asleep" pick is unaffected. |
| `asleep_window_disable` | Any entity carrying the room's label | Keeps autosleep active but removes the night→wake window gate. |
| `autosleep_schedule` | A truthy-resolving entity (`input_boolean`/`switch`/`binary_sensor`, or `calendar`/`schedule.*`) + the room's own label | Authoritative override of the night→wake window — **replaces** the clock check entirely for that room rather than OR'ing with it. `asleep_window_disable` still outranks it if a room somehow carries both. For non-standard schedules (shift work, etc.) — see the operator's manual §6. |
| `asleep_hold` | A truthy-resolving entity + the room's own label | Forces the room to `asleep` directly while true — zero clock, zero trigger signal or window check needed. Structurally identical to `entertaining_hold`/`guest_hold` but feeds `asleep` instead of `hold`. Clears the instant the entity goes false, or a manual `room_control_manager` override. |
| `emergency_latch` | input_boolean | Enables the `emergency` tier |
| `nap_latch` / `nap_minutes` / `asleep_minutes` | input_boolean / input_number | Shortens asleep decay while the nap latch is on |
| `nightlight_timer` | Timer | Enables the nightlight construct (motion edge while asleep). See [the nightlight](#wiring-reflex-scenes) |
| `control_burnout` | Timer | Auto-reverts `room_control_manager` out of `Automation` if not released in time |
| `vent_fan` | fan/switch entity | Enables occupancy-driven auto on/off |
| `scene_<tier>` (e.g. `scene_occupied`, `scene_asleep`) | Scenes | REFLEX Stage 2 fires these on real transitions |
| `zen_rm_ignore` | Any entity | Suppresses from whole-home rollups (shared with RoomReg's `home_overview`) |

4. **Naming-convention-only helpers** (no label needed — existence check is the opt-in):

| Entity | Convention | Feature |
|---|---|---|
| `timer.<room>_tv_sleep_timer` | fixed; `self_label_resync` gives it the `tv_sleep_timer` label, which its expiry fires from | TV Sleep Timer |
| `input_number.<room>_tv_sleep_minutes` | fixed | TV Sleep Timer duration |
| `input_number.<room>_fan_delay_minutes` | fixed | Vent Fan on-delay |
| `input_number.<room>_fan_min_runtime_seconds` | fixed | Vent Fan min-runtime before off |

5. **Fire a resync** (or just wait for HA to restart / for `zen_resolver_refresh`
   to fire naturally): `zen_dojotools_systemtools mode=zen_resolver_refresh`.
   This runs all four resync passes, including self-labeling — a brand new
   room's helpers get their labels applied automatically as long as they
   follow the naming conventions above, no manual tagging required for the
   sensor itself. Self-labeling creates any label that doesn't exist yet
   (the room's own label, `zen_room_state`, a helper class label) before
   applying it. The cleaning resync dispatches at most one stuck room to
   AutoVac per pass; any others wait for the next pass.

6. **Reload and verify:**
   ```
   zen_dojotools_systemtools mode=ha_config_check
   zen_dojotools_systemtools mode=ha_reload_templates
   zen_dojotools_systemtools mode=ha_reload_template_entities
   zen_dojotools_systemtools mode=ha_reload_automations
   zen_dojotools_systemtools mode=ha_reload_scripts
   ```
   In that order. From 2027.1.0 the shared scene and timer rules are Jinja
   macros in `room_manager_helpers.jinja`, so a templates reload comes first;
   the template entities reload re-renders the room-state sensors (the
   blueprint), then automations (the dispatcher), then scripts.
   Then check `sensor.<room>_state` — it should read `vacant` (or the
   correct live tier) with all attributes populated.

---

## Reading Room State

```
GetLiveContext, or:
states.sensor.<room>_state
```

| Attribute | Meaning |
|---|---|
| `state` | The resolved tier — see cascade order below |
| `engaged_active` / `occupied_active` / `asleep_active` / `checking_active` | Always true/false, never null |
| `*_last_trigger` | `{entity_id, friendly_name, entity_name, device_name, last_changed}` (`friendly_name` is legacy) or a timer-decay reason — why this tier is (or isn't) true |
| `emergency_active` / `paused_active` / `automation_active` / `cleaning_active` | `null` if this room has no `room_control_manager`/`emergency_latch` at all — distinct from `false` |
| `room_control_entity` / `room_control_state` | The override select and its current value |
| `room_timer_entity` / `room_timer_state` / `room_timer_class` | The shared clock's current status |
| `zone_presence` | Sub-zone dict (e.g. Aqara FP2 desk/bench zones), `null` if unused |
| `child_rooms` / `child_occupied` / `child_emergency` / `child_paused` | Present only when this room has children configured. `child_engaged` was retired 2026-08-23 — the child-Engaged→parent-Engaged cascade tier was collapsed into `child_occupied` (see cascade order below); `child_emergency`/`child_paused` are new, cascade all the way up regardless of the ensuite-cascade toggle. |
| `last_trigger` | Top-level "why is `state` what it is right now" |
| `room_state_room` | The room this sensor resolves (2026.11.0). The blueprint finds its own sensor by this attribute, not by its display name; the name is only used on the first render, before the attribute exists. |

### Cascade order (highest wins)

```
emergency (or child-emergency) > child-paused >
manual override (any room_control_manager value, Paused included) > asleep >
hold (wasp / entertaining / guest / presence / hold entity) > engaged >
occupied (or child-occupied) > vacant
```

**Updated 2026-08-23.** Two real changes from the previous ladder:
- **`emergency`/`paused` now cascade from a child room regardless of the
  ensuite-cascade toggle** — `child_emergency`/`child_paused` are checked
  ahead of everything below them, including a sleeping parent, and are
  never gated by `_child_link_disabled`. A smoke alarm or a Paused child
  is visible at every parent/grandparent automatically.
- **`child-engaged` no longer exists as its own cascade tier.** A child
  room being non-vacant/non-paused (occupied, engaged, asleep, held,
  whatever) now only ever holds the parent at `occupied`, via
  `child_occupied` — a subroom in active use implies the parent space is
  occupied, not that the parent itself is Engaged. De-escalation is now
  always a single step (occupied → vacant), never two.

Hold ranks above engaged, because hold is a superset of engaged. A child
that is `unknown`, `unavailable` or missing counts for nothing, and a
releasing child keeps its parent `occupied` for an 8 second bridge before
the parent re-renders.


---

## Setting State Manually — `room_control_set` vs `room_signal_fire`

Two different `zen_dojotools_room_manager` modes write to a room, and
they're not interchangeable:

- **`room_control_set`** writes a **persistent override** to
  `room_topology[area].room_control` — right for `Hold`/`Paused`/etc,
  genuinely indefinite states that shouldn't decay. `Auto` clears it back
  to live cascade.
- **`room_signal_fire`** (new 2026-08-22/23) **simulates real evidence**
  instead — `signal_class=vacant|occupied|engaged|asleep` arms (or, for
  `vacant`, cancels) the room's own `room_timer`/`room_timer_class`
  exactly the way a real motion/media event would, and decays normally
  per that room's `occupied_minutes`/`engaged_minutes`/`asleep_minutes`
  labels. No persistent pin. This is what the dashboard's per-state
  buttons use — a casual "yes I'm here right now" tap should behave like
  real evidence, not an indefinite override.
- A `signal_class=vacant` fire against a room currently in `Hold` clears
  the Hold first (Hold is casual, yields to any evidence tap, no ack).
  Against a room in `Paused`, the same call requires the same
  mandatory live ack described below — Paused is never casually
  breakable, regardless of which mode is used to try.

**A pause never lifts itself.** Nothing in the system clears `Paused` on its own, not motion, not a refresh and not a restart. Only a person does, by setting the room to another value through the gate below.

**Clearing `Paused` — the unpause gate.** Setting `Paused` is open to any
agent, no friction (raising a safety flag never needs permission).
Clearing a room OUT of Paused (via either mode above) always requires a
fresh live household-admin ack, every single call, UNLESS the caller
holds a scoped `zenos.room.control_override` cert naming that exact
`area_id`. This is a real, code-enforced gate — see
`components/room_manager.md`'s certs section — not merely a documented
convention. `zenos.room.control_override` is deliberately its own distinct
cert, separate from the broader `zenos.room.behavior_control` cert that gates
every other non-Paused write; holding `zenos.room.behavior_control` alone does
not grant the unpause exemption.

## Entertaining Cascade (opt-in, default off)

`entertaining_cascade_enable` (read/write, cert-gated) and
`entertaining_cascade_check` (system-invoked, ungated) — when enabled,
`input_boolean.zen_entertaining` turning on also turns on
`input_boolean.zen_guest_mode` automatically, via a companion automation
watching that toggle. Off by default; nothing changes for anyone until
explicitly enabled per-household via `mode=entertaining_cascade_enable
entertaining_cascade_enabled=true`.

---

## Coverage & Diagnostics

Two `zen_dojotools_room_manager` modes audit a room's real wiring against
what it's actually labeled to have, both `area=` optional (omit for a
whole-home rollup) and both advisory-only — neither ever auto-applies
anything, `confirm_action` has no effect on either:

**`trigger_audit`** — per-class `tagged_wired` vs `tagged_gap`. Separates
classes covered by a purpose-trigger platform (motion, occupied,
bed_occupancy, engaged, wasp_door, window, garage_door and window
coverings — matched automatically via `target: label_id`, no explicit
listing needed) from classes that still require the entity to
be listed in `trigger_entities` by hand for the sensor to react to it.

**`coverage_map`** — the unified room-readiness view: `label_discover`'s
untagged-candidate scan + `trigger_audit`'s gaps + a `needs_helper` check
(a feature's label exists but its helper doesn't — e.g. `room_timer_class`
tagged with no paired `timer.<room>_room_timer`) + `wasp_room_enabled`
status + a `verify_domain_mismatch` flag (an entity's `device_class`
doesn't match what its label implies — advisory only, several real
device_classes are intentionally repurposed, e.g. `sensor.garage_bearing`
carrying `garage_door` for autoclose direction logic despite not being a
`binary_sensor`). Run this first when checking whether a room is actually
ready, rather than reasoning about it from the label list alone.

---

## Wiring REFLEX Scenes

REFLEX turns a `room_state.yaml` transition into a scene. Two label axes,
applied to the scene entity itself:

| Label | Meaning |
|---|---|
| `scene_<state>` | Which tier this scene fires for — `scene_vacant`, `scene_occupied`, `scene_engaged`, `scene_asleep`, `scene_paused`, `scene_automation`, `scene_cleaning`, `scene_emergency` |
| `<room>` | The room's own label — same one every other v3 signal is tagged with |
| `<home_mode_daypart>` (optional) | `home_wake` / `home_morning` / `home` / `home_evening` / `night` / `night_late` — reused directly from `zen_home_mode`'s own labels, no separate taxonomy. Omit for an any-daypart fallback. |

**Resolution** (2027.1.0): one shared rule, `rm_reflex_scene` in `room_manager_helpers.jinja`, picks the scene. The dispatch, ZenLux `reflex_sync` and Room Manager's `reflex_wire` matrix and `reflex_last_fired` all call it, so the scene that fires and the scene the readout shows cannot disagree. The rule: the scene tagged `scene_<state>` + the room + the daypart; else the scene tagged `scene_<state>` + the room with no daypart tag (any such scene if every one carries a daypart); else the same two steps for the state it inherits from. A home mode that is not one of the six daypart labels is the no-daypart case.

**Inheritance**: `engaged`/`cleaning`/`emergency`/`hold` fall through to
`occupied`'s resolution when they have no scene of their own, and `asleep`
falls through to `vacant`'s. A dedicated scene always wins over the fallback.
`paused`/`automation` never inherit.

**When it fires.** The room-state blueprint publishes the `room_state_changed` event itself, only on a real transition (the public event emitter refuses that kind, so nothing else can fire it). On that event the dispatch automation runs the scene call first, ahead of hold-release, the parent and child cascades and the occupancy mirror, which still run after it in the same run. There is no wait before the call: the first eligible request fires at once, and the fade rides on the scene call itself.

**The two-second gate.** Lights' `reflex_sync` and `nightlight_scene_sync` deny a scene call when any of the room's REFLEX scenes was activated less than 2 seconds ago. The answer is `gated: true` with the elapsed time; at exactly 2 seconds, later, or with no earlier activation, the call fires, and every fire reports `gate_elapsed_s`. The gate is stateless (nothing is written, queued or replayed, and a denial never extends the window), a dry run skips it, and a force refire through `room_control_set` meets it too. A second request inside the window does not fire. Two requests that evaluate at the same instant, before Home Assistant updates the scene's timestamp, can both fire.

**A change of time of day.** When `sensor.zen_home_mode` changes between two of the dayparts above (startup and unknown or unavailable do not count), the dispatch automation re-checks each room labelled `zen_room_state`. A room that is vacant, occupied, engaged or on hold, with no manual control and not paused, gets the new daypart's scene when it differs from the old daypart's scene; rooms that are asleep, paused or under manual control are skipped, and identical fallbacks fire nothing. It runs only when REFLEX is enabled, covers at most 60 rooms, and changes no timer, override or occupancy. A dry run emits `reflex_dry_run`.

**The nightlight.** A room with a `nightlight_timer` and a nightlight scene gets a nightlight on motion while it is asleep. The scene is picked by the same helper (`rm_reflex_scene` with the state `nightlight` and no daypart): an untagged `scene_nightlight` scene wins, otherwise the first. One nightlight per room. A room with no such scene can use a lighting snapshot named `nightlight_<room>` (Spook 6.0.0 or later, made with [Ectoplasm](../scripts/zen_dojotools_ectoplasm_readme.md#lighting-snapshots-v6100-requires-spook-600)); a scene always wins over a snapshot. The nightlight timer runs for the room's occupied time. When it ends, the room's own scene comes back and ZenLux `nightlight_end` turns off the lights the nightlight set that the room's scene does not, even a light in another room. Without Spook 6, make the scene in the Home Assistant UI and tag it `scene_nightlight` plus the room. [Room Manager](room_manager.md#timer-commissioning) can create the timer.

**One occupied default.** The occupied, engaged (twice the occupied value) and nightlight timers all read the room's `occupied_minutes` entity, else the default of 10 minutes, through two macros (`rm_occupied_minutes` and `rm_occupied_duration`). One setting moves all three.

**Sleep.** The night to wake window only starts sleep: a room that is already asleep and still has a sleep sensor on stays asleep when the window closes. A sleep sensor in the room (`asleep` or `bed_occupancy`) clearing ends sleep: when none reads on and at least one reads off, and the room is not a nap or held by `asleep_hold`, the room hands off to occupied. The asleep timer is only the grace for a sensor that stops reporting (`unknown` or `unavailable` is not a release). Motion in a sleeping room goes to the nightlight and never cancels the asleep timer.

**The TV sleep timer** runs for the room's `tv_sleep_minutes` number if one exists, else the timer's own configured length, else 20 minutes. At the end it turns off every entity labeled `tv_sleep_target` in the room; each is a separate call, so one that cannot turn off is logged by name and the others still go off. Put only entities that support turn on and turn off on a Universal Media Player's power commands.

**A child room releasing.** When a child room (an entry in `child_rooms`) goes vacant or paused, the parent re-renders when the 8 second child bridge window ends, from a `child_bridge` state trigger in the room-state blueprint, so the dispatcher no longer holds a slot for 9 seconds. `child_rooms` entries must be full entity ids (`sensor.powder_room_state`). A bare name fails the template config at load and disables that one room sensor, while `ha_config_check` still passes, so read the log after a template reload. `home_overview` lists bad entries under `roomstate_wiring.child_rooms_invalid`.

**Checking the tool did this labeling correctly** (rather than tagging by
hand): `zen_dojotools_room_manager mode=reflex_wire area=<room>` — shows
candidate scenes already matched by name/label/area_id, the full
`wired_matrix` (every state × every daypart, same resolution REFLEX itself
uses), and `tier_status` per state (`wired`/`inherited` = covered, `gap` =
worth wiring, `ok_by_design` = `paused`/`automation`, which
legitimately have nothing to wire). Omit `area=` for a whole-home rollup.

**Writing an assignment**: `reflex_assignments` takes a list of JSON
objects, one per scene — `{entity_id, state, mode?}` (`mode` optional,
omit for the any-daypart fallback) — plus `confirm_action=true`:

```
reflex_assignments=['{"entity_id":"scene.office_occupied_day","state":"occupied","mode":"home"}']
confirm_action=true
```

This creates the `scene_<state>` label if it doesn't exist yet, then tags
`[scene_<state>, room, mode?]` onto the entity — additive, never removes an
existing label. Writes are exact — no fuzzy matching on the way in, only
on `reflex_wire`'s own candidate-scan read side.

---

## Troubleshooting

**"Room sensor never leaves vacant"**
Check the signal's class. A covered class (`motion`, `occupied`,
`bed_occupancy`, `engaged`, `wasp_door`, `window`, `garage_door`, window
coverings) needs only its class label and the room's own label; the sensor
reacts through its purpose triggers. Any other class also has to be listed in
`trigger_entities` on the room's `room_state.yaml` blueprint call, because a
label alone can't wake the sensor for it. Run
`zen_dojotools_room_manager mode=trigger_audit area=<room>` to see
`tagged_wired` against `tagged_gap` per class.

**"Room control resets itself after I set it to Automation"**
That's `control_burnout` doing its job — a burnout timer tagged for this
room expired before it was released. Either release it sooner, or don't
tag a burnout timer for this room if you want `Automation` to be sticky
indefinitely.

**"Vent fan / TV sleep timer never fires"**
Check the naming convention exactly — `input_number.<room>_fan_delay_minutes`,
not `input_number.<room>_delay_minutes` or similar. These are existence
checks, not fuzzy matches; a typo is a silent no-op, not an error.

**"New room's sensor isn't picking up its `zen_room_state` label"**
`self_label_resync` finds room sensors by their `room_state_room`
attribute (dispatcher rev 14), so the entity_id doesn't matter. The sensor
must be live and carry `room_state_room`; a sensor from an older template
without that attribute isn't found. Run a resync after deploying it.

**"How do I check if REFLEX is actually acting on state changes, without risking a wrong scene firing"**
Set both `reflex_enable` AND `reflex_dry_run` on (via the labeled switch
entities, or the household cabinet's `reflex_config` drawer) —
`reflex_dry_run` is a modifier of `reflex_enable`, not a standalone
alternative to it; with `reflex_enable` off, nothing happens regardless of
`reflex_dry_run`. With both on, every would-fire decision gets logged as a
`reflex_dry_run` event instead of actually calling `scene.turn_on`/
`timer.start` — verify the payloads, then flip `reflex_dry_run` off (leave
`reflex_enable` on) to go live.

---

## Related

- [Architecture Ch. 25: Room Manager v3 Reference](../architecture/25_room_manager_v3.md) — full design rationale, the consolidation history, and the RoomState/RoomReg boundary
- [Room Manager Operator's Manual](../getting_started/room_manager_operators_manual.md) — plain-language guide
- [Room Manager (RoomReg)](room_manager.md) — the spatial/topology tool, a different system
- [Live State](../architecture/16_live_state.md): the concepts this system implements
