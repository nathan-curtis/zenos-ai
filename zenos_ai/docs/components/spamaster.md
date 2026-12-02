# ZenOS-AI SpaMaster

**Version:** 5.11.2. 5.11.2: with the hot tub calendar unavailable or its read failing, `recent_log` in `status` and `summary` says the calendar is unreadable instead of showing an empty log; `mode=log` still records everything and answers `calendar_logged: false` with `calendar_log_skipped`. 5.11.1. 5.11.0, 5.11.1: scheduled decisions; with To Do missing, `status` and `summary` carry on and the summary says your notes couldn't be read. 5.10.6: "isn't bad" and "no bad readings" aren't faults; "not reliable" is. 5.10.4: `summary` carries the household's open hot tub notes. 5.10.1, 5.10.2: `consumables` answers with its own result (an unknown-action fallback used to replace it), and `action=repoint` moves catalog entries between Grocy products. 5.9.0 and 5.10.0: an Oracle decision host; see [Decisions (KF6.5)](#decisions-kf65). 5.8.0: `summary` judges chemistry against its day: each reading against its 24-hour mean and 6-hour direction (Recorder history). Out of range now but the day in range and not moving away is `<metric>_blip` (1), likely one reading; a confirmed one keeps its score with the mean and direction; `chlorine_falling` (1) warns early. `chemistry.trends_24h` carries the mean and direction. 5.7.2: 5.7.2: on a spa with no water-temperature sensor, `summary` reads the controller's `current_temperature`; a spa with no cover or chemistry sensors simply skips those rules. 5.7.1: `summary` adds `not_heating` (3) and `cover_open_nobody_home` (3). 5.7.0 (#10702, KF6): `summary`, a scored read (urgency 0 to 5) that seeds the new `spamaster` background summary, with the read cert `zenos.spa.read` (in `zenos_agent_basic`). 5.6.0 (#10698): `zenos.actuation.spa_control` also covers `log` when the entry carries a salt boost, a cover close or a setpoint (those actuate), `setup`, and every `consumables` action except `status`. 5.5.x: the name fallbacks scan only their own domain; the chemistry history baseline query runs. 5.5.0: name outputs carry `entity_name` and `device_name`. 5.4.x: cert names in the `zenos.*` namespace. 5.3.0: onboarding gate (an agent without `zenos.agent.basic` gets help and `tool_manifest` only).
**Script:** `zen_dojotools_spamaster`

---

## Overview

Zen DojoTools SpaMaster is the ESPHome hot tub control layer for ZenOS-AI. It provides governed, label-driven control of spa hardware — jets, lights, audio, cover, temperature, and water chemistry — with scene-based mood management and post-soak logging.

Key capabilities:

* Live spa status with self-bootstrapping (no config required for first read)
* Jets, lights, audio, cover, and temperature control
* Water chemistry evaluation against stored or default targets
* Named mood scenes (orchestrates ZenLux + Media Manager)
* Post-soak log with chemistry evaluation, calendar entry, and supply reminders
* Model preset library for common Watkins Wellness / Caldera / Hot Spring hardware
* Salt system support (FreshWater IQ 2020, FreshWater ACE)

SpaMaster orchestrates — it does not own light or audio state. ZenLux owns lights; Media Manager owns audio. SpaMaster calls them.

---

## Migration from calderaspas Plugin

The old `zen_dojotools_spa_manager` script (from `plugins/calderaspas/`) is retired as of ZenOS 2026.6.0. It has been replaced by `zen_dojotools_spamaster` in `dojotools/dojotools_spa_manager.yaml`.

**Migration steps:**

1. Apply `spa_*` labels to your existing spa entities (see Label Taxonomy below)
2. Call `mode=discover` — verify all 8 entity roles are found
3. Call `mode=setup` — creates labels, tags entities, seeds `spa_config` in cabinet
4. Done. Old entity storage is ignored; labels are now authoritative.

The legacy `action` field is still accepted (normalizes to `mode`) for transitional support. No entity ID is ever stored in the cabinet — all resolution is done live from labels at call time.

---

## Hardware Requirements

### ESPHome Integration

SpaMaster requires an ESPHome-connected hot tub controller. Tested with Watkins Wellness / Caldera Spas / Hot Spring hardware on ESPHome CirquitPython integration.

Minimum required entity:

* One `climate.*` entity on the device (setup anchor for discovery)

Everything else is discovered from there or via area scan.

### Supported Models (Preset Library)

Presets are in `dojotools/.spa_presets/`. Load via `mode=setup model_preset=<name>`.

| Preset name | Brand | Series / Trim | Volume | Salt System |
|------------|-------|---------------|--------|-------------|
| `caldera_utopia_florence_2024` | Caldera Spas | Utopia / Florence | 360 gal | FreshWater IQ 2020 |
| `hot_spring_highlife_envoy_nxt_2024` | Hot Spring Spas | Highlife / Envoy NXT | 383 gal | FreshWater ACE |
| `watkins_iq_dealer_mps` | — | MPS / fairy dust protocol | — | FreshWater IQ (MPS mode) |

To add a new model: create `dojotools/.spa_presets/<model_name>.yaml` following the existing format, then reference it in `mode=setup model_preset=<model_name>`.

---

## Label Taxonomy

All labels use the `spa_` prefix. Apply these to your ESPHome entities via `mode=setup` or manually via `zen_dojotools_labels`.

| Label | Domain | Purpose |
|-------|--------|---------|
| `spa_climate` | `climate` | Thermostat / climate entity. **Required.** Setup anchor for device scan. |
| `spa_power` | `switch` | Main I-want-to-use-this-now on/off control. Not the breaker. |
| `spa_jets_l` | `switch` | Left / dual-speed jet pump. Variable-speed capable. |
| `spa_jets_r` | `switch` | Right / single-speed jet pump. |
| `spa_jets_all` | `group` | Jet group entity controlling both pumps. |
| `spa_lights` | `light` / `group` | Light group entity. Falls back to first `light.*` on device. |
| `spa_audio` | `media_player` / `switch` | Audio control entity. |
| `spa_cover` | `cover` | Motorized cover entity. Domain-validated (rejects `update.*`). |

Discovery cascade: spa_climate anchor → device entity fallback → area scan → `hot_tub` area label search. The anchor device's entities include its child devices (HA 2026.9+, Spa Manager 5.5.0).

---

## Setup Flow

### Step 1 — Discover (recommended)

```
mode=discover
```

Scans ESPHome device via climate anchor. Maps all 8 entity roles. Reports missing. Returns entity map and `next_step` advisory. **Read-only — writes nothing.**

`verbose=true` returns full device entity inventory grouped by domain.

### Step 2 — Setup

```
mode=setup
```

Creates `spa_*` label definitions, tags discovered entities, seeds `spa_config` in household cabinet.

Optional:
- `model_preset=<name>` — loads model dimensions, jet config, temperature defaults
- `chem_preset=<name>` — loads chemistry targets and chem system type
- `config_json=<json>` — raw override for any cabinet field

To wipe and start over: `mode=setup  reset=true  confirm=true` (preserves labels and entity tags).

### Step 3 — Verify

```
mode=status
```

Verifies all readings are live. If no cabinet config exists, discover runs inline and returns `setup_advisory`. The tool is always readable even before setup.

---

## Modes

| Mode | Description |
|------|-------------|
| `status` | Live snapshot: temperature, jets, lights, audio, cover, chemistry. Self-bootstraps via inline discovery if not configured. |
| `summary` | (5.7.0) One scored, read-only answer, from the same entities and chemistry profile as `status`: `urgency` 0 to 5, `action_required` (3 or more), `reasons[]` highest first (`too_hot` 5 and `freeze_risk` 5 below 40F; `spa_offline` 3; `chlorine_low` 3; `not_heating` 3 (more than 5F below target, heater not running); `cover_open_nobody_home` 3; `below_range`, `chlorine_high`, `ph_out_of_range`, `orp_low` and `cartridge_due` (under 72 hours) 2; `salt_out_of_range`, `cover_open` and `chemistry_unreadable` 1), `attention[]` with what it read, and the readings and targets. A reading that is not a number is skipped. The seed of the `spamaster` KFC (ambient tier); asking needs no cert, the background summary needs `zenos.spa.read`. Since 5.10.4 it also returns `operator_notes`, the open items on the `hot_tub`-labeled To Do list (completed means resolved; past due is marked stale). A note stating a chemistry sensor fault sets `chemistry.trust`, adds the reason `chemistry_sensor_flagged_by_household` and an attention line, so the readings aren't treated as confirmed. A note that a sensor was replaced or fixed isn't a fault; a past-due open note still counts (5.10.5). |
| `kfc_manifest` | (5.7.0) The `spamaster` KFC definition, consumed by `zen_dojotools_manifest mode=bootstrap_kfc`. |
| `scene` | Concierge: survey capabilities, define/apply/delete named moods (see Scenes below). |
| `discover` | Scan device entity map, identify 8 role assignments, report missing. Does not write. |
| `setup` | Create labels, tag entities, seed spa_config. Safe to re-run. |
| `lights` | `light_state` (on/off), `color`, `zone`, `brightness` (0–100). |
| `jets` | `jets_state` (on/off), `zone` (all/left/right/waterfall), `speed` (low/high for variable-speed pumps). |
| `audio` | `audio_state` (on/off), `audio_volume` (0–100), `audio_source`. Also: `treble`, `bass`, `balance`, `subwoofer` (0–100 each, device-dependent). |
| `temperature` | `target_temperature` in °F (80–104). |
| `cover` | `cover_action`: `open` | `close`. |
| `chemistry` | Strip reading evaluation (`salt_ppm`, `free_chlorine_ppm`, `ph`, `alkalinity_ppm`, `hardness_ppm`) against stored targets. Returns guidance per parameter. Pass `include_history=true` for a per-metric recorder-backed history object — see below. |
| `log` | Post-soak wrap-up: chemistry eval, calendar entry, oxidizer dose calc, optional `close_cover=true`, `set_hold_temp`. Requires `soak_duration_hours` and `soak_persons`. |
| `consumables` | ERP surface: provision catalog from preset, track stock, add to shopping list, log replacements and purchases. See Consumables below. |
| `help` | `help_topic`: `index` | `entities` | `chemistry` | `actions` | `models` |

---

## Chemistry History (`mode=chemistry include_history=true`)

Opt-in, compact-by-default: omitting `include_history` (or passing `false`) returns the exact pre-existing `chemistry` payload with no history object at all. When `true`, each of the four tracked metrics (`chlorine`, `orp_mv`, `salt`, `ph`) gets its own history object, keyed by metric name.

Each metric requires the underlying sensor to be recorder-stats-eligible (a real `unit_of_measurement`, not just a live state) — if it isn't yet, that metric's object is `{"available": false, "reason": "..."}` and no further fields are computed. Once eligible, all four metrics return the same shape:

| Field | Description |
|-------|-------------|
| `window_24h` | `mean`/`min`/`max`/`change` over the last 24h of hourly buckets. |
| `trend_6h` | `slope_per_hour`/`direction` (`rising`/`falling`/`flat`, noise-floored)/`buckets_used` over the last 6 buckets. |
| `coverage` | `buckets`/`expected` (24)/`coverage_pct` — how much of the expected 24h window actually has data. |
| `status_vs_profile` | `below`/`within`/`above` the active chemistry profile's target range for this metric. |
| `baseline_7d` | `mean`/`stdev`/`days_used` — a separate 7-day daily-mean lookup via `zen_dojotools_history` (the 24h-only `+history` inspect path can't reach this far back). |
| `threshold_provenance` | `profile`/`authority` — which profile's targets `status_vs_profile` was evaluated against, and where that profile came from. Reused from earlier profile resolution in the same call, not recomputed. |
| `freshness` | `latest_bucket_age_hours`/`live_reading_age_hours`/`resolution` — kept as two separate ages on purpose: a stats bucket can lag well behind the live reading. |
| `excursion_24h` | `estimated_hours_outside`/`buckets_used`/`basis`/`qualified` — count of hourly buckets whose mean falls outside the active profile's range. Deliberately bucket-resolution, not inferred from the day mean alone; `basis` always reports `hourly_bucket_count` so a caller knows the precision it's working with. |

All four fields (`baseline_7d`, `threshold_provenance`, `freshness`, `excursion_24h`) are additive — `window_24h`/`trend_6h`/`coverage`/`status_vs_profile` are unchanged from the original history shape.

---

## Identity Gate (2026-08-16)

Before this date, jets/lights/water-temperature/cover actuation had zero auth of any kind — the same shape of gap `zenos.actuation.climate_control` closed earlier the same day, surfaced by the audit that also found ZenZork's raw lock/cover end-run (see the ZenZork readme's Identity Gate note).

New `zenos.actuation.spa_control` certification, cert-only tier (no live-ack requirement — same shape as `zenos.actuation.lighting_control`/`zenos.actuation.climate_control`; spa equipment isn't treated as exterior-security-grade). Gates every real setter mode: `scene`, `lights`, `jets`, `temperature`, `cover`. Since 5.6.0 (#10698) it also gates `setup`, every `consumables` action except `status`, and a `log` entry that actuates (a salt boost, a cover close or a setpoint); a plain log entry stays open. `discover`, `status`, `chemistry`, `help`, `consumables status` and `audio` stay open: `audio` is out of scope for this cert (it's media_player volume/source control, not spa hardware). `cert_scope` deny hard-blocks a specific target the same way every other gated tool in this arc does. Grant via `zen_dojotools_persona_editor mode=cert_req_grant cert_component=zenos.actuation.spa_control`. See the [Security & Certification System operator manual](../getting_started/security_certification_manual.md).

---

## Lights

| Field | Values |
|-------|--------|
| `light_state` | `on` / `off` |
| `color` | `Violet` \| `Blue` \| `Cyan` \| `Green` \| `White` \| `Yellow` \| `Red` \| `Cycle` |
| `zone` | `all` \| `underwater` \| `exterior` \| `waterfall` \| `topside` |
| `brightness` | 0–100 |

ZenLux owns light scenes. Use `mode=scene` to combine lighting with jets, audio, and cover in a named mood.

---

## Scenes

Named moods combine lights + jets + audio + cover + temperature.

SpaMaster orchestrates — ZenLux fires the light scene, Media Manager handles audio.

```
mode=scene  action=define  mood_name=romantic  scene_entity=scene.hot_tub_warm_glow
  jets_zone=all  jets_speed=low  audio_source=Spotify  audio_volume=35  open_cover=true
```

```
mode=scene  action=apply  mood_name=romantic
```

```
mode=scene  action=survey
```

`survey` returns discovered HA scenes in the hot tub area (from ZenLux) and stored mood definitions from cabinet.

Actions: `survey` | `define` | `apply` | `delete`

Moods stored in cabinet key `spa_scenes`.

---

## Chemistry

### System Types

| System | Description |
|--------|-------------|
| `saltwater` | FreshWater IQ 2020 (Caldera Spas) — Watkins recommended baseline |
| `saltwater_ace` | FreshWater ACE (Hot Spring) |
| `saltwater_iq` | FreshWater IQ with MPS / fairy dust dealer protocol |

### Profiles

**`watkins_recommended`** — manufacturer published targets

| Parameter | Range | Target |
|-----------|-------|--------|
| Salt | 1500–2000 ppm | 1750 ppm |
| Free chlorine | 1–5 ppm | 3 ppm |
| pH | 7.2–7.8 | 7.4 |
| Alkalinity | 40–120 ppm | 80 ppm |
| Calcium hardness | 25–75 ppm | 50 ppm |
| ORP minimum | 600 mV | — |

**`mps_mode`** — dealer / owner MPS (fairy dust) protocol

| Parameter | Range | Notes |
|-----------|-------|-------|
| Salt | 2200–2600 ppm | Dealer band, above Watkins published |
| MPS dose | 0.5 tsp / bather / 30 min | 40% MPS strength assumed |
| Sensor distrust window | 24 h post-MPS | TDS elevated; reading advisory returned |
| Chloramine warning | 0.4 ppm combined | |

### Correction Guidance

| Problem | Action |
|---------|--------|
| pH high | pH Down (sodium bisulfate) to skimmer; retest 30 min |
| pH low | pH Up (sodium carbonate) to skimmer; retest 30 min |
| Chlorine low | Check salt system output; granules to boost |
| Salt low | Add salt directly; 24 h to dissolve |
| Salt high | Verify panel indicator first; partial drain if confirmed |
| Alkalinity low | Sodium bicarbonate to skimmer; adjust pH after |
| Alkalinity high | Aerate with jets; pH Down lowers both |
| Hardness low | Calcium hardness increaser (foam/etching risk if untreated) |

**Adjustment sequence:** alkalinity first → pH → sanitizer.

---

## Post-Soak Log

`mode=log` is the structured end-of-soak routine.

Required fields:
- `soak_duration_hours`
- `soak_persons`

What it does:
1. Evaluates current chemistry against profile targets
2. Calculates MPS oxidizer dose (if mps_mode active)
3. Optionally: `boost_chlorine=true`, `close_cover=true`, `set_hold_temp=<°F>`
4. Creates HA calendar entry with soak summary
5. Adds supply todos if chemistry correction needed

---

## Consumables

`mode=consumables` is the ERP surface for spa supply tracking. It integrates with Grocy for inventory, shopping lists, and scheduled maintenance chores.

For the shared Grocy inventory contract used by SpaMaster and AutoVac, see [Grocy Inventory Component](../plugins/grocy.md).

### Actions

| Action | Description |
|--------|-------------|
| `provision` | Builds parts + chem catalog from a model preset using `provision_bom` — handles unit resolution, product create/find, meta update, HA label tagging (`spamaster,spamaster_part` / `spamaster,spamaster_chem`), chore create/find, chore tagging, and stock seed. Two BOM calls: parts + chem supplies. Idempotent — safe to re-run. |
| `status` | Returns catalog with current stock levels, last-replaced dates, reorder flags. |
| `add_to_shopping` | Adds flagged items to a Grocy shopping list. |
| `log_replaced` | If `chore_id` set: executes chore (handles stock internally). If no chore: consumes installed unit from `storage_location_id`. Always: opens next spare via `stock_open_item` — Grocy moves it to the install slot. Requires `part`. |
| `log_purchased` | Records a supply purchase (quantity received). Requires `part`. `amount` defaults to 1; decimals supported. |

### Fields

| Field | Description |
|-------|-------------|
| `action` | Sub-action: `status` \| `provision` \| `add_to_shopping` \| `log_replaced` \| `log_purchased` \| `repoint` |
| `part` | Supply key from spa catalog (required for `log_replaced`, `log_purchased`) |
| `amount` | Quantity for `log_purchased` (default 1, decimals supported) |
| `force` | Re-run provision even if catalog already exists. Stock is preserved. |

### Provision

Provision links a spa model preset to Grocy ERP. Run once after `mode=setup`:

```
mode=consumables  action=provision  model_preset=caldera_utopia_florence_2024
```

What it does:
1. Creates a Grocy location matching the HA area name (skips if exists)
2. Calls `provision_bom` twice (parts + chem supplies separately with different HA label sets) — resolves units, creates/finds products with correct `unit_id` at creation time, applies meta (`move_on_open`, `to_location_id`), tags with `spamaster,spamaster_part` or `spamaster,spamaster_chem`, creates/finds chores, seeds installed stock for new products
3. Stores the full catalog in cabinet key `spa_consumables`

Re-provision with `force=true` rebuilds the whole catalog: it clears the catalog's chore links and makes new products for any name it doesn't find. **Never use it to move the catalog to another product.**

### Repoint

```
mode=consumables  action=repoint  config_json={"old_product_id": 531, "new_product_id": 1301}
```

Moves the catalog entries (parts and chemical supplies) that hold the old Grocy product id to the new one, and changes nothing else in `spa_config`. Inventory's [`product_unit_repair`](../plugins/grocy.md#product-unit-repair) calls it when a spa part's product is replaced.

---

## Decisions (KF6.5)

SpaMaster is a host for [Oracle](../scripts/zen_dojotools_oracle_readme.md), the decision service (KF6.5 preview, off until the operator turns decision mode on). The bind runs the `summary` computation in the same run (the script is single, so it never calls itself).

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `summary_refresh` | Does the spa differ enough from the last spa summary that a fresh one is warranted? | `keep` / `refresh` (refreshes the `spamaster` kata) | none |
| `chemistry_attention` | Does the spa's chemistry warrant attention? The rules come first, without a model: an offline spa or a missing chlorine or pH reading is insufficient_evidence, and a reading the rules score out of range is always attention. Only blips and drifts are judged. Advice only: it never certifies the water safe and never doses. | `attention` / `nominal` | none |
| `maintenance_advance` | Should the sanitizer cartridge replacement be brought forward? Due by the rule (under 72 hours) is advance, more than 720 hours left is hold and no reading is insufficient_evidence, all without a model. | `advance` / `hold` | none |
| `sensor_trust` | Do the chemistry readings look trustworthy against their own day? subject= may name one metric (chlorine, ph, orp, salt). Offline or no 24 hour history is insufficient_evidence, without a model. | `suspect` / `trusted` | `subject=` optional |
| `soak_ready` | Is the spa ready for a soak? Offline or missing chlorine or pH is insufficient_evidence, a hard problem (chemistry out of range, too hot, freeze risk, not heating, below range) is not_ready and nothing flagged is ready, all without a model; only minor flags are judged. Advice only: it never certifies the water safe. | `ready` / `not_ready` | none |

Every template's model question is one `noul` at 0.6 and 0.35 unless the table says it's a choice (the chosen option wins at 0.5 or more). Anything in between, or a missing reading, is `insufficient_evidence`, never a confident answer. Each answer is advice: nothing is changed by a decision.

**Certs:** `zenos.decision.use`, `zenos.decision.component.spamaster` (level 1, declared in the tool's `tool_manifest`) and `zenos.spa.read`, plus the operator's decision switch. Decide through [Oracle](../scripts/zen_dojotools_oracle_readme.md): `zen_dojotools_oracle mode=decide host=spamaster decision_template=<id>`.

`soak_ready` never certifies the water safe: it says whether anything flagged stands in the way. A spa with no chemistry sensors is `insufficient_evidence`, never "fine".

---
## Cross-Tool Awareness

When `spa_climate` is detected in any area by other tools, they surface a `spa_master` pointer in their response:

* **Room Manager** (`domain_routing.spa`): `zen_dojotools_spamaster — all spa intents: chemistry, jets, cover, lights, audio, temperature. area=<id>`
* **ZenLux**: surfaces `spa_master` note when spa climate entity detected
* **Climate Manager**: surfaces `spa_master` note
* **Camera**: surfaces `spa_master` note in area context

No explicit config needed — detection is automatic via `spa_climate` label.
