# Release Notes — 2027.1.0 'Hot Tub Time Machine'

**Status:** In development
**Branch:** `feat/2027.1.0`
**Base:** 2026.12.0 'Home Alone'

---

## Summary

Spinal Tap asked what an agent is permitted to do. Home Alone asked what it should do on its own. Hot Tub Time Machine asks the next question: what am I doing, why, and what happens next?

A house is not a series of requests. A pump runs for a week, a chemical is dosed and needs three days before the next reading, a delivery is expected, a decision was made on Tuesday for a reason that matters on Friday. Today most of that lives in a conversation, and conversations end. January is about the house keeping hold of its own work: what is in flight, the intent behind it, its history, and the next step, whatever the conversation boundary and however much time has passed.

The release name came from a very real source. Stubborn hot tub chemistry led to a much bigger question about time, and the answer was not a better reading but a better memory. The joke is real. So is the engineering.

It works through the departments ZenOS already has, not a new one beside them: the Scheduler, Taskmaster, the Oracle, Spa Master, Inventory and the rest, coordinated so that an ongoing piece of work is one thing the house can follow, not a string of unrelated moments. Like the film, the risk is the butterfly effect. A small change made now shows up later somewhere you didn't expect, so every step that reaches into the future keeps its reason and its record.

This page is a work in progress. Items appear below as they are built.

---

## Added

### Inventory (Grocy plugin)

- **Shelf-life profiles** (schema 1.6.0). See [Inventory](../plugins/grocy.md).

### Ectoplasm and Infra

- **Z-Wave mesh management.** Rebuild a device's routes, ask it to be interviewed again, or rebuild a whole network. Needs Spook 6.0.0 or later. A device is level 2 of `zenos.infra.zwave_control`, a whole network level 3. Infra offers the same by device name. See [Ectoplasm](../scripts/zen_dojotools_ectoplasm_readme.md#z-wave-mesh-management-v690-requires-spook-600) and [Infra](../components/infra.md#mesh-management-modes).
- **Lighting snapshots.** The house can record how lights look and put them back, under the new cert `zenos.lighting.scene_snapshot_control`. Needs Spook 6.0.0 or later. See [Ectoplasm](../scripts/zen_dojotools_ectoplasm_readme.md#lighting-snapshots-v6100-requires-spook-600).

### ZenLux and Room Manager

- **A nightlight ends cleanly.** When the nightlight timer ends, ZenLux turns off the lights the nightlight set, even a light in another room. A room can use a lighting snapshot as its nightlight instead of a hand-saved scene. See [ZenLux](../components/zenlux.md) and [the nightlight](../components/room_manager_v3_reflex.md#wiring-reflex-scenes).
- **Room Manager sets up a room's timers on request.** `timer_commission` reports what a room lacks and creates the one timer you name. See [Timer commissioning](../components/room_manager.md#timer-commissioning).

### Service Desk (Radar)

- **A work model.** Typed ticket fields, a validator (`work_check`), a single writer for the lifecycle (`work_move`) and an audit (`work_audit`), with the fields deployed by `radar_setup action=schema`. Bulk tagging, paged article reads, honest search totals, one canonical release tag and custom field management come with it. The new certs `zenos.service.work_review`, `work_accept` and `work_approve` are declared and in no bundle. See [Service Desk](../plugins/zammad.md).

---

## Changed

- **Rooms pick their scene once, with one rule.** The dispatch, ZenLux and Room Manager's `reflex_wire` all use it, so the scene that fires is the scene the readout shows. The nightlight is one scene per room, and its timer runs as long as the room's occupied timer. One setting now moves the occupied, engaged and nightlight timers together. See [the REFLEX doc](../components/room_manager_v3_reflex.md#wiring-reflex-scenes).
- **`home_overview` is compact by default.** About a seventh of the size. Pass `extended=true` for the full answer. `summary` is unchanged. See [Room Manager](../components/room_manager.md).
- **Print Shop checks the printer you name.** A `printer_entity` that is not a usable printer is refused with a reason, never swapped for the default printer. See [Print Shop](../scripts/zen_dojotools_print_readme.md#target-guard).
- **Media Manager asks which player listens.** A listen request that lands on an announce-only player is refused `listen_not_commissioned`; label the player that should play music `listen`. `discover` and `resolve_debug` now share one read of the room. See [Media Manager](../components/media_manager.md#role-diagnostics).
- **The Universal Media Player spec is 1.3.0, with a build-and-verify guide.** It adds the rules learned commissioning four rooms: configure a `source_list` attribute (not only the command), list only entities that can do the action in `turn_on` and `turn_off`, keep the fallback child reachable, and a ten-step build, a troubleshooting table and the known gaps. An audio-only room defines no power commands. See the [spec](../components/zen_mm_universal_spec.md#build-and-verify-a-ump-step-by-step).
- **Service Desk answers are stricter.** `ticket_search` `total_count` is the real total or null, not the page size. `triage_set` writes `radar_release_2027_1_0` for `release_train=2027.1`, reports `partial` or `error` when a write is not verified, and refuses a legacy value on a ticket that holds the typed field.

---

## Fixed

- **A sleeping room stays asleep.** The night-to-wake window used to end sleep while a sleep sensor still read on, and motion could cancel the asleep timer with the bed occupied. Now only a sleep sensor reading off ends sleep, and motion goes to the nightlight.
- **The TV sleep timer no longer aborts** when one of its power-off targets cannot turn off. It logs that one and carries on. Its length is the room's `tv_sleep_minutes`, else the timer's own length, else 20 minutes.
- **A room timer's countdown is right.** Timers in `get +timers` and `home_overview` read `finishes_at`; Home Assistant leaves `remaining` at the full length while a timer runs.
- **A child room releasing no longer holds a dispatcher slot for 9 seconds.**
- **A camera `look` with no usable model answer says so** instead of failing, and leaves the last description alone. See [Camera](../scripts/zen_dojotools_camera_readme.md).
- **The FileCabinet tool icon** was not a Material Design icon and raised an unknown-icon repair.

---

## Read this before upgrading

- **Reload order:** templates, template entities, automations, then scripts. The shared scene and timer rules, the Media Manager read and the Radar rules are Jinja macro files, so templates come first. Reloading template entities re-renders every room-state sensor in the house.
- **Spook 6.0.0 or later** is needed for Z-Wave mesh management and lighting snapshots. On older Spook each answers `spook_version_required`. Without it, make the nightlight scene in the Home Assistant UI and tag it `scene_nightlight` plus the room.
- **`child_rooms` takes full entity ids** (`sensor.powder_room_state`). A bare name now fails the template config at load and disables that one room sensor, and `ha_config_check` still passes. Read the log after a template reload; `home_overview` lists bad entries under `roomstate_wiring.child_rooms_invalid`.
- **Certs:** `zenos.infra.zwave_control` is now max level 3, and `zenos.lighting.scene_snapshot_control` is new (max level 2). See the [certification manual](../getting_started/security_certification_manual.md).
- **Service Desk:** run `radar_setup action=schema dry_run=true`, then without `dry_run`, on a new install to deploy the typed fields. A saved view or automation in Zammad that filters on a legacy release tag is not readable from the API; check them there.
