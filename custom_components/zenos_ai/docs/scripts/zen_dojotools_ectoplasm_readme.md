# Zen DojoTools Ectoplasm — v6.11.0

> **2027.1.0 (6.11.0):** exposing or unexposing a script records it with the label `zen_exposed`.


> **2027.1.0 (6.9.0, 6.10.0):** Z-Wave mesh modes (`zwave_rebuild_node_routes`, `zwave_reinterview_node`, `zwave_rebuild_routes`) and lighting snapshots (`scene_snapshot_list`, `scene_snapshot`, `scene_restore`, `scene_forget`). Both need **Spook 6.0.0 or later**; on older Spook each answers `spook_version_required`. See [Z-Wave mesh management](#z-wave-mesh-management-v690-requires-spook-600) and [Lighting snapshots](#lighting-snapshots-v6100-requires-spook-600).

> **2026.12.0 (6.8.2):** `repair_remove` reads the real repair list. It matches an id exactly or as a repair this tool created, answers `not_found` for an unknown id (it used to say success) and reads the result back (`removed: true`, or error `not_removed`). A repair another integration raised on its own can't be removed this way: it answers `not_removable` and says to fix the cause or ignore it in the UI.

> **2026.11.1 (6.7.0, 6.8.0):** the reads `repair_list`, `ghost_list` and the new `orphaned_db_list` need `zenos.registry.read` (level 1), because their issue ids and titles name your entities, scripts, labels and dashboards. New modes: aliases for entities, areas and floors; `entity_set_id`; `area_update` and `floor_update` edit in place; schedule helpers and `timer_set_duration`. See the tables below.

> **2026.11.0:** `entity_expose` (Assist; `zenos.registry.lifecycle_control` level 2) and `entity_unexpose` (Assist, Alexa and Google; level 1, it only tightens) wrap Spook's expose actions. Both preview without `confirm_action`. `entity_expose` always refuses the admin plane (any `script.zen_admintools_*`, `prompt_loader`, anything labeled `zen_never_expose`) before it reads a cert, and emits `ectoplasm_expose_refused`. See [The admin plane](../getting_started/security_certification_manual.md#67-the-admin-plane).

*Spook/HA extended surface wrapper — repairs, areas, floors, entity lifecycle, labels, integrations*

---


> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).
## What Ectoplasm Does

Ectoplasm is ZenOS-AI's interface to the extended HA surface provided by the [Spook](https://spook.boo) integration. It handles structural operations that the standard HA service layer does not expose through Jinja or the normal script API:

- **Repairs** — create, remove, ignore, and list HA repair issues
- **Areas** — create, delete, assign/unassign devices and entities
- **Floors** — create, delete, assign/unassign areas
- **Entity lifecycle** — hide, unhide, disable, enable, rename
- **Device lifecycle** — disable, enable
- **Label assignment** — assign/unassign labels to areas and devices (entity label ops stay in `zen_dojotools_labels`)
- **Integration config entries** — disable, enable
- **Housekeeping** — orphan entity cleanup

**Requires:** Spook integration — a listed ZenOS prerequisite. All write actions call Spook services internally.

**Fully MCP-exposed.** Friday can use it directly for structural home management tasks.

---

**`mode` is now the primary selector (v6.0.0), per the project-wide standardization on `mode:` across all dojotools.** `action_type` still works — `mode` takes priority, `action_type` is the fallback — but is a deprecated alias going forward. Every example below using `action_type:` still works unchanged.

## The Confirm Gate

All write actions are **confirm-gated**:

- Omit `confirm_action` or set it to `false` → returns `status: start` with a **preview block** describing exactly what would happen, without executing anything.
- Set `confirm_action: true` → executes.

**Read actions** (`repair_list`, `ghost_list`, `orphaned_db_list`) execute immediately — no confirm required. As of 6.7.0 they need `zenos.registry.read` (level 1).

This pattern is intentional. Structural operations (deleting an area, renaming an entity, disabling an integration) are hard to undo. Preview first, confirm second.

```yaml
# Preview (no-op)
action: script.zen_dojotools_ectoplasm
data:
  mode: area_create
  area_name: "Guest Suite"
  floor_id: ground_floor

# Execute
action: script.zen_dojotools_ectoplasm
data:
  mode: area_create
  area_name: "Guest Suite"
  floor_id: ground_floor
  confirm_action: true
```

---

## Action Reference

> **New in 6.3.0 (Spook 5.7.0+):** helper create/delete for timer, input_boolean, counter, input_text, input_button, input_datetime, and input_select (same `zenos.registry.lifecycle_control` cert as input_number); `entity_set_icon` and `entity_set_aliases`; `category_create`, `category_delete`, `category_assign`, `category_unassign`. `repair_list` and `ghost_list` use Spook's `repairs.list`. Each new action checks that the Spook service exists and returns `spook_version_required` with nothing changed on older Spook.

### Reads (no confirm required; `zenos.registry.read` level 1)

| Action | What It Does | Key Fields |
|---|---|---|
| `repair_list` | List active HA repair issues. Optional domain filter. | `domain` |
| `ghost_list` | List ghost entities (entities whose device or integration no longer exists). | — |
| `orphaned_db_list` | List entities the recorder keeps history for that Home Assistant no longer has (Spook 5.7.0+). Database history only, not what `orphan_cleanup` removes. | — |

---

### Repairs

| Action | What It Does | Key Fields |
|---|---|---|
| `repair_create` | Create a new HA repair issue. `issue_id` is auto-prefixed with `zenos_` unless already prefixed. | `issue_id`, `title`, `issue_description`, `severity`, `domain` |
| `repair_remove` | Remove a repair issue by ID. | `issue_id` |
| `repair_ignore_all` | Ignore all current repair issues. | — |
| `repair_unignore_all` | Unignore all repair issues. | — |

**Severity values:** `error`, `warning`, `info`. Note: `info` maps to `information` internally for Spook compatibility.

---

### Areas

| Action | What It Does | Key Fields |
|---|---|---|
| `area_create` | Create a new area. Optionally assign to a floor. | `area_name`, `floor_id` (optional) |
| `area_update` | Edit an existing area in place (Spook): rename, icon, picture, temperature and humidity sensors. A field left out is kept; `clear_fields` empties `icon`, `picture`, `temperature_entity_id` or `humidity_entity_id`. Runs without a preview. Aliases, floor and labels have their own modes, and `entity_aliases` here is refused. | `target_area`, `area_name` (new name), `new_icon`, `area_picture`, `area_temperature_entity_id`, `area_humidity_entity_id`, `clear_fields` |
| `area_add_alias` / `area_remove_alias` | Add or remove voice-assistant aliases, keeping the others (Spook 5.7.0+). | `target_area`, `entity_aliases` |
| `area_set_aliases` | Replace an area's aliases. | `target_area`, `entity_aliases` |
| `area_delete` | Delete an area by ID. | `target_area` |
| `area_assign_device` | Assign a device to an area. | `target_area`, `device_id` |
| `area_unassign_device` | Remove a device from its current area. | `device_id` |
| `area_assign_entity` | Assign an entity to an area. | `target_area`, `entity_id` |
| `area_unassign_entity` | Remove an entity from its current area. | `entity_id` |

---

### Floors

| Action | What It Does | Key Fields |
|---|---|---|
| `floor_create` | Create a new floor. | `floor_name`, `floor_level` (optional), `floor_id` (optional — auto-generated if blank) |
| `floor_update` | Edit an existing floor in place (Spook): rename, icon, level. A field left out is kept; `clear_fields` empties `icon` or `level`. Runs without a preview. | `floor_id`, `floor_name` (new name), `new_icon`, `floor_level`, `clear_fields` |
| `floor_add_alias` / `floor_remove_alias` | Add or remove voice-assistant aliases, keeping the others (Spook 5.7.0+). | `floor_id`, `entity_aliases` |
| `floor_set_aliases` | Replace a floor's aliases. | `floor_id`, `entity_aliases` |
| `floor_delete` | Delete a floor by ID. Does not delete its areas. | `floor_id` |
| `floor_assign_area` | Assign an area to a floor. | `floor_id`, `target_area` |
| `floor_unassign_area` | Remove an area from its floor. | `target_area` |

**Floor level convention:** `0` = ground, `1` = first/upper, `-1` = basement. Optional — purely informational.

**Fixed (v6.0.0):** `floor_assign_area`/`floor_unassign_area` previously called the underlying HA service directly and reported `status: success` unconditionally — a silent no-op (e.g. a non-existent floor or area) was reported as a success with no way to detect it. Both actions now route through the REST API, check the actual HTTP status, and report `status: error` with the real response body when the assignment didn't take.

---

### Entity Lifecycle

| Action | What It Does | Key Fields |
|---|---|---|
| `entity_hide` | Hide an entity from the default UI view. | `entity_id` |
| `entity_unhide` | Unhide a previously hidden entity. | `entity_id` |
| `entity_disable` | Disable an entity (stops polling, removes from state machine). Auto-tags the entity `zen_agent_disabled`. | `entity_id` |
| `entity_enable` | Re-enable a disabled entity. Auto-untags `zen_agent_disabled`. | `entity_id` |
| `entity_rename` | Set a new friendly name for an entity. | `entity_id`, `new_name` |
| `entity_add_alias` / `entity_remove_alias` | Add or remove voice-assistant aliases, keeping the others (Spook 5.7.0+). `entity_set_aliases` replaces them all. | `entity_id`, `entity_aliases` |
| `entity_set_id` | Rename an entity ID (Spook 5.7.0+). Same domain only; refuses an ID that exists. Level 2, a preview unless `confirm_action: true`. Automations, scripts and dashboards that name the old ID are not rewritten; Spook's repairs flag them afterwards. | `entity_id`, `new_entity_id` |

**`zen_agent_disabled` label convention.** `disabled_by()` has no template global, so there was previously no way to answer "what has the agent disabled" without a raw registry read. `entity_disable`/`entity_enable` now tag/untag this label automatically — "everything the agent has disabled" is a label filter in the entity list UI, not a manual audit.

---

### Device Lifecycle

| Action | What It Does | Key Fields |
|---|---|---|
| `device_disable` | Disable a device (disables all its entities). | `device_id` |
| `device_enable` | Re-enable a disabled device. | `device_id` |

---

### Label Assignment

These actions assign and unassign HA labels to areas and devices. Entity-level label ops (`label_assign_entity`, etc.) remain in `zen_dojotools_labels`.

| Action | What It Does | Key Fields |
|---|---|---|
| `label_assign_area` | Assign a label to an area. | `label_id`, `target_area` |
| `label_unassign_area` | Remove a label from an area. | `label_id`, `target_area` |
| `label_assign_device` | Assign a label to a device. | `label_id`, `device_id` |
| `label_unassign_device` | Remove a label from a device. | `label_id`, `device_id` |

---

### Integrations

| Action | What It Does | Key Fields |
|---|---|---|
| `integration_disable` | Disable an integration config entry. | `config_entry_id` |
| `integration_enable` | Re-enable a disabled integration config entry. | `config_entry_id` |

`config_entry_id` can be found via the REST API (`/api/config/config_entries/entry`) or via Inspect's `device_info` mode (which includes `config_entries` for each device).

---

### Housekeeping

| Action | What It Does | Key Fields |
|---|---|---|
| `orphan_cleanup` | Remove orphaned entities — entities whose device or parent integration no longer exists. | — |

Use `ghost_list` first to preview what would be removed.

---

### Input Numbers (v6.0.0, requires Spook v5.0.0+)

| Action | What It Does | Key Fields |
|---|---|---|
| `input_number_create` | Create a new `input_number` helper. | `number_name` (required), `number_entity_id` (optional — auto-generated if blank), `number_min`, `number_max`, `number_initial`, `number_step`, `number_display_mode`, `number_unit`, `number_icon` |
| `input_number_delete` | Delete an `input_number` helper by entity_id. | `number_entity_id` |

Same confirm-gate pattern as everything else here — preview first, `confirm_action: true` to execute.

---

### Schedules and Timer Duration (v6.8.0, requires Spook 5.11.0+)

`zenos.registry.lifecycle_control` level 2; each is a preview unless `confirm_action: true`. They edit storage helpers only: a schedule or timer defined in YAML is refused, and so is the wrong domain.

| Action | What It Does | Key Fields |
|---|---|---|
| `schedule_create` | Create a schedule helper. | `schedule_name`, `schedule_entity_id` (optional), `schedule_icon` (optional), `schedule_days` (object: `monday` to `sunday`, each a list of `{from, to}`) |
| `schedule_set_day` | Replace the time blocks on one or more days; other days are untouched. An empty `schedule_blocks` clears the day. | `entity_id` (`schedule.*`), `schedule_day` (list), `schedule_blocks` (list of `{from, to}`) |
| `schedule_delete` | Delete a schedule helper. Irreversible. | `entity_id` (`schedule.*`) |
| `timer_set_duration` | Change how long a timer runs when started. | `entity_id` (`timer.*`), `timer_duration` (`HH:MM:SS`, or an object such as `{minutes: 10}`) |

`schedule_days`, `schedule_day`, `schedule_blocks` and `clear_fields` may arrive as JSON text; Ectoplasm parses them.

### Z-Wave mesh management (v6.9.0, requires Spook 6.0.0+)

Cert `zenos.infra.zwave_control`. Each mode is a preview unless `confirm_action: true`. Only Z-Wave devices are passed on (a device counts when one of its entities belongs to `zwave_js`), and at most 3 per call. [Infra](../components/infra.md#mesh-management-modes) offers the same three modes by device name and routes them here.

| Action | What It Does | Level | Key Fields |
|---|---|---|---|
| `zwave_rebuild_node_routes` | Rebuild the routes of up to three devices, waiting for each. Reports rebuilt and failed per device. | 2 | `device_id`, `entity_id` or `target_area` |
| `zwave_reinterview_node` | Ask up to three devices to be interviewed again. Does not wait. | 2 | `device_id`, `entity_id` or `target_area` |
| `zwave_rebuild_routes` | Start a rebuild of a whole Z-Wave network. Hours of radio work. Answers `requested`, `finished: unknown`: Spook gives nothing to read back. | 3 | `config_entry_id` of one network that has Z-Wave devices. There is no all-networks default. |

**Without Spook 6.0.0** the answer is `spook_version_required`, naming the version needed. Nothing is attempted.

### Lighting snapshots (v6.10.0, requires Spook 6.0.0+)

Cert `zenos.lighting.scene_snapshot_control`. A snapshot is a named, durable record of how lights and switches look, kept in Spook's own storage, and put back with a restore. It is not a scene entity: it has no labels, cannot be listed by Home Assistant and cannot be read, so REFLEX does not see it. Lights and switches only. Every write is a preview unless `confirm_action: true`.

| Action | What It Does | Level | Key Fields |
|---|---|---|---|
| `scene_snapshot_list` | List the snapshots ZenOS made. Read. | 1 | none |
| `scene_snapshot` | Record the entities as they are now. A new ID is level 1, replacing an existing ID is level 2. | 1 or 2 | `snapshot_id`, `snapshot_entities` (leave out to record every light and switch in `target_area`), `snapshot_purpose` (`nightlight` or `general`, default `general`), `target_area` (the room it belongs to) |
| `scene_restore` | Put a recorded snapshot back, with an optional fade. | 1 | `snapshot_id`, `snapshot_transition` (seconds, 0 to 300) |
| `scene_forget` | Delete a snapshot and its index entry. | 2 | `snapshot_id` |

Spook has no way to list or read a snapshot, so ZenOS keeps an index: the drawer `scene_snapshots` in the household cabinet, written through the FileCabinet. Only a snapshot in the index is restored or forgotten, so a snapshot made some other way, which could hold a lock, is never touched. If the index entry cannot be confirmed after a snapshot, the snapshot is removed again.

A room with no `scene_nightlight` scene can use the snapshot named `nightlight_<room>` as its nightlight; see [ZenLux](../components/zenlux.md).

**Without Spook 6.0.0** each mode answers `spook_version_required`. Make the scene in the Home Assistant UI instead and tag it `scene_nightlight` plus the room.

---

## Field Reference

| Field | Required | Used By | Description |
|---|---|---|---|
| `mode` | Yes (or `action_type`) | All | Operation to perform (see action tables above). Primary selector as of v6.0.0. |
| `action_type` | Deprecated alias | All | Deprecated fallback for `mode` — still fully supported. |
| `issue_id` | Conditional | `repair_create`, `repair_remove` | Repair issue ID. Auto-prefixed `zenos_` if not already. |
| `title` | Conditional | `repair_create` | Human-readable repair title |
| `issue_description` | Conditional | `repair_create` | Repair body text |
| `severity` | No | `repair_create` | `error`, `warning`, `info`. Default: `warning` |
| `domain` | No | `repair_create`, `repair_list` | HA integration domain. Defaults to `zenos` for create. Filter for list. |
| `target_area` | Conditional | Area/floor/label ops | HA area ID (slug). The field is `target_area`, not `area_id`: `area_id` is a Home Assistant template function, so `area_delete area_id=x` answers that it requires an area. |
| `area_name` | Conditional | `area_create`, `area_update` | Human-readable area name (the new name on `area_update`) |
| `floor_id` | Conditional | Floor ops, `area_create` | HA floor ID (slug) |
| `floor_name` | Conditional | `floor_create`, `floor_update` | Human-readable floor name (the new name on `floor_update`) |
| `floor_level` | No | `floor_create`, `floor_update` | Integer level. Convention: `0`=ground, `1`=first, `-1`=basement |
| `entity_id` | Conditional | Entity ops, `area_assign_entity`, `area_unassign_entity` | HA entity ID |
| `device_id` | Conditional | Device ops, area/label device ops | HA device ID |
| `label_id` | Conditional | Label assignment ops | HA label ID (slug) |
| `new_name` | Conditional | `entity_rename` | Replacement friendly name |
| `entity_aliases` | Conditional | Alias modes, `entity_set_aliases` | List of aliases |
| `new_entity_id` | Conditional | `entity_set_id` | The new entity ID, same domain |
| `new_icon` | No | `entity_set_icon`, `area_update`, `floor_update` | `mdi:` icon |
| `area_picture`, `area_temperature_entity_id`, `area_humidity_entity_id` | No | `area_update` | Picture URL and the area's temperature and humidity sensors |
| `clear_fields` | No | `area_update`, `floor_update` | Fields to empty. Area: `icon`, `picture`, `temperature_entity_id`, `humidity_entity_id`. Floor: `icon`, `level` |
| `schedule_name`, `schedule_entity_id`, `schedule_icon`, `schedule_days`, `schedule_day`, `schedule_blocks` | Conditional | Schedule modes | See [Schedules and Timer Duration](#schedules-and-timer-duration-v680-requires-spook-5110) |
| `timer_duration` | Conditional | `timer_set_duration` | `HH:MM:SS` or `{minutes: 10}` |
| `config_entry_id` | Conditional | Integration ops, `zwave_rebuild_routes` | Integration config entry ID. For `zwave_rebuild_routes`, the Z-Wave network to rebuild |
| `snapshot_id`, `snapshot_entities`, `snapshot_purpose`, `snapshot_transition` | Conditional | Lighting snapshot modes | See [Lighting snapshots](#lighting-snapshots-v6100-requires-spook-600) |
| `confirm_action` | No | All writes | `true` to execute. Omit/`false` returns preview. Default `false`. |
| `caller_token` | No | All | Opaque token echoed in response for correlation |

---

## Event Emission

Write actions (on execute, not preview) fire a `zen_event` whose payload sits under `event:` and keys on `kind: ectoplasm_<mode>`, with the fields of that write, a `severity` and a one-line `summary`. For `area_create`:

```json
{
  "event": {
    "kind": "ectoplasm_area_create",
    "area_name": "Guest Suite",
    "floor_id": "ground_floor",
    "severity": "info",
    "summary": "Area created: Guest Suite"
  }
}
```

The result returned to the caller carries `mode: <the mode called>` (v6.6.1; earlier versions returned it as `action_type`).

Read operations do not emit events.

---

## Division of Labor

| Concern | Tool |
|---|---|
| Label create / delete / assign to entities | `zen_dojotools_labels` |
| Label assign to areas / devices | `zen_dojotools_ectoplasm` |
| Entity inspection (read-only) | `zen_dojotools_inspect` |
| Entity/area/floor/device read | `zen_dojotools_inspect` registry modes |
| Cabinet management | `zen_admintools_cabinetadmin` |
| HA repair issues / ghost cleanup | `zen_dojotools_ectoplasm` |

---

## Dependencies

| Dependency | Purpose |
|---|---|
| Spook integration | All write operations — Spook exposes the extended HA service surface |
| `zen_event` (fired directly) | Post-write event emission |
