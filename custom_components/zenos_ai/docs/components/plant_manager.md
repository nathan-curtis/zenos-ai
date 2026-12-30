# ZenOS-AI Plant Manager

> **2027.1.0 (5.19.0):** `managed` lists assets marked out of service in Inventory.

> **2027.1.0:** (5.18.0 to 5.18.2) Electrical and water heater values are converted from each sensor's stated unit, and a missing or unsupported unit is skipped with a warning. `circuits` by energy ranks breaker circuits only. `managed` claims chores by explicit link and reads each Inventory table once.

**Version:** 5.18.2. 5.17.0. 5.17.0: scheduled decisions. 5.16.0: Oracle decision hosts `water` and `electrical`; see [Decisions (KF6.5)](#decisions-kf65). 5.15.0: electrical moves into the codex `zen_codex_plant_electrical`. 5.14.1: the leak watch closes `valve.*` shutoffs as well as switches. 5.14.0: the water codex `zen_codex_plant_water`. See [The Plant codexes](#the-plant-codexes). 5.13.3: `hvac_guidance` names how to say which areas an air handler serves (the unit's root label on those areas and its thermostats, read by Room Manager `mode=hvac_coverage`). 5.13.2: name outputs carry `entity_name` and `device_name` next to `friendly_name`. 5.13.0 and 5.13.1: cert names moved to the `zenos.*` namespace, with a plain approval description per cert. 5.12.0: onboarding gate (an agent without `zenos.agent.basic` gets help and `tool_manifest` only). 5.11.2: `managed` attributes a product-linked chore only to the machine that owns that product. 5.8.0 added `leak_auto_shutoff_enable` and the `zen_plant_leak_watch` automation (see below).

> **2026.12.0 (5.17.1 to 5.17.3):** `leak_auto_shutoff_enable` is its plain mode name, and its description says which devices the shutoff covers (only a `switch` or `valve` can carry the `zen_plant_auto_shutoff` label; see [Labels](../scripts/zen_dojotools_labels_readme.md)). `managed` asks the Inventory catalog for active products only, so a retired product that still carries machine labels stays out of the operational list. The managed-asset location read goes through Inventory.

**Script:** `zen_dojotools_plant`

> **Wiring a whole-panel/circuit-level energy monitor?** See the Plant
> Codex series: [SPAN Panel](../plugins/span_panel_codex.md) (tested on
> the reference architecture) and
> [Emporia Vue](../plugins/emporia_vue_codex.md) (clamp-style add-on).
> Both are pure label-wiring guides — no new tool code required.
>
> **Solar/battery instead?** [EG4 Web Monitor](../plugins/eg4_web_monitor_codex.md)
> — a different Plant Manager slot family (`mode=electric`'s nested `solar`
> key), built as of v5.7.0. Unlike the two above, this one *did* require new
> tool code — Plant had no solar/battery concept before it.

---

> **Response envelope (2026.10.0):** `zen_dojotools_plant` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

Physical Plant + Energy Manager. Surfaces live state for all major utilities — electric, HVAC, water, gas, and mechanical systems — via a label-first discovery model.

Key capabilities:

- Live whole-home power, daily/monthly billing, grid carbon intensity
- Water usage and billing rate
- Gas consumption (if sensor labeled)
- HVAC climate units snapshot
- Mechanical: water heater + sump pump + motors
- Inventory attachment: optional Grocy `room_brief` per load area (`include_inventory=true`)
- Circuit-level breakdown (by lifetime Wh or live amps)
- Slot validation report — identify what's wired, what needs a label
- Utility registry injected from Room Manager household cabinet
- `zen_plant_*` label overrides to pin any sensor to any slot

All sections return `available: false` when entities are missing or unavailable. No halts, no exceptions.

---

## Modes

| Mode | Description |
|------|-------------|
| `overview` | Top-line snapshot: electric, hvac, thermal, water, gas, mechanical, utility registry |
| `electric` | Full electrical: live watts, billing (daily/weekly/monthly), tariff, grid carbon, panel status. Runs in `zen_codex_plant_electrical` (5.15.0); `not_configured` without it. |
| `hvac` | Climate units: mode, setpoint, current temp. Gas utility contact from utility_index. |
| `water` | Water usage sensor + billing rate + `usage_since` timestamp |
| `gas` | Live gas sensor if labeled, else graceful N/A + utility contact |
| `mechanical` | Water heater + sump pump + motors + water_management subnodes (softener, auto-shutoff, leak sensors). Optional `include_inventory=true` calls Grocy `room_brief` for each load area. |
| `thermal` | Thermal-managed loads distinct from HVAC — hot tub, freezers, generic thermal. Not room air. |
| `circuits` | Circuit breakdown. Params: `circuit_limit` (default 10), `sort_by` (`energy`\|`current`). Runs in `zen_codex_plant_electrical` (5.15.0), as does `circuit_draw`. |
| `water_summary` | One scored, read-only water answer for the `water` component (5.14.0). Needs `zen_codex_plant_water` and `zenos.water.read`. |
| `water_inspect` | One labeled water entity (5.14.0). Needs `zen_codex_plant_water`. |
| `electrical_summary` | One scored, read-only electrical answer for the `electrical` component (5.15.0). Needs `zen_codex_plant_electrical` and `zenos.electrical.read`. |
| `electrical_inspect` | One electrical entity (5.15.0). Needs `zen_codex_plant_electrical`. |
| `managed` | All Grocy-provisioned machines — chores due, stock summary, products grouped by `ha_labels` root. Any machine bootstrapped via `provision_bom` appears automatically. A chore linked to a product is attributed only to the machine that owns that product; unlinked (area-tagged) chores go to the first matching machine. `managed_labels` scopes to specific machines (CSV). |
| `validate` | Slot resolution report — entity_id, pinned, raw_state, ok |
| `label_suggest` | Scans a named integration's entities (`integration=span_panel`, `emporia_vue`, or `zwave_js`) and suggests `zen_plant_*`/`main_panel`/`sub_panel`/`consumed_energy`/`leak_sensor`/`auto_shutoff` labels by device_class + name pattern. Preview-by-default; pass `confirm_action=true` to apply. Scoped to one integration at a time — Plant's domain is house-wide, so a blind device_class scan across every smart plug/appliance would flood with noise. Fills the gap between Room Manager's `label_discover` (area-scoped) and Media Manager's `label_suggest` (room-scoped). `moisture` device_class → `zen_plant_leak_sensor` (high confidence); `valve.*` domain → `zen_plant_auto_shutoff` (high confidence); `switch.*` name-pattern match → `zen_plant_auto_shutoff` (medium confidence — **verify by hand**, a plausibly-named monitoring entity is not the same as a real controllable valve). See [Plant Codex — Emporia Vue](../plugins/emporia_vue_codex.md) / [Plant Codex — SPAN Panel](../plugins/span_panel_codex.md). |
| `ignore` | Tag entity with `zen_plant_ignore` (creates label if missing). Param: `target_entity`. |
| `unignore` | Remove `zen_plant_ignore` from entity. Param: `target_entity`. |
| `leak_auto_shutoff_enable` | House-wide gate (`leak_auto_shutoff_enabled=bool`) for the companion `zen_plant_leak_watch` automation — closes every `zen_plant_auto_shutoff`-labeled switch/valve on a real leak. Omit the field to read the current on/off state + which entities are currently tagged (`shutoff_entities`, `leak_sensor_entities`). Default **off** (opt-in): while off, a real leak asks live instead of acting silently — two independent yes/no questions (close now? auto-close future leaks?). Requires the `zenos.plant.auto_shutoff_config_edit` certification (level 1) as of 2026-09-10 (#10390) — see below. |
| `help` | Full discovery reference (returned inline, no docs needed) |

---

## The Plant codexes

Full reference: [the water codex](../plugins/plant_water_codex.md) and [the electrical codex](../plugins/plant_electrical_codex.md).

Two read-only scripts carry Plant's water and electrical reads (2026.12.0). Neither is exposed to MCP: Plant dispatches to them when they're installed, and without one, its modes answer `not_configured` and the rest of Plant is unchanged. Neither actuates: nothing in them opens or closes a valve, opens a breaker or sheds a load. Both find everything by label (and, for circuits, by device), with no hardcoded entities.

| Codex | Plant modes | Component | Cert |
|---|---|---|---|
| `zen_codex_plant_water` | `water_summary`, `water_inspect` | `water` | `zenos.water.read`, level 1, stages `isl`, in `zenos_agent_advanced` |
| `zen_codex_plant_electrical` | `electric`, `circuits`, `circuit_draw`, `electrical_summary`, `electrical_inspect`, and the electric block `overview` and `validate` read | `electrical` | `zenos.electrical.read`, level 1, stages `isl`, in `zenos_agent_advanced` |

- **The summaries** score urgency 0 to 5 with reasons, freshness and evidence, and say what is unknown rather than guess. Plant's `kfc_manifest` declares each component only when its codex is installed, and Taskmaster's `facilities_brief` reads both.
- **Water** reads leak sensors (`zen_plant_leak_sensor`), shutoff valves (`zen_plant_auto_shutoff`, `switch.*` or `valve.*`), flow and usage (`droplet`, `water_usage`, `zen_plant_water`), the softener (`zen_plant_water_softener`) and the sump (`sump_pump`). The water heater is a pointer to `zen_dojotools_water_heater`. Optional tuning lives in the household cabinet drawer `water_config`. `zen_plant_leak_watch` stays the one leak responder; the codex never replaces or races it.
- **Electrical** reads panels by `main_panel` and `sub_panel`. A circuit is a `*_current` sensor on those labels; its breaker switch and rating are the switch and `*_breaker_rating` sensor on the same device. A circuit counts as high draw only when its rating is unknown or it is past 50% of it. Optional tuning lives in the household cabinet drawer `energy_config` (`high_load_warning_watts`, `anomalous_single_circuit_watts`, `has_co2_sensors`).

---

## Decisions (KF6.5)

Plant is two hosts for [Oracle](../scripts/zen_dojotools_oracle_readme.md), the decision service (KF6.5 preview, off until the operator turns decision mode on): `water` and `electrical`, one per codex. The template id picks the codex, and the bind runs that codex's summary. A codex that's missing or not set up is `insufficient_evidence`.

**Host `water`** (cert `zenos.decision.component.water`):

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `water_summary_refresh` | Does the water picture differ enough from the last water summary that a fresh one is warranted? | `keep` / `refresh` (refreshes the `water` kata) | none |
| `water_attention` | Is the water picture worth someone's attention? Urgency 4 or more (a wet sensor, a shutoff closed unexpectedly, continuous flow with nobody home) is attention and no reason is nominal, without a model. Advice only: never a valve. | `attention` / `nominal` | none |

**Host `electrical`** (cert `zenos.decision.component.electrical`):

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `electrical_summary_refresh` | Does the electrical picture differ enough from the last electrical summary that a fresh one is warranted? | `keep` / `refresh` (refreshes the `electrical` kata) | none |
| `load_attention` | Is the electrical picture worth someone's attention? Urgency 4 or more (a breaker opened by the panel, CO2 over 2000 ppm) is attention, and no reason or only breakers opened by USER is nominal, without a model. Advice only: never a breaker or a load. | `attention` / `nominal` | none |

Every template's model question is one `noul` at 0.6 and 0.35 unless the table says it's a choice (the chosen option wins at 0.5 or more). Anything in between, or a missing reading, is `insufficient_evidence`, never a confident answer. Each answer is advice: nothing is changed by a decision.

**Certs:** `zenos.decision.use`, `zenos.decision.component.water`, `zenos.decision.component.electrical` (level 1, declared in the tool's `tool_manifest`) and the codex's read cert (`zenos.water.read` or `zenos.electrical.read`), plus the operator's decision switch. Decide through [Oracle](../scripts/zen_dojotools_oracle_readme.md): `zen_dojotools_oracle mode=decide host=water decision_template=<id>` · `zen_dojotools_oracle mode=decide host=electrical decision_template=<id>`.

A decision never touches a valve, a breaker or a load. The [leak watch](#leak-auto-shutoff-zen_plant_leak_watch) stays the responder.

---
## Leak Auto-Shutoff (`zen_plant_leak_watch`)

New 2026-08-24. House-wide automation, no per-room wiring required — it
resolves both sides purely off labels. Triggers on a real `moisture.detected`
event from any `zen_plant_leak_sensor`-labeled entity.

Setting the gate (either direction) requires the `zenos.plant.auto_shutoff_config_edit`
certification at level 1 (2026-09-10, #10390) — cert-only, no live-ack tier.
See the [Security Certification Manual](../getting_started/security_certification_manual.md).

- **Gate on** (`mode=leak_auto_shutoff_enable leak_auto_shutoff_enabled=true`):
  closes every `zen_plant_auto_shutoff`-labeled switch/valve immediately, no
  asking, then fires an FYI alert.
- **Gate off** (default): asks live instead, via `zen_dojotools_identity
  mode=request_live_ack` — two independent yes/no questions, asked
  sequentially: close the valve(s) now?, and separately, auto-close future
  leaks without asking? Both answers are real and independent — e.g. "handle
  this one myself, but yes, automate it going forward" is a valid outcome.
- **No shutoff labeled** (no `zen_plant_auto_shutoff` switch/valve exists):
  nothing to actuate, but the leak is never silent — the automation fires a
  critical alert via `zen_dojotools_alertmanager` instead. A leak sensor does
  not need to also carry the generic `moisture` label to be escalated.

**Tagging requirements, and why the domain check matters:** `zen_plant_leak_sensor`
belongs on `binary_sensor.*` entities with `device_class: moisture` — real
leak pucks or an aux leak-detect feature on another device. `zen_plant_auto_shutoff`
must go on an actually-actuatable `switch.*` or `valve.*` entity — a
monitoring-only sensor with a plausible name (a flow-rate sensor, a
valve-position readout) does **not** belong here even though it may look
related, and the automation only ever targets `switch.*` domain entities
carrying the label (`_shutoff_eid` and the automation's own entity
resolution both filter by domain, so a stray mislabel now fails safe —
resolves to nothing actionable — instead of silently reporting an
uncontrollable entity as the real shutoff). `label_suggest`'s `switch.*`
name-pattern match is deliberately only medium-confidence for exactly this
reason.

Not yet verified against a real moisture-trigger event end-to-end (no safe
way to simulate a real leak) — the discovery/labeling/config-check side is
fully verified live, the automation firing itself is not.

---

## Telegraphing trouble into Room Manager

Room Manager exposes a generic `trouble_active` attribute per room (see
its own docs for the `trouble` label mechanism). Plant feeds one source
into it natively, no tagging required: for any room whose circuits are
covered by a current-exposing provider (see the Codex series above),
Room Manager's own `room_state.yaml` computes each circuit's live draw
against its real breaker rating and sets that room's `trouble_active`
true if any circuit sustains over 80% of rated capacity (the NFPA/NEC
continuous-load threshold). This mirrors `circuit_draw`'s own math but is
computed independently, live, inside the room sensor itself — not read
from a Plant call. A provider that exposes per-circuit current + breaker
rating (matching the pattern in its Codex page) qualifies automatically;
nothing needs to be built per-provider for this specific signal.

---

## Discovery Waterfall

Each slot resolves in priority order — first match wins. Apply `zen_plant_*` labels to pin any sensor directly.

| Slot | Waterfall |
|------|-----------|
| `site_power` | `zen_plant_site_power` → `label:utility_main` *power\|watt* (excl. produced/reactive/pv) → `label:main_panel` *site_power* |
| `tariff` | `zen_plant_tariff` → `label:utility_billing` *tariff\|rate\|price* → `label:utility_meter` *tariff\|rate\|price* |
| `billing_daily` | `zen_plant_billing_daily` → `label:utility_billing` *daily* → `label:utility_meter` *daily* |
| `billing_weekly` | `zen_plant_billing_weekly` → `label:utility_billing` *weekly* → `label:utility_meter` *weekly* |
| `billing_monthly` | `zen_plant_billing_monthly` → `label:utility_billing` *monthly* → `label:utility_meter` *monthly* |
| `grid_carbon` | `zen_plant_grid_carbon` → `label:energy_management` *fossil* |
| `water` | `zen_plant_water` → `label:water_usage` (excl. fee/rate/cost) → `label:droplet` (excl. fee/rate/cost) |
| `water_rate` | `zen_plant_water_rate` → `label:water_usage` *fee\|rate\|cost* → `none` if unlabeled |
| `gas` | `zen_plant_gas` only — no generic fallback |
| `l1_voltage` | `label:main_panel` *l1_voltage* |
| `l2_voltage` | `label:main_panel` *l2_voltage* |
| `breaker_rating` | `label:main_panel` *main_breaker_rating* |
| `hvac` | `label:main_thermostat` (preferred) → `label:hvac` (fallback) — climate.* domain |
| `water_heater` | `label:water_heater` — water_heater.* + sensor.*available* + binary_sensor.*running* + sensor.*power* |
| `sump_pump` | `label:sump_pump` — binary_sensor.* |

**`zen_plant_ignore`** — tag any entity to suppress it from all waterfalls.

---

## zen_plant_* Override Labels

Pin a sensor to any slot by applying the matching label. Overrides always take first priority.

| Label | Slot | Notes |
|-------|------|-------|
| `zen_plant_site_power` | Whole-home live watts | sensor.* |
| `zen_plant_tariff` | Billing tariff | Unit must be USD/Wh — converted to USD/kWh for display |
| `zen_plant_billing_daily` | Daily billing accumulator | sensor.* |
| `zen_plant_billing_weekly` | Weekly billing accumulator | sensor.* |
| `zen_plant_billing_monthly` | Monthly billing accumulator | sensor.* |
| `zen_plant_grid_carbon` | Grid fossil fuel % | sensor.* |
| `zen_plant_water` | Whole-home water flow/usage | sensor.* |
| `zen_plant_water_rate` | Water billing rate | sensor.* |
| `zen_plant_gas` | Gas consumption (therms) | sensor.* |
| `zen_plant_pv_power` | Solar: live PV power | sensor.* — summed across every tagged entity (multi-inverter) |
| `zen_plant_battery_power` | Solar: live battery charge/discharge power | sensor.* — summed across every tagged entity (multi-bank) |
| `zen_plant_battery_soc` | Solar: battery state of charge | sensor.* — averaged across every tagged entity (simple mean, not capacity-weighted) |
| `zen_plant_grid_power` | Solar: live grid import/export power | sensor.* — summed across every tagged entity |
| `zen_plant_off_grid` | Solar: off-grid/EPS mode indicator | binary_sensor.* |
| `zen_plant_ignore` | Suppress from all waterfalls | Any domain |
| `zen_plant_hot_tub` | Thermal: hot tub setpoint + temp | `climate.*` (setpoint+temp) or `sensor.*temp*` (read-only) |
| `zen_plant_freezer` | Thermal: freezer temp (one node per entity) | `sensor.*` |
| `zen_plant_thermal` | Thermal: generic thermal-managed load | Any — surfaced as `thermal_load` nodes |
| `zen_plant_motor` | Mechanical: motor entity (cover, fan, binary_sensor, etc.) — surfaces in `motors[]` list | Any domain |
| `zen_plant_water_softener` | Water management: softener/conditioner sensors | `sensor.*`, `binary_sensor.*` |
| `zen_plant_auto_shutoff` | Water management: auto shutoff valve. Must be actuatable — `switch.*`/`valve.*` only, not a monitoring-only entity (see Leak Auto-Shutoff below) | `switch.*` or `valve.*` |
| `zen_plant_leak_sensor` | Water management: leak detection probes | `binary_sensor.*` |

---

## Standard Labels

Primary discovery path when `zen_plant_*` overrides are absent.

| Label | Used by | Matches |
|-------|---------|---------|
| `utility_main` | Electric `site_power` | sensor.* power/watt (excl. produced/reactive/pv) |
| `utility_meter` | Billing | sensor.* daily/weekly/monthly, tariff/rate/price |
| `consumed_energy` | Circuits (energy mode) | sensor.* sorted by lifetime Wh |
| `main_panel` | Electric, circuits | sensor.* site_power, voltage, breaker, current |
| `sub_panel` | Circuits (current mode) | sensor.* current |
| `water_usage` | Water | sensor.* (non-fee); fee/rate/cost → water_rate slot |
| `droplet` | Water fallback | sensor.* (Droplet integration) |
| `energy_management` | Grid carbon | sensor.* fossil |
| `water_heater` | Mechanical | water_heater.*, sensor.*available*, binary_sensor.*running*, sensor.*power* |
| `sump_pump` | Mechanical | binary_sensor.* |
| `main_thermostat` | HVAC (preferred) | climate.* |
| `hvac` | HVAC (fallback) | climate.* |
| `utility_billing` | Electric billing, tariff | Integration sensors for daily/weekly/monthly kWh, tariff/rate, peak status |

---

## mode=validate — Slot Resolution Report

Identifies what Plant Manager resolved (or did not) for each slot.

```
zen_dojotools_plant  mode=validate
```

Response `slots{}` — one entry per single-pin slot:

| Field | Notes |
|-------|-------|
| `entity_id` | Resolved entity, or empty string |
| `pinned` | `true` if resolved via `zen_plant_*` label override |
| `raw_state` | Current state value, or `null` if no entity |
| `ok` | `true` if entity resolved and state is readable |

**Solar/battery slots are different — sum/average rollups, not single-pin.** `pv_power`, `battery_power`, `battery_soc`, and `grid_power` each carry an `entity_count` field instead of a single `entity_id`, since they aggregate across however many entities are tagged (multi-inverter, multi-bank). Use `entity_count` to confirm every inverter/bank actually got tagged, not just the first one.

Summary includes `resolved`, `unresolved`, `total`, `unresolved_slots[]`, and a tip.

Run validate after setup. Any unresolved slot that matters should get a `zen_plant_*` label applied to the correct entity.

---

## mode=circuits — Circuit Breakdown

```
zen_dojotools_plant  mode=circuits  sort_by=energy  circuit_limit=10
```

| Param | Default | Notes |
|-------|---------|-------|
| `sort_by` | `energy` | `energy` = lifetime Wh (`label:consumed_energy`), `current` = live amps (`label:main_panel` + `sub_panel` *_current) |
| `circuit_limit` | 10 | Max circuits returned (1–50) |

`sort_by=energy` returns circuits sorted descending by cumulative lifetime energy. Best for identifying top consumers.

`sort_by=current` returns circuits sorted by live amps with estimated power (`est_power_w = amps × voltage`). Bus-level sensors (upstream/downstream, l1/l2 current, breaker_rating) are excluded.

---

## Utility Registry

On every response, `utilities` (overview, electric) or `utility` (hvac, gas, water, mechanical) is injected from the Room Manager household cabinet `utility_index` drawer.

Structure: `electric{}`, `gas{}`, `water{}` — each with provider name, emergency phone, cutoff location, and service entry location.

Write utility_index via `zen_dojotools_room_manager mode=utility utility_action=set`.

---

## Response Field Reference

### overview

| Field | Content |
|-------|---------|
| `electric{}` | `available`, `live_power_w`, `live_power_kw`, `daily_kwh`, `weekly_kwh`, `monthly_kwh`, `tariff_usd_kwh`, `peak_billing_month`, `grid_fossil_pct`, `l1_voltage`, `l2_voltage`, `main_breaker_amps`, `source`, `solar{}` (null unless solar/battery labels resolve — see `electric` section below) |
| `hvac{}` | `available`, `units[]`, `count` |
| `water{}` | `available`, `usage_gal`, `rate_per_1000gal_usd`, `source` |
| `gas{}` | `available`, `live_consumption_therms`, `note`, `source` |
| `mechanical{}` | `available`, `water_heater{}`, `sump_pump{}`, `motors[]`, `water_management{}` |
| `utilities` | Full utility_index from household cabinet |

### electric

Adds `panel_status{}` (`dsm_state`, `relay_state`) and `utility{}` (electric entry from utility_index).

**`solar{}` (v5.7.0)** — nested inside the `electric` block. `null` unless at least one `zen_plant_pv_power`/`battery_power`/`battery_soc`/`grid_power`/`off_grid` label resolves.

| Field | Content |
|-------|---------|
| `pv_power_w` | Summed live PV power across every tagged entity |
| `battery_power_w` | Summed live battery charge/discharge power |
| `battery_soc_pct` | Averaged battery state of charge (simple mean across banks, not capacity-weighted) |
| `grid_power_w` | Summed live grid import/export power |
| `grid_connected` | From `zen_plant_off_grid` — inverted (off-grid entity `on` means not grid-connected) |
| `inverter_count` | How many `zen_plant_pv_power`-tagged entities were summed |
| `battery_bank_count` | How many `zen_plant_battery_soc`-tagged entities were averaged |

Read-only — EG4's write-capable entities (quick charge, EPS/backup mode, AC-couple toggle, SOC/limits) aren't surfaced here. Tag and use them directly via `zen_dojotools_number`/`select_control`/`boolean`. See [Plant Codex — EG4 Web Monitor](../plugins/eg4_web_monitor_codex.md).

### water

Adds `usage_since` — sensor `last_reset` attribute as ISO timestamp, or `null`.

### mechanical — water_heater{}

| Field | Content |
|-------|---------|
| `entity_id` | water_heater.* entity |
| `mode` | HA water heater mode string |
| `current_temp_f` | Current water temperature |
| `setpoint_f` | Target temperature |
| `available_hot_water_pct` | Hot water availability % |
| `running` | bool — heating element active |
| `live_power_w` | Current draw in watts |
| `daily_kwh` | Today's energy use in kWh |

### mechanical — sump_pump{}

| Field | Content |
|-------|---------|
| `entity_id` | binary_sensor.* entity |
| `active` | bool — pump running (`on` state) |

### mechanical — motors[]

Populated from entities labeled `zen_plant_motor`. Each entry: `{entity_id, name, domain, area, state}`. Empty list if no entities labeled. `available` flag on the mechanical block reflects motor presence.

### mechanical — water_management{}

Present when any `zen_plant_water_softener`, `zen_plant_auto_shutoff`, or `zen_plant_leak_sensor` entity is labeled. Covers the mechanical water infrastructure outside the main distribution path.

| Subnode | Content |
|---------|---------|
| `water_softener` | List of softener/conditioner sensor nodes — `entity_id`, `name`, `state`. `null` if none labeled. |
| `auto_shutoff` | `{entity_id, state}` for the shutoff valve. State `on` = cutoff engaged (normally-open convention). `null` if none labeled. |
| `leak_sensors` | List of leak probe nodes — `entity_id`, `name`, `state`. `null` if none labeled. |

Grocy chores for water management maintenance are accessible via `chores_by_area homeassistant_area_id=<area>`.

### mechanical — include_inventory

Pass `include_inventory: true` to attach Grocy `room_brief` output to the water heater and hot tub nodes. Calls are made per unique HA area (one call if both share an area, two if separate). Adds `inventory` key to each load node. Requires Grocy to be configured and reachable.

### mode=thermal — Response

Returns `thermal` block — thermal-managed loads distinct from HVAC (not room air).

| Key | Content |
|-----|---------|
| `hot_tub` | `{entity_id, name, setpoint, current_temp, area}` if `zen_plant_hot_tub` labeled, else `{available: false, note: ...}` |
| `freezers` | List of freezer nodes `{entity_id, name, temp}` from `zen_plant_freezer` entities |
| `other_loads` | List of `{type: thermal_load, entity_id, name, state}` from `zen_plant_thermal` entities |

### mode=ignore / mode=unignore

```
zen_dojotools_plant  mode=ignore   target_entity=binary_sensor.garage_lights_sump_pump_active
zen_dojotools_plant  mode=unignore target_entity=binary_sensor.garage_lights_sump_pump_active
```

`mode=ignore` creates the `zen_plant_ignore` label if it doesn't exist, then tags the entity in one call. `mode=unignore` removes the tag. Use for ghost entities or any sensor that should never appear in plant discovery.

---

## home_overview Integration

Room Manager `mode=home_overview` includes a `plant{}` snapshot derived from the same waterfall as `zen_dojotools_plant`. It is summary-only — for depth, call Plant Manager directly.

| Field | Content |
|-------|---------|
| `live_kw` | Whole-home live draw in kW (null if no entity resolved) |
| `water_gal` | Current water reading in gallons (null if no entity resolved) |
| `detail` | `"zen_dojotools_plant — electric | water | hvac | gas | circuits | validate"` |

Entities tagged `zen_rm_ignore` are excluded from the home_overview plant snapshot.

---

## Machine watcher

Flags a finished machine as waiting to be unloaded, and can take its supplies from stock. Needs Spook 6.2.

**Set one up** with `zen_dojotools_plant mode=machine_setup`. It previews unless `confirm_action=true`, and is
safe to run again.

| Field | What to give |
|---|---|
| `machine_name` | e.g. `Dryer`. The done flag is `Dryer Complete`, and supplies carry the label `dryer` |
| `run_entity` | reads `off`, `idle` or `error` when not running ([sensor contract](zen_machine_run_sensor.md)) |
| `machine_component` | the `<x>_manager` label that reports the machine; omit if the running signal has one |
| `feeds` | optional: a machine this one feeds (washer feeds dryer), so its flag clears when that one starts |
| `flag_entity` | optional: use an existing `input_boolean` as the flag |

By hand, the labels are: `zen_machine_run`, `machine_<name>` and `<x>_manager` on the running signal;
`zen_machine_state`, `machine_<name>` and `<x>_manager` on the flag; `feeds_<name>` on the flag, optional.
Flynn creates `zen_machine_run` and `zen_machine_state`. A power reading is a number, not a running signal:
make a Threshold helper from it first.

**What it does.** Five unbroken minutes of running clears the flag. Fifteen quiet minutes ends the run, so a
pause mid-cycle does not count as finished; a run under 20 minutes is not counted. It then sets the flag, takes
each supply's per-run amount from stock ([Inventory](../plugins/grocy.md#machine-supplies)), queues restock and
announces. A person or the agent turns the flag off once the load is out. A machine needs exactly one flag, or
a warning is logged and nothing happens. No real appliance cycle has been observed yet.

While a machine is running or its flag is on, the component's row in the prompt shows it, at any urgency.
