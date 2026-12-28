# ZenOS Plant Codex: Water

**Script:** `zen_codex_plant_water` (v1.0.3)
**File:** `packages/zenos_ai/dojotools/zen_codex_plant_water.yaml`
**Reached through:** [`zen_dojotools_plant`](../components/plant_manager.md) (`mode=water_summary`, `mode=water_inspect`)
**Component:** `water`, behind `zenos.water.read`
**Since:** 2026.12.0  
**Manifest:** answers `mode=tool_manifest` (tier codex, domain plant, its modes, and a `health` block: configured when at least one labelled source exists), so the ToolMap reads it.

---

## Overview

The water codex answers one question: is the water side of the house all right? It reads what you've labeled and returns one scored, read-only answer (urgency 0 to 5, the reasons, what it couldn't tell). It never opens or closes a valve. [`zen_plant_leak_watch`](../components/plant_manager.md#leak-auto-shutoff-zen_plant_leak_watch) stays the one leak responder, acting with no model and no network, and the codex never replaces or races it.

The codex isn't exposed to MCP. Plant dispatches to it when it's installed. Without it, the two water modes answer `not_configured` and the rest of Plant is unchanged. It's separate from Plant's `mode=water` (the usage sensor and billing rate), which is unchanged.

---

## Labels

Everything is found by label. Nothing is hardcoded.

| Label | Entity | Role |
|---|---|---|
| `zen_plant_leak_sensor` | `binary_sensor.*` | Leak or moisture sensors |
| `zen_plant_auto_shutoff` | `switch.*` or `valve.*` | Shutoff valves. A `valve.*` reports its own position; a switch only reports what it was told |
| `droplet`, `water_usage`, `zen_plant_water` | `sensor.*` | Flow and usage. A flow source is a sensor reporting a rate or a volume (`volume_flow_rate` or `water`, or a unit such as gal/min, l/min, gal, l, m³). A flow monitor's own alert `binary_sensor.*` also counts |
| `zen_plant_water_softener` | `sensor.*` | Softener salt level or service |
| `sump_pump` | any | Sump pump |
| `water_heater` | any | A pointer only: water heaters belong to `zen_dojotools_water_heater`, and the answer says how many are labeled |

With none of these labeled, the answer is `not_configured` and says what to label.

---

## Modes

| Mode | What it does |
|---|---|
| `water_summary` | The scored answer for the `water` component. Needs `zenos.water.read`. |
| `water_inspect` | One labeled water entity (`entity_id=`): its role, state, freshness, area, labels and attributes. An entity that isn't a labeled water source is refused. |

Every row (summary and inspect) carries the entity, its role, name, area, state, unit, device class, `no_data` (unavailable or unknown) and `hours_since_report`.

---

## What the summary scores

The urgency is the highest of the reasons that apply. Levels: 0 nominal, 1 to 2 attention, 3 to 4 warning, 5 critical.

| Reason | Urgency | When |
|---|---|---|
| `leak_wet` | 5 | A leak sensor reads wet. The reason says whether a shutoff is closed |
| `shutoff_closed` | 4 | A shutoff reads closed with no leak reported: closed unexpectedly |
| `flow_continuous` | 4, or 2 | Flow for the configured long-flow time: 4 with nobody home, else 2 |
| `shutoff_unreachable` | 3 | Every shutoff valve is unavailable. A leak could not be stopped |
| `flow_high` | 3 | A flow rate over 5 gal/min: irrigation, or a possible break |
| `flow_overnight` | 3 | Flow in the overnight window: a running toilet or a leak |
| `flow_alert` | 3 | A flow monitor's own alert is on |
| `usage_over_baseline` | 3 | A daily total over twice `daily_baseline_gallons` |
| `shutoff_no_data` | 2 | Some, not all, shutoff valves aren't reporting |
| `leak_sensor_no_data` | 2 | A leak sensor isn't reporting: a leak there would go unseen |
| `sump_no_data` | 2 | The sump pump isn't reporting |
| `softener_low` | 1 to 2 | Salt at 20% or less, or under 8 inches (under 4 inches is 2) |
| `no_shutoff` | 1 | Leak sensors are labeled but no shutoff valve is |
| `auto_shutoff_off` | 0 | A note: auto-shutoff is off, so on a leak the watch asks before closing the valve |

It also lists what it couldn't assess under `unknown`: no leak sensor labeled, no `daily_baseline_gallons`, and always freeze risk ("not assessed, no freeze source").

The answer carries `leaks`, `shutoffs` (each with `feedback`: `reported` for a valve, `commanded_only` for a switch), `auto_shutoff_enabled`, `flow`, `flow_alerts`, `softener`, `sump`, `water_heater`, `unknown`, `config` and `generated_at`.

---

## Tuning

An optional household cabinet drawer `water_config`. Anything unset takes its default.

| Key | Default | Purpose |
|---|---|---|
| `overnight_flow_window` | `02:00-05:00` | `"HH:MM-HH:MM"` or `{start, end}`. Flow inside it scores `flow_overnight` |
| `long_flow_alert_minutes` | `30` | How long flow can run before `flow_continuous` |
| `daily_baseline_gallons` | (none) | The household's usual daily use. Without it, the baseline check is skipped and listed as unknown |

---

## The component

Plant's `kfc_manifest` declares the `water` component only when this codex is installed. The component seeds from `mode=water_summary`, names `zenos.water.read` in `meta.requires`, and the cert is level 1, stages `isl`, in `zenos_agent_advanced`. Taskmaster's `facilities_brief` reads it. `water` is also an [Oracle](../scripts/zen_dojotools_oracle_readme.md) host (`water_summary_refresh`, `water_attention`); a decision never touches a valve. See [Plant's decisions](../components/plant_manager.md#decisions-kf65).

---

## See also

- [Plant Manager](../components/plant_manager.md): the leak watch, the label overrides and `mode=water`
- [The electrical codex](plant_electrical_codex.md)
