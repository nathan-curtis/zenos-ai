# ZenOS Plant Codex: Electrical

> **2027.1.0:** (1.1.0) energy and power are converted from each sensor's stated unit (Wh, kWh or MWh for energy). `circuits sort_by=energy` ranks breaker circuits only: a sensor with a panel `tabs` attribute or the `branch_circuit` label. Label a whole-panel or feed-through meter `main_lug`, `feed_through_lug` or `utility_main`; unlabeled meters are listed under `unclassified`.

**Script:** `zen_codex_plant_electrical` (v1.0.2)
**File:** `packages/zenos_ai/dojotools/zen_codex_plant_electrical.yaml`
**Reached through:** [`zen_dojotools_plant`](../components/plant_manager.md) (`electric`, `circuits`, `circuit_draw`, `electrical_summary`, `electrical_inspect`, and the electric block `overview` and `validate` read)
**Component:** `electrical`, behind `zenos.electrical.read`
**Since:** 2026.12.0  
**Manifest:** answers `mode=tool_manifest` (tier codex, domain plant, its modes, and a `health` block: configured when at least one labelled source exists), so the ToolMap reads it.

---

## Overview

The electrical codex holds Plant's electrical reads, moved out of the Plant tool in 2026.12.0, and adds one scored, read-only answer: is the electrical side of the house all right? It never opens a breaker, sheds a load or changes a circuit priority. Actuation stays with the integration's own controls, under a cert.

The codex isn't exposed to MCP. Plant dispatches to it when it's installed. Without it, those Plant modes answer `not_configured` and the rest of Plant is unchanged.

A panel's own integration is wired in with labels: see [SPAN Panel](span_panel_codex.md), [Emporia Vue](emporia_vue_codex.md) and, for solar and battery, [EG4 Web Monitor](eg4_web_monitor_codex.md). `mode=label_suggest` proposes the labels.

---

## Labels

Everything is found by label, and by device where a circuit is concerned. Nothing is hardcoded. `zen_plant_ignore` excludes an entity everywhere.

| Label | Role |
|---|---|
| `main_panel`, `sub_panel` | Panel sensors. A circuit is a `*_current` sensor on these labels (bus-level sensors such as upstream, downstream and `l1`/`l2` current are not circuits). Its breaker switch and its `*_breaker_rating` sensor are the ones on the **same device**; the rating falls back to the `<circuit>_breaker_rating` name. A panel door `binary_sensor.*` on these labels is read too |
| `consumed_energy` | Per-circuit lifetime energy (for `circuits sort_by=energy`) |
| `utility_main`, `utility_meter`, `utility_billing`, `energy_management` | Whole-home power, meter, billing and energy-management sensors |
| `zen_plant_site_power`, `zen_plant_tariff`, `zen_plant_billing_daily`, `_weekly`, `_monthly`, `zen_plant_grid_carbon` | Pins for a specific sensor in a slot |
| `zen_plant_pv_power`, `zen_plant_battery_power`, `zen_plant_battery_soc`, `zen_plant_grid_power`, `zen_plant_off_grid` | Solar, battery and grid |
| `surge_suppression`, `zen_plant_generator`, `zen_plant_battery`, `zen_plant_solar` | Which features are present |
| `breaker_gfci`, `breaker_afci` | Protection type, confirmed by a person, on the breaker switch |

With no electrical source labeled, `electrical_summary` and `electrical_inspect` answer `not_configured` and say what to label.

---

## Modes

| Mode | What it does |
|---|---|
| `electric` | Whole-home power, energy, billing (daily, weekly, monthly), tariff, grid carbon, voltages, main breaker, panel status and which features are present |
| `circuits` | Circuits by lifetime energy (`sort_by=energy`) or live current (`sort_by=current`); `circuit_limit` (default 10) |
| `circuit_draw` | Draw against breaker rating per circuit, with the relay state and who opened it. Voltage and poles come from the circuit sensor's own attributes. Warns when a circuit reports no rating (draw only, no `pct_of_capacity`) and when no circuit sensors are labeled |
| `electrical_summary` | The scored answer for the `electrical` component. Needs `zenos.electrical.read` |
| `electrical_inspect` | One circuit or electrical entity (`entity_id=`) with its labels |

---

## What the summary scores

The urgency is the highest of the reasons that apply. Levels: 0 nominal, 1 to 2 attention, 3 to 4 warning, 5 critical.

| Reason | Urgency | When |
|---|---|---|
| `breaker_open` | 1, 3 or 4 | A circuit's relay is open. 1 if a person opened it (`USER`), 4 if anything other than a person did, 3 if no requester is reported |
| `high_load` | 3 | Whole-home load over `high_load_warning_watts` (8000 W by default) |
| `co2_high` | 1 to 3 | With `has_co2_sensors`: a CO2 sensor over 1000 ppm (1), 1500 (2) or 2000 (3) |
| `circuit_no_data` | 2 | Circuit sensors that aren't reporting: possible hardware or integration trouble |
| `circuit_high_draw` | 2 | A circuit over `anomalous_single_circuit_watts` (3000 W by default) **and** its rating unknown or the draw at 50% of the rating or more. A large load on a circuit rated for it is normal |
| `circuit_near_rating` | 2 | A circuit at 80% or more of its breaker rating. A caution, not a code finding |
| `panel_door_open` | 2 | A panel door sensor on for 30 minutes or more |

It lists what it couldn't assess under `unknown`: no panel door sensor, no whole-home power sensor reporting, no circuit current sensors labeled.

The answer carries `power` (live kW, daily kWh, voltages, main breaker amps, the source sensor), `circuits` (total and reporting counts, and the rows), `reasons`, `unknown` and the config in use.

---

## Tuning

An optional household cabinet drawer `energy_config`. Anything unset takes its default.

| Key | Default | Purpose |
|---|---|---|
| `high_load_warning_watts` | `8000` | Whole-home load that scores `high_load` |
| `anomalous_single_circuit_watts` | `3000` | Single-circuit draw that scores `circuit_high_draw` (with the rating rule above) |
| `has_co2_sensors` | `false` | Turns on the CO2 check |

---

## The component

Plant's `kfc_manifest` declares the `electrical` component only when this codex is installed. It seeds from `mode=electrical_summary`, names `zenos.electrical.read` in `meta.requires`, and the cert is level 1, stages `isl`, in `zenos_agent_advanced`. Taskmaster's `facilities_brief` reads it. `electrical` is also an [Oracle](../scripts/zen_dojotools_oracle_readme.md) host (`electrical_summary_refresh`, `load_attention`); a decision never touches a breaker or a load. See [Plant's decisions](../components/plant_manager.md#decisions-kf65).

---

## See also

- [Plant Manager](../components/plant_manager.md)
- [The water codex](plant_water_codex.md)
