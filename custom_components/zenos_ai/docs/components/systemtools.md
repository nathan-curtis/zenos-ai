# ZenOS-AI SystemTools

**Version:** 5.16.0 (see the [SystemTools readme](../scripts/zen_dojotools_systemtools_readme.md) for the version history)

> **2026.12.0 (5.6.2 to 5.9.0):** `ha_log_viewer` answers what it found: `match_state` (`matched`, `no_matches`, `source_error`, `ok`), `returned_count`, `match_count` (null when the output was cut or hit the 200k cap, which also sets `truncated`), `match_range`, and for `search` a `coverage` block with the oldest and newest timestamped lines of the current log file and a note that rotated logs aren't searched, so no matches isn't proof. A grep error is `status: error`. A log line with no timezone offset is read. `zen_health_report` carries `log_findings`: advisory findings for known recurring log noise (cabinet attributes over the recorder limit, an unconfigured Grocy or Twenty plugin polling a placeholder, oversize service-call events), each with a count, first and last time, a plain explanation and the fix text, from one bounded scan. It never changes the verdict and is absent from the limited pre-onboarding report. An unknown-icon repair is cosmetic, not a missing dependency. The event emitter reserves the kind `room_state_changed`, which only the room-state blueprint may fire. `ha_log_viewer` `mode=search` honors `lines=N` and sends the first N matching lines in file order; `match_count` counts the whole buffer, `returned_count` and `line_count` count the rows sent, and `truncated` is true when more matched than were sent.

**Package:** `packages/zenos_ai/dojotools/dojotools_systemtools.yaml`
**Primary script:** `zen_dojotools_systemtools`

---

## Overview

SystemTools is the household-state control surface: current home mode, quiet/work hours, the 6 scheduler anchor times that other automations key off of, and guest/entertaining toggles. It also carries the `zen_sutra_ha_api` internal REST bridge and the pre-existing repairs/notice-dashboard modes.

This doc covers the modes added in v5.2.0 (home_status, home_mode, quiet_hours, work_hours, scheduler_anchors, guest_mode, entertaining) plus KFC registration. For the older repairs/notice-dashboard modes, see the tool's own `mode=help`.

---

## home_status

Read-only rollup: current home mode, quiet/work hours active state, all 6 scheduler anchors, and whether the anchors are in valid ascending order.

```yaml
zen_dojotools_systemtools:
  tool: home_status
```

Includes `anchor_order_valid` (bool) and `anchor_conflicts` (list of `name/name` pairs currently out of order) — both skip any anchor currently `unknown`/`unavailable` rather than treating it as a false conflict.

---

## home_mode

Get or set the household mode (`input_select.zen_home_mode`).

```yaml
# Get
zen_dojotools_systemtools:
  tool: home_mode

# Set
zen_dojotools_systemtools:
  tool: home_mode
  value: "Home-Evening"
```

Valid values: `Home-Wake`, `Home-Morning`, `Home`, `Home-Evening`, `Night`, `Night-Late`, `Away`, `Paused`.

**Safety gates:**
- **`Paused` is a hard block on writes.** If the system is currently `Paused`, no agent can change `home_mode` under any circumstances — a human must change it directly in the HA UI. This is a deliberate `ALL STOP` — there is no `confirm` override for it.
- **Setting `Away` requires `confirm_action: true`.** The response includes a warning naming how many persons are currently detected home (`zone.home`) and an explicit alarm-arming warning if anyone is detected present.

---

## quiet_hours / work_hours

Get or set the quiet-hours / work-hours window (`input_datetime.zen_quiet_hours_start/end`, `input_datetime.zen_work_hours_start/end`).

```yaml
# Get
zen_dojotools_systemtools:
  tool: quiet_hours

# Set — value is 'HH:MM/HH:MM' (start/end)
zen_dojotools_systemtools:
  tool: quiet_hours
  value: "23:00/06:00"
```

Midnight wrap is supported (e.g. `23:00/06:00` for quiet hours spanning midnight). Same shape for `work_hours` (e.g. `09:00/17:00`). The get response includes `active` — the live state of `binary_sensor.zen_quiet_hours` / the work-hours equivalent.

---

## scheduler_anchors

Get all 6 named cutover times, or set one.

```yaml
# Get all anchors
zen_dojotools_systemtools:
  tool: scheduler_anchors

# Set one anchor
zen_dojotools_systemtools:
  tool: scheduler_anchors
  anchor: morning
  value: "07:30"
```

Anchor names, in required ascending order: `wake` < `morning` < `daytime` < `evening` < `night` < `late_night`.

**Write is blocked if it would break ascending order.** Setting an anchor to a time that conflicts with its neighbors returns `blocked: true`, the list of conflicting pairs, the house's current anchor times, and the proposed value — the caller (agent) is expected to suggest a corrected time rather than the system silently accepting an invalid ordering. The conflict check itself skips any neighbor anchor that's currently `unknown`/`unavailable` rather than treating that as a false block.

---

## guest_mode / entertaining

Simple on/off toggles (`input_boolean.zen_guest_mode`, entertaining's equivalent).

```yaml
zen_dojotools_systemtools:
  tool: guest_mode
  value: "on"
```

Accepts `on`/`true`/`1` and `off`/`false`/`0` (case-insensitive). Omitting `value` returns the current state (`get`).

---

## pipeline_tuning

Lists, previews and sets the summary pipeline settings (5.11.0). `value` empty lists them. A JSON dict of settings previews a change, `value=defaults` previews a reset, and `confirm_action=true` applies either. Writing needs `zenos.system.home_config_write`. An unknown name or an out of range value refuses the whole request.

```yaml
zen_dojotools_systemtools:
  tool: pipeline_tuning
  value: '{"run_timeout_seconds": 300}'
  confirm_action: true
```

| Setting | Default | Range | What it does |
|---|---|---|---|
| `run_timeout_seconds` | 120 | 60 to 1800 | One model call still running at twice this is treated as hung and reset |
| `super_run_timeout_seconds` | follows `run_timeout_seconds` | 60 to 3600 | The same limit for SuperSummary alone (5.16.0) |
| `burnout_seconds` | 300 | 0 to 3600 | Gap before the same component summarizes again |
| `super_burnout_seconds` | 300 | 0 to 3600 | Gap between rollup summaries |
| `max_context_tokens` | 28000 | 4000 to 200000 | Context budget of one summary |
| `push_gate_urgency_floor` | 4 | 0 to 10 | Urgency a summary needs before its suggested act can push |
| `shed_ambient_at` | 4 | 1 to 50 | Queue depth at which ambient components are skipped |
| `shed_keeper_at` | 8 | 1 to 50 | Queue depth at which keeper components are skipped |
| `drain_below` | 3 | 0 to 50 | Queue depth under which stale summaries are refreshed |

---

## tool_setup

`mode=tool_setup` lists, exposes and unexposes ZenOS tools in batches (5.12.0). Exposing needs `zenos.registry.lifecycle_control` level 2. A new install gets its first tools exposed once by Flynn; an install that is already onboarded is never changed. An install's own tools are in no batch.

---

## KFC Registration (KF6)

`zen_dojotools_systemtools` self-registers via `mode=kfc_manifest` — see [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract). Declares one component, `zen_system` — a rollup-only kata. Per its own `component_instructions`: it deliberately does **not** expand individual component detail — if a specific subsystem is warn/critical, `zen_system` names it and stops, leaving detail to that subsystem's own monk.

`zen_sutra_ha_api` (the internal REST bridge in this same file) also gained a `tool_manifest` early-exit for UMP self-description — it is not a KFC/Lens Bus participant, just a standard self-describing internal tool.

---

## Source Notes

This page is derived from `packages/zenos_ai/dojotools/dojotools_systemtools.yaml`.

---

## Decisions (KF6.5)

A host for [Oracle](../scripts/zen_dojotools_oracle_readme.md), the decision service (preview, off until you turn decision mode on). Every answer is advice: nothing is changed by a decision. Anything the rules cannot settle and the model cannot answer is `insufficient_evidence`.

| Template | Asks | Outcomes |
|---|---|---|
| `health_change_review` | Is the ZenOS health picture worth investigating? | `review` / `routine` |
| `repair_review_priority` | Is any open Home Assistant repair worth looking at first? Nothing is repaired. | `prioritize` / `defer` |

Decide with `zen_dojotools_oracle mode=decide host=zen_system decision_template=<id>`. Needs `zenos.decision.use` and `zenos.decision.component.zen_system`.
