# Zen DojoTools History — v5.16.1

> **2027.1.0:** (5.15.2 to 5.16.1) `timeline` can [name what it read and left out](#what-it-read-and-left-out), and an entity with no recorder rows is now "not known" in a summary.

> **2027.1.0 (5.15.0, 5.15.1):** with Spook 6.2 or later, `history` and `read` also carry a `summary`. See [Summaries from Spook](#summaries-from-spook).

> **2027.1.0 (5.9.0 to 5.14.2):** with no entities named, `timeline` answers a compact view (`view=events` for every change), reads the component hints marked default, shows where consenting people moved, and skips entities labeled `timeline_ignore`. A light group stands in for its members.


> **2027.1.0 (5.8.0):** `timeline` brings the source sensors a derived sensor declares, groups them with it, and gives each reported entity its state at the start of the window.

> **2027.1.0 (5.6.0 to 5.7.0):** `mode=timeline` reports recorded changes across a selection (entity ids, domain, label, filter or compound query). `subject=<tool>` picks the entities that tool declares.

> **2026.12.0 (5.4.0, 5.5.0):** `mode=history` refuses a request that names a person or device tracker whose owner hasn't agreed to share location (`tracking.gps_zone`, default none): the answer is `consent_required` and nothing is read, because a person's state intervals are their location. It also refuses a location-derived entity listed in the household drawer `location_lineage` unless every one of its sources has consented, before any recorder call. A call no user started is unchanged, and with no registry nothing changes.

> **2026.12.0 (5.3.0, 5.3.1):** new `mode=history` returns the state intervals of up to 10 entities over up to 24 hours. It needs Home Assistant 2026.12.0 or later (still in beta). `mode=read` (statistics) is unchanged. See [`history`](#history).

*Recorder statistics query engine for HA long-term statistics*

---

> **Response envelope (2026.10.0):** `zen_dojotools_history` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

`zen_dojotools_history` provides structured access to Home Assistant's Recorder statistics database. It returns time-bucketed historical data for sensors — energy totals, temperature means, flow rates, whatever your sensors track over time.

It does not return raw event logs, state change history, or logbook entries. It queries the **statistics** layer — the aggregated, long-term data HA stores for sensors with a valid `state_class`.

The script will not create, update, or delete history. That's intentional and permanent.

---

## Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | select | `help` | `read` or `help`. Deprecated alias: `action_type`. |
| `statistic_ids` | entity (multi) | — | Sensors to query — must have `state_class` and `unit_of_measurement` |
| `start_time` | datetime | — | Query window start (ISO 8601 UTC) |
| `end_time` | datetime | — | Query window end (ISO 8601 UTC) |
| `period` | select | `hour` | `5minute`, `hour`, `day`, `week`, `month` |
| `types` | select (multi) | — | `change`, `last_reset`, `max`, `mean`, `min`, `state`, `sum` |
| `units` | object | — | Optional unit conversion map (e.g., `{"Wh": "kWh"}`) |
| `context` | text | — | Optional label for trace/logging |

---

## Actions

### `read`

Queries the Recorder database. Returns the statistics object directly from `recorder.get_statistics`.

**Required:** `statistic_ids` and `types` must both be non-empty.

```yaml
mode: read
statistic_ids:
  - sensor.energy_meter_main
period: day
types:
  - change
start_time: "2026-03-07T00:00:00+00:00"
end_time: "2026-03-14T00:00:00+00:00"
units:
  Wh: kWh
```

---

### `history`

(5.3.0) `mode=history entity_id=[...] start_time=<ISO 8601 with a UTC offset> [end_time=...] [allow_truncation=true]`. It reads Home Assistant 2026.12's `recorder.get_history` and returns each entity's state intervals as `{start, end, state}`, without attributes.

- **Limits:** up to 10 entities, a window of up to 24 hours. Entity ids must be concrete (a deleted or renamed entity can still have history). `end_time` must be after `start_time`; the last interval ends at the end you asked for or now, never in the future.
- **How it reads:** consecutive identical states are merged, a state already in force at the start is clamped to the start (a boundary, not proof of a change then), and `unknown` and `unavailable` come back as they are. No rows means no recorded evidence in the window.
- **Truncation:** the recorder cuts a series at 1000 rows an entity. Without `allow_truncation` that is an error; with it you get the earliest rows and the cut entities are listed in `truncated`. An answer too large to return is refused, never cut.
- **Version check:** `mode=tool_manifest` reports `capabilities.recorder_get_history` as `supported`, `unsupported` (a successful check found no such action) or `unknown` (the check itself failed). Never a health problem. On a Home Assistant without it, `mode=history` says so; it never falls back to statistics, which mean something different.
- Not the logbook, not context, not attribute-only history.

### `help`

Returns the full field reference, usage notes, and examples. Run this first if you're unsure which `types` value to use.

---

## Choosing the Right `types` Value

| Type | Use For |
|---|---|
| `change` | Cumulative sensors — energy meters, water flow totals. Returns the delta over the period. |
| `mean` | Averaged conditions — temperature, humidity, power draw. |
| `min` / `max` | Peaks and troughs within each period. |
| `state` | Last state value in each period bucket. |
| `sum` | Running total at end of each period (cumulative sensors). |
| `last_reset` | Timestamp of last counter reset (utility meters). |

For **energy meters**: use `change` — it gives you consumption per period, not the raw meter reading.

For **temperature/humidity**: use `mean` — it averages across the period bucket.

---

## Sensor Requirements

The sensor must have:
- `state_class` set to `measurement`, `total`, or `total_increasing`
- `unit_of_measurement` defined
- Statistics enabled in Recorder settings (Settings → System → Recorder)

Check a sensor's statistics eligibility in Developer Tools → States → look for `state_class` in attributes, or use `zen_dojotools_inspect`.

**No state_class, no native LTS.** HA core never computes Long-Term Statistics for `binary_sensor`/enum domains — there's no `state_class` field there at all, so this isn't a filter this tool applies, the underlying data genuinely doesn't exist. Some households run a custom component (e.g. a discrete-statistics-style integration) that writes **external** statistics for discrete/binary/enum entities under a non-entity `statistic_id` prefix (e.g. `discrete_statistics:binary_sensor_foo_on_duration`) — `statistic_ids` here is passed straight through with no domain/prefix validation, so those work too if such a component is installed. Check the specific component's own docs for its exact `statistic_id` naming pattern.

---

## Period Guidance

Avoid `5minute` and `hour` periods for long time ranges — the result set will be large and may exceed the AI's context window. Use the largest period that answers the question:

- **Energy for the past week?** → `period: day`
- **Temperature trend this month?** → `period: day` or `week`
- **Peak power in the last hour?** → `period: 5minute` (short range only)

---

## Summaries from Spook

With Spook 6.2 or later, two actions add a `summary` per entity, with a `summary_note` saying where it came from. Only a window that ends now, or exactly yesterday, gets one. An entity with no recorder rows is "not known", never zero. Without Spook 6.2 the response is unchanged.

| Action | What `summary` holds |
|---|---|
| `history` | Whether the entity was in its active state, `time_spent` in seconds, `how_often` it went into it and `last_time`. Active means on, open, unlocked or home, by kind of entity. Other kinds get none. An error means unknown, not no. |
| `read` | For sensors: highest, lowest, average and usage from `start_time` to now, with the change from the same hours yesterday (for a window over a day, from the period before). |

---

## Why No Create / Update / Delete

The script rejects writes with named error codes:

| Action | Error | Code |
|---|---|---|
| `create` | Temporal Paradox | H-0001 |
| `delete` | Redaction Denied | H-0002 |
| `update` | Zen Violation | H-0003 |

History is immutable. This is not configurable.

## mode=timeline

What changed across the house over a window, oldest first. Reads only; needs Home Assistant 2026.12.

- **Window:** `minutes` (default 15), or `start_time`/`end_time` with a UTC offset, at most 24 hours.
- **Selection:** the default `activity` profile (people, motion, occupancy and contacts, locks, covers, media players, vacuums, water flow). Power sensors are not in the default: ask for them with `include_query`. `index_query` replaces it, `include_query` adds to it, `exclude_query` is applied last. Each is an Index request (`label`, `entities_1`, `filter_json`, `index_1`/`index_2`, `operator`, `domain`); any other key is refused. `profile: none` starts empty.
- **Events:** the state in force at the start is not an event. Power is reported when it moves 50 W (0.05 kW), water flow when it moves 0.5, other numbers when they move 5 percent.
- **Consent:** a person, tracker or location-derived entity without its owner's consent is left out and only counted.
- **Coverage:** `status` is `partial` when anything was left out: entities over `max_entities` (default and most 300), truncated series, consent, or more events than `max_events` (then `next_start_time` says where to continue). No rows or no change is not proof nothing happened.

### What it read and left out

`list_coverage=true` adds the entity ids that were read and the ones left out, by reason: over `max_entities`, labeled `timeline_ignore`, or covered by a light group. Entities left out for consent are only counted. The list is long on a big house, so it is off unless asked. `coverage.hint_errors` counts component hints that could not be read.

### Limits

- At most 24 hours a call, and only as far back as the recorder keeps data.
- It reports recorded state changes, not who did something or why. Attribute-only changes and service calls are not here.
- A room move comes from the room sensor Room Manager uses and needs that person's zone consent. A room the sensor never settles on does not appear.
- `timeline_ignore` leaves an entity out of the default read. It is not a privacy control.
- In the compact view, a value lost and back within 2 seconds is dropped. `view=events` shows everything.

