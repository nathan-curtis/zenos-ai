# ZenOS-AI SpaMaster

> **2027.1.0 (5.23.0):** consumables treats a maintenance action as work, not stock. See [Consumables](#consumables).

> **2027.1.0 (5.21.0 to 5.22.1):** the timeline shows water temperature, power and jet minutes beside each sample, and after 3 days at one generator setting says whether chlorine is rising, falling or holding (advisory only). Treatment answers list open spa tasks and running spa timers. Alert rows carry a stable key and a level, and readings are shown at measurement precision.

> **2027.1.0 (5.18.0 to 5.20.0):** status, chemistry, summary and the water chemistry readout show the last chemistry sample and the next expected one, and `include_history` adds a 24 hour timeline of samples beside what the spa was doing. After a treatment, chemistry says whether a sample has landed since it. These read Recorder history (Home Assistant 2026.12); older versions answer unknown. Nothing is stored.

> **2027.1.0 (5.17.1):** hot tub chore titles carry no reading, so a moved value no longer makes a second chore. Chores made under the old titles stay open until you close them.

> **2027.1.0 (5.16.0, 5.16.1):** a stale, unavailable or just restarted spa controller gives no dose estimate from its readings; a spa with no heartbeat entity behaves as before. The cartridge block adds `due_date` and `generating_hours`, and the monitoring sensor's remaining life is also given in days.
>
> **5.17.0, breaking:** `monitor_sensor` answers `remaining_hours`, `remaining_days` and `warn_remaining_hours` (they were `hours`, `days` and `warn_hours`), the raw reading is `monitor_remaining_hours`, and the household fact is `iq_monitor_sensor_remaining_hours`. These say life left, not age.

> **2027.1.0:** (5.16.0) when the controller heartbeat is stale, unavailable or just restarted, its readings are not trusted and no dose is estimated from them. A spa with no heartbeat entity behaves as before. The salt cartridge block adds a replacement date and generating hours.

**Version:** 5.16.0. 5.15.0: MPS exposure has four explicit states and a stored record (see [MPS exposure](#chemistry)). 5.12.0 to 5.14.0: one manufacturer reference and one evaluator judge every reading (see [Chemistry](#chemistry)); the IQ "salt" sensor is TDS, never NaCl; the monitoring sensor's life is not the salt generator's cartridge; doses are a computed plan with stated assumptions; cross-signal diagnostics; the generator's own telemetry; Display readouts; validated, previewed and read-back `setup`; and a `provision` that books no stock. No re-setup is needed: an existing install keeps working. 5.11.2: with the hot tub calendar unavailable or its read failing, `recent_log` in `status` and `summary` says the calendar is unreadable instead of showing an empty log; `mode=log` still records everything and answers `calendar_logged: false` with `calendar_log_skipped`. 5.11.1. 5.11.0, 5.11.1: scheduled decisions; with To Do missing, `status` and `summary` carry on and the summary says your notes couldn't be read. 5.10.6: "isn't bad" and "no bad readings" aren't faults; "not reliable" is. 5.10.4: `summary` carries the household's open hot tub notes. 5.10.1, 5.10.2: `consumables` answers with its own result (an unknown-action fallback used to replace it), and `action=repoint` moves catalog entries between Grocy products. 5.9.0 and 5.10.0: an Oracle decision host; see [Decisions (KF6.5)](#decisions-kf65). 5.8.0: `summary` judges chemistry against its day: each reading against its 24-hour mean and 6-hour direction (Recorder history). Out of range now but the day in range and not moving away is `<metric>_blip` (1), likely one reading; a confirmed one keeps its score with the mean and direction; `chlorine_falling` (1) warns early. `chemistry.trends_24h` carries the mean and direction. 5.7.2: 5.7.2: on a spa with no water-temperature sensor, `summary` reads the controller's `current_temperature`; a spa with no cover or chemistry sensors simply skips those rules. 5.7.1: `summary` adds `not_heating` (3) and `cover_open_nobody_home` (3). 5.7.0 (#10702, KF6): `summary`, a scored read (urgency 0 to 5) that seeds the new `spamaster` background summary, with the read cert `zenos.spa.read` (in `zenos_agent_basic`). 5.6.0 (#10698): `zenos.actuation.spa_control` also covers `log` when the entry carries a salt boost, a cover close or a setpoint (those actuate), `setup`, and every `consumables` action except `status`. 5.5.x: the name fallbacks scan only their own domain; the chemistry history baseline query runs. 5.5.0: name outputs carry `entity_name` and `device_name`. 5.4.x: cert names in the `zenos.*` namespace. 5.3.0: onboarding gate (an agent without `zenos.agent.basic` gets help and `tool_manifest` only).
**Script:** `zen_dojotools_spamaster`

---

## Overview

Zen DojoTools SpaMaster is the ESPHome hot tub control layer for ZenOS-AI. It provides governed, label-driven control of spa hardware — jets, lights, audio, cover, temperature, and water chemistry — with scene-based mood management and post-soak logging.

Key capabilities:

* Live spa status with self-bootstrapping (no config required for first read)
* Jets, lights, audio, cover, and temperature control
* Water chemistry judged against one manufacturer reference, with the owner's own setpoint kept apart and labeled
* Computed dose plans (with their assumptions) and cross-signal diagnostics, never label doses
* Salt generator telemetry and Display readouts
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

To commission a model that has no preset, use `mode=setup config_json=...` (see [Commissioning](#commissioning-setup-config_json)). It is merged recursively over the presets and what is stored, so a nested value never drops its siblings, and sections you don't name stay as they are. An agent can research a model and propose the JSON; a certified operator applies it (`zenos.actuation.spa_control`, no new cert).

| Section | Shape |
|---------|-------|
| `model` | `manufacturer`, `brand`, `series`, `trim`, `year`, `volume_gal` (or `volume_l`), `capacity`, `salt_system` and so on. The volume must be a number above 0; liters are derived from gallons. |
| `jets` | Free-form pump and seat names. |
| `temp` | `min_f`, `max_f`, `default_hold`, with `min_f` below `max_f`. |
| `chem` | Per profile: `tds_min`, `tds_max`, `tds_target`, `nacl_min`, `nacl_max`, `nacl_target`, `chlorine_min`, `chlorine_max`, `ph_min`, `ph_max`, `alk_min`, `alk_max`, `hard_min`, `hard_max`, `orp_min`, `monitor_sensor_hours_warn`. Numbers, 0 or more, a minimum not above its maximum, pH 14 or less. Owner values only: the manufacturer reference is not stored here. |
| `parts` | OEM parts the household replaces, by key: `name_suffix`, `sku`, `category`, `min_stock`, `chore_period_days`, `chore_name_suffix`, `chore_note`, `wear_sensor_key`, `wear_threshold`, `best_before_days` (-1 never; unstated, parts never expire and chemicals keep 730 days), `compatible_models`, `quantity`, `uom`, `source`. |
| `chem_supplies` | The same shape as `parts`, for consumables (`unit`, `doses_per_container`). |
| other | `chem_profile_active`, `mps_strength_pct` (0 to 100). |

**A part number is never invented.** `sku` is text or null. An OEM part number, a range or a model's compatibility is never made up: leave it null and say so in `source`.

```
mode=setup  preview=true  config_json={"model": {"manufacturer": "Example Mfg", "series": "Example", "volume_gal": 400},
  "parts": {"monitor_sensor": {"name_suffix": "IQ monitoring sensor", "sku": null, "category": "salt_system",
  "min_stock": 1, "chore_period_days": 60, "chore_name_suffix": "Replace IQ monitoring sensor", "source": "owner manual"}}}
```

Re-call with `confirm=true` to apply. `mode=consumables action=provision` then builds the catalog from the preset's parts and chem supplies with your custom `parts` and `chem_supplies` merged over them by key; stock, mappings and the rest of the config are untouched.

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
| `summary` | (5.7.0) One scored, read-only answer, from the same entities and chemistry profile as `status`: `urgency` 0 to 5, `action_required` (3 or more), `reasons[]` highest first (`too_hot` 5 and `freeze_risk` 5 below 40F; `spa_offline` 3; `chlorine_low` 3; `not_heating` 3 (more than 5F below target, heater not running); `cover_open_nobody_home` 3; `below_range`, `chlorine_high`, `ph_out_of_range`, `orp_low`, `monitor_sensor_due` and `monitor_sensor_invalid` 2 (a red `tds_out_of_range` is 2, a yellow one is 1); `monitor_sensor_expired` 3; `monitor_sensor_unavailable`, `cover_open` and `chemistry_unreadable` 1; `diag_*` findings at their own severity; and the generator findings (`generator_cartridge_due`, `generator_error`, `salt_strip_test_overdue`, `panel_level_differs`). Each out-of-range chemistry reason becomes `<metric>_blip` (1) when the 24 hour mean is in range and not moving away, and `chlorine_falling` (1) warns early), `attention[]` with what it read, and the readings and targets. A reading that is not a number is skipped. The seed of the `spamaster` KFC (ambient tier); asking needs no cert, the background summary needs `zenos.spa.read`. Since 5.10.4 it also returns `operator_notes`, the open items on the `hot_tub`-labeled To Do list (completed means resolved; past due is marked stale). A note stating a chemistry sensor fault sets `chemistry.trust`, adds the reason `chemistry_sensor_flagged_by_household` and an attention line, so the readings aren't treated as confirmed. A note that a sensor was replaced or fixed isn't a fault; a past-due open note still counts (5.10.5). |
| `kfc_manifest` | (5.7.0) The `spamaster` KFC definition, consumed by `zen_dojotools_manifest mode=bootstrap_kfc`. |
| `scene` | Concierge: survey capabilities, define/apply/delete named moods (see Scenes below). |
| `discover` | Scan device entity map, identify 8 role assignments, report missing. Does not write. |
| `setup` | Create labels, tag entities, seed spa_config. Safe to re-run. `config_json` is validated before any label, tag or cabinet write; `preview=true` shows the diff and writes nothing; it applies only with `confirm=true`, then reads the config back (`readback.verified`). See [Commissioning](#commissioning-setup-config_json). |
| `lights` | `light_state` (on/off), `light_color`, `light_zone`, `light_brightness` (0–100), `cycle_speed` (with `light_color=Cycle`). |
| `jets` | `jets_state` (on/off), `jets_zone` (all/left/right/waterfall), `jets_speed` (low/high for variable-speed pumps). |
| `audio` | `audio_state` (on/off), `audio_volume` (0–100), `audio_source`. Also: `treble`, `bass`, `balance`, `subwoofer` (0–100 each, device-dependent). |
| `temperature` | `target_temperature` in °F (80–104). |
| `cover` | `cover_action`: `open` | `close`. |
| `chemistry` | Evaluates the live sensors and any strip readings (`salt_ppm`, `free_chlorine_ppm`, `ph`, `alkalinity_ppm`, `hardness_ppm`, `orp_mv`) against the reference. Returns the band, the active range, a dose plan where one can be computed, and the current-reading diagnostics. `hours_since_mps` (0 to 48) or `days_since_mps` say how recently MPS was added, and override the stored record for that call; with neither, the stored record is used. See MPS exposure under Chemistry. Pass `include_history=true` for a per-metric recorder-backed history object — see below. |
| `log` | Post-soak wrap-up: chemistry eval, calendar entry, chores, optional `close_cover=true`, `set_hold_temp`. Requires `soak_duration_hours` and `soak_persons`. A separate form, `mps_record=added` or `mps_record=never`, records when MPS was last added; it takes no other log field. See MPS exposure under Chemistry. |
| `display_bind` | (5.13.0) Builds one of the spa's Display readouts (`spa_overview`, `water_chemistry`, `salt_generator`) for Display. Read-only, house scope, behind `zenos.spa.read`. See [Display readouts](#display-readouts). |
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

New `zenos.actuation.spa_control` certification, cert-only tier (no live-ack requirement — same shape as `zenos.actuation.lighting_control`/`zenos.actuation.climate_control`; spa equipment isn't treated as exterior-security-grade). Gates every real setter mode: `scene`, `lights`, `jets`, `temperature`, `cover`. Since 5.6.0 (#10698) it also gates `setup`, every `consumables` action except `status`, and a `log` entry that actuates (a salt boost, a cover close or a setpoint); a plain log entry stays open. Recording MPS with `log mps_record` is gated by the same cert. `discover`, `status`, `chemistry`, `help`, `consumables status` and `audio` stay open: `audio` is out of scope for this cert (it's media_player volume/source control, not spa hardware). `cert_scope` deny hard-blocks a specific target the same way every other gated tool in this arc does. Grant via `zen_dojotools_persona_editor mode=cert_req_grant cert_component=zenos.actuation.spa_control`. See the [Security & Certification System operator manual](../getting_started/security_certification_manual.md).

---

## Lights

| Field | Values |
|-------|--------|
| `light_state` | `on` / `off` |
| `light_color` | `Violet` \| `Blue` \| `Cyan` \| `Green` \| `White` \| `Yellow` \| `Red` \| `Cycle` |
| `light_zone` | `all` (default) \| `underwater` \| `exterior` \| `waterfall` \| `topside` |
| `light_brightness` | 0–100 (mapped to the controller's 0–5 intensity scale) |
| `cycle_speed` | `Off` \| `Slow` \| `Normal` \| `Fast`, when `light_color=Cycle` |

ZenLux owns light scenes. Use `mode=scene` to combine lighting with jets, audio, and cover in a named mood.

---

## Scenes

Named moods combine a lighting scene with jets, audio and the cover. A mood stores the scene entity, `jets_zone` and `jets_speed`, `audio_source` and `audio_volume`, and `open_cover`, and an optional note.

SpaMaster orchestrates — ZenLux fires the light scene, Media Manager handles audio.

| Field | Use |
|-------|-----|
| `mood` | The mood's name. Omit it to survey. |
| `save_scene` | `true` defines (and stores) the mood. Needs `mood` and `scene_entity`. |
| `delete_scene` | `true` removes the stored mood. Needs `mood`. |
| `scene_entity` | The Home Assistant `scene.*` that holds the lighting. It must exist. |
| `jets_zone`, `jets_speed` | Defaults `all` and `high`. |
| `audio_source`, `audio_volume` | A source the audio entity doesn't offer is not stored. |
| `open_cover` | Open the cover when the mood is applied. |
| `scene_note` | A note stored with the mood, such as a chemistry reminder. |
| `soak_persons`, `soak_duration_hours` | Optional. Bathers and hours for the post-soak MPS dose calculation when the mood is applied. |

```
mode=scene  mood=romantic  save_scene=true  scene_entity=scene.hot_tub_warm_glow
  jets_zone=all  jets_speed=low  audio_source=Spotify  audio_volume=35  open_cover=true
```

```
mode=scene  mood=romantic
```

```
mode=scene
```

With no `mood`, `mode=scene` surveys: the discovered scenes in the hot tub area (from ZenLux), the audio sources, and the stored moods from the cabinet. With a `mood` and no flag it applies the stored mood.

Moods stored in cabinet key `spa_scenes`.

---

## Chemistry

### System Types

| System | Description |
|--------|-------------|
| `saltwater` | FreshWater IQ 2020 (Caldera Spas) — Watkins recommended baseline |
| `saltwater_ace` | FreshWater ACE (Hot Spring) |
| `saltwater_iq` | FreshWater IQ with MPS / fairy dust dealer protocol |

### The manufacturer reference

`custom_templates/zenos_ai/zen_spa_chem.jinja` holds every band once, and status, chemistry, summary, history, log, help and the decisions all read it. It names its sources by title, part number, revision and page (the Watkins FreshWater IQ Dealer Service Guide and the owner manual). An owner setpoint is a separate input: it is labeled `owner` and the manufacturer band is always reported beside it.

| Analyte | Green range | Red cut points | Notes |
|---------|-------------|----------------|-------|
| IQ TDS (the sensor's "salt") | 1901–2500 ppm | low under 1750, high over 3000; yellow between | Conductivity. Never compared with NaCl. |
| Free chlorine | 1–5 ppm | low under 0.5, high over 6 | |
| pH | 7.2–7.8 | low under 7, high over 8 | |
| Salt (NaCl, test strip) | 1500–2000 ppm | none published | Strip reading only; target 1750. Never derived from TDS: with no strip it is `unknown`. |
| Total alkalinity | 40–120 ppm | none published | Target 80. |
| Calcium hardness | 25–75 ppm | none published | Target 50. |
| Phosphate | 0–300 ppb | none published | Target under 150. |
| ORP | 600 mV and up | none | A local heuristic, not a manufacturer value. |

A band is `green`, `low_yellow`, `low_red`, `high_yellow`, `high_red`, or just `low` or `high` where the manufacturer gives no severity cut points. A value that is not a number is `unknown`; a missing reading is never read as fine. The green end point wins where ranges overlap. Each reading also carries a quality: `ok`, `unknown`, `offline`, `interference`, and the named but unmodelled `expired`, `init24h` and `stale`. Only `ok` is trusted; a reading that isn't trusted is still judged, and says so.

**The monitoring sensor is not the salt generator.** `iq_hoursleft` is the IQ monitoring sensor's remaining life: `due` (more than 0 hours and at most `monitor_sensor_hours_warn`, default 1440), `expired` (0), `invalid` (negative), `unavailable` or `ok`. A missing, zero or negative reading is never nominal. The generator's own telemetry is a separate block (see [Salt generator](#salt-generator)).

**MPS exposure.** The Watkins manual prohibits MPS with the IQ monitor. While MPS exposure is recent or unknown, the IQ readings for chlorine, TDS, pH and ORP are marked `interference` and are not trusted: no dose is produced from them, the summary marks those rows `unconfirmed`, and the recommendation asks for a strip first. A strip value you supply for an analyte stays trusted. Exposure is resolved once per call and is one of `never`, `recent` (under 7 days since the last dose), `elapsed` (7 days or more), `unknown` (an `mps_mode` profile with nothing recorded and nothing passed) or `not_applicable` (a profile that does not use MPS). `never` and `elapsed` read as `as_measured`; `recent` and `unknown` stay untrusted until a strip reading of the same analyte agrees. The order is: the caller's `hours_since_mps`, then the caller's `days_since_mps` (an explicit value wins and is never written), then the stored record, then `unknown` or `not_applicable`. The answer carries `mps_source` (`caller`, `stored` or `none`) and `mps_last_added_at`.

**Recording MPS.** `mode=log mps_record=added` (with `mps_hours_ago`, 0 to 8760, to backdate it) or `mps_record=never` stores one drawer, `spa_mps`, in the household cabinet, holding the state and when MPS was last added. It is behind `zenos.actuation.spa_control`, stands alone (refused with any other log field), and is read back before it answers ok. `never` is refused when an application is already stored. The summary, the chemistry answer, Display and Oracle all read the stored record with no caller input. A household on the `mps_mode` profile reads `unknown` until it records once: `mps_record=never` if the spa has never been dosed, or `mps_record=added` (with `mps_hours_ago` if it was earlier).

### Profiles

**`watkins_recommended`** — the manufacturer reference above. The profile copy a cabinet may still hold is no longer used as a range.

**`mps_mode`** — dealer / owner MPS (fairy dust) protocol

| Parameter | Value | Notes |
|-----------|-------|-------|
| TDS setpoint | 2200–2600 ppm, target 2400 (`tds_min`, `tds_max`, `tds_target`) | The owner's own setpoint for the IQ conductivity sensor, labeled `owner`. Above the manufacturer green band; no drain unless the panel shows high/red or a strip confirms. |
| Salt (NaCl) | Manufacturer range | Unchanged. |
| MPS dose | 0.5 tsp / bather / 30 min | 40% MPS strength assumed |
| Sensor distrust | While exposure is recent or unknown | See MPS exposure above |
| Chloramine warning | 0.4 ppm combined | |

An existing cabinet keeps working: in `mps_mode`, stored `salt_min`, `salt_max` and `salt_target` are read as the owner's TDS setpoint; in any other profile they are read as NaCl. New `tds_*` and `nacl_*` keys win over the legacy ones, and adopting them is optional. `iq_hours_warn` is replaced by `monitor_sensor_hours_warn`; the old stored value is ignored.

### Sources

Every band is attributed. The reference carries these two sources, by title, part number, revision, date and page:

- Watkins FreshWater IQ Dealer Service Guide, PN 63581 Rev B, July 2024, printed p89 (TDS, chlorine, pH, alkalinity, hardness, phosphate).
- Watkins owner manual, PN 305324 Rev A, Jan 2024, p7 (NaCl, monitoring sensor replacement).

ORP is a local heuristic, not a manufacturer value. For the manufacturer's own guidance, contact Watkins customer service or an authorized dealer. As printed in the owner manual (Rev A, Jan 2024): US 1-800-999-4688 ext 8432; international +1 760-598-6464 ext 8432; customerservice@watkinsmfg.com; Monday to Friday 8-5 Pacific. These are as printed, not verified live. The owner manual is the [FreshWater Smart Monitoring System Owner's Manual](https://www.calderaspas.com/wp-content/uploads/2024/02/FreshWater-Smart-Monitoring-Owners-Manual.pdf) (Part #305324, Rev. A, 1/24); the manufacturer's literature library and your authorized dealer are the other places to look. The manual says to consult your authorized dealer first, and warranty details are in the Start-up Kit Quick Start Guide (PN 63693).

### The panel's five meters

The spa's touch panel shows the system as five status meters (owner manual, printed page 3): **Chlorine, pH, Salt, Sensor and Cartridge**. Each is a pressable button. Chlorine, pH, Salt and Sensor open a detail recommendation screen; Cartridge opens the salt system control, not a recommendation. A meter turns yellow or red when its value leaves the green band, and the spa home screen shows one indicator, red taking priority over yellow. A notification is cleared when its detail screen is viewed and isn't reposted for 24 hours; if the value is still yellow or red after that, it shows again.

- **Sensor** tracks the monitoring sensor's life. It drops slowly toward yellow; at yellow about two months remain, and the system stops taking readings once it is red. This is what SpaMaster reports as the monitoring sensor's state, and its default warning of 1440 hours is that two months.
- **Salt** has low red, low yellow and green bands.
- **Chlorine** recommendations adjust the salt system's output level: high red decrease by 2, high yellow decrease by 1, green no action, low yellow increase by 1, low red increase by 1 and boost.
- **Start-up.** After the controller and sensor are installed, it can take 24 hours before the system is fully functional. Meanwhile chlorine and pH aren't shown and the panel says "24 hour initialization period"; salt values are shown. That is the `init24h` quality below.

The manual's safety page says not to use the system with FreshWater Mineral Spa Sanitizer or other silver nitrate products, ozone, bromine or MPS, and that it isn't compatible with bromine or BaquaSpa (biguanide). Don't use calcium hypochlorite or trichlor tablets, or splash-free or scented liquid chlorine or bleach. Chlorine should stay at 1 to 5 ppm. It recommends supplemental 5-way strips for alkalinity and calcium hardness.

### Reading quality

Each sensor reading carries a quality, and only `ok` is trusted:

| Quality | Meaning |
|---------|---------|
| `ok` | A number from an available sensor, with no reason to doubt it. |
| `unknown` | Not a number. |
| `offline` | The entity is unavailable. |
| `interference` | MPS exposure is `recent` (from `hours_since_mps`, `days_since_mps` under 7, or the stored record), or `unknown` in the `mps_mode` profile. Elapsed time alone never restores trust; a strip reading of the same analyte does. |
| `expired`, `init24h`, `stale` | Named in the reference but not modelled: the sensor data here has no source for them. `init24h` is the 24 hour start-up after a sensor change. |

A reading that isn't trusted is still judged, and says so.

### Manual tests

The IQ sensors do not measure total alkalinity, calcium hardness or phosphate. Test them with strips or a kit: alkalinity and hardness every two weeks, phosphate every two weeks (`phosphate_test_interval_days`, per the setup profile), and salt with a NaCl strip (the generator findings warn when the last salt test is more than `manual_test_interval_days` old, 14 by default).

- A **strip reading wins over the sensor** for the same analyte, and a strip never stands in for a different one. When the IQ sensor is offline or unreadable, a strip of the same analyte is the evidence.
- **No strip NaCl:** salt is `unknown` and no amount is given; there is no TDS-to-NaCl estimate.
- **No alkalinity or hardness strip:** the answer says the IQ sensor does not measure it, and a pH amount is withheld without a measured total alkalinity.
- **An old strip:** a strip reading is a value you pass in the call (`salt_ppm`, `free_chlorine_ppm`, `ph`, `alkalinity_ppm`, `hardness_ppm`); SpaMaster doesn't store it or age it, so pass a fresh one. The one aged test is the salt strip, through the generator's days-since-last-test finding. A reading under recent or unknown MPS exposure is not trusted until a strip of the same analyte confirms it.

### Dose plans

SpaMaster computes a plan, never a label dose. Each answer carries the grams, the scoops (from the container data in the preset), a first addition (half), the prediction, the assumptions and the limits, and says `verified: false`.

- **pH** comes from the carbonate equilibrium: total alkalinity, pH, water temperature and volume, with the equilibrium constants corrected for temperature, and the product's purity. A pH amount needs a **measured total alkalinity**; without one the live pH estimate is withheld, the recommendation asks for an alkalinity strip, and the computed figure appears only as `estimates.ph.hypothetical`, marked planning only.
- **Alkalinity** from sodium bicarbonate equivalents, with the resulting pH solved. When alkalinity is also low it is fixed first and pH is retested.
- **Chlorine** is ppm × liters / (1000 × the product's available chlorine).
- **Salt** grams = (target NaCl − measured NaCl) × liters / 1000, only from a strip NaCl and a known volume (the answer reports where the volume came from). Otherwise the amount is withheld with the reason.
- **Other amounts** need the product, the volume and the label or a verified manufacturer instruction.
- `bring_chemicals` says whether to bring chemicals out, and a little or a lot, sized by the dose.

The model is closed-system: an open tub outgases CO2, so add in parts and retest. It has no ionic-strength correction, and the numbers are not label doses. Product purity and scoop weight (`products`) come from the preset's container data; anything not given is assumed and flagged in every answer, and `spa_config` `products` overrides them (`setup` accepts and validates the section).

| Problem | Direction |
|---------|-----------|
| pH high | pH Down, in parts, retest |
| pH low | pH Up, in parts, retest |
| Chlorine low | Check the salt generator; sanitizer to boost |
| Salt low | Salt grams from a strip NaCl and a known volume |
| Salt (NaCl) high | Verify with a strip first; the IQ TDS is not NaCl |
| Alkalinity low | Sodium bicarbonate, then retest pH |
| Alkalinity high | Aerate with jets; pH Down lowers both |
| Hardness low | Calcium hardness increaser (foam/etching risk if untreated) |

**Adjustment sequence:** alkalinity first → pH → sanitizer.

### Diagnostics

`mode=summary` adds `diag_*` reasons and `chemistry.diagnostics`; `mode=chemistry` runs the rules that need only the current reading and takes a manual `orp_mv`. The rules are fixed and every finding is "likely", with what supports it and what to check: chlorine ok or high with ORP low (high pH first), chlorine low with ORP ok (MPS aware), both low and falling (sanitizer demand), both in range but falling, ORP rising while chlorine falls, TDS rising while chlorine falls, high pH with low chlorine, and an expired or invalid monitoring sensor. A disagreement the 24 hour mean does not show is a single reading and is not reported.

### Salt generator

(5.13.0) The salt generator's own telemetry (cartridge age, generation hours, module status, fault code, days since the last manual salt test, and the controller's salt level) is discovered on the spa device and carried as one `generator` block in `status`, `summary` and `chemistry`. It is never derived from the monitoring sensor's hours, and units convert from the entity's own unit. Findings: `generator_cartridge_due` (the household's replacement interval, `generator_cartridge_days`, 120 by default), `generator_error`, `salt_strip_test_overdue` (`manual_test_interval_days`, default 14) and `panel_level_differs` (the controller's own level against the reference TDS band). Intervals are the household's, not the manufacturer's. A controller that also reports electrical, runtime and instrumentation telemetry (5.13.3) shows it as `telemetry` in `status` and compact in `summary`; absent entities read `present: false`, and zero is a real reading.

### Display readouts

(5.13.0) SpaMaster declares `spa_overview`, `water_chemistry` and `salt_generator` in its KFC manifest (`display`, requiring `zenos.spa.read` level 1). `mode=display_bind` checks the template, the scope (an area is unsupported) and the read cert, then builds the presentation from the same computation as `summary`, so a readout never disagrees with it. Manifest `display_templates` and Display list and preview them; see [Display](../scripts/zen_dojotools_display_readme.md).

### Commissioning (`setup config_json`)

`mode=setup config_json=...` is validated before anything is written: unknown sections, the volume, temperature, ranges, parts, chem_supplies and products fields. A `sku` is text or null, never invented. `preview=true` shows the diff and writes nothing; a call without `confirm=true` answers `confirm_required`. On apply the stored config is read back and compared (`readback.verified`). The merge is recursive. The cert stays `zenos.actuation.spa_control`.

---

## Post-Soak Log

`mode=log` is the structured end-of-soak routine.

Required fields:
- `soak_duration_hours`
- `soak_persons`

What it does:
1. Evaluates current chemistry against profile targets
2. Calculates the MPS oxidizer dose (if mps_mode active)
3. Optionally: `boost_chlorine=true`, `close_cover=true`, `set_hold_temp=<°F>`, `log_notes=<text>` for the calendar entry, and `add_supplies=true` to add the chemistry needed to the supplies list
4. Creates HA calendar entry with soak summary
5. Creates its chores through Taskmaster `task_create backend=todo ensure=true` (cert gate, bounded writer, no duplicate). It stops at the first busy or unconfirmed write and reports `chores{created, existing, failed, not_attempted, stopped_at}`; `status` is `partial` if any failed. A chore carries no dose text.

---

## Consumables

`mode=consumables` is the ERP surface for spa supply tracking. It integrates with Grocy for inventory, shopping lists, and scheduled maintenance chores.

`action=reconcile` lists, without writing anything, rows that share a product or SKU, have a unit mismatch, cannot be read or read empty. `stock_on_lookalike` means another product with a matching name holds the stock; if it is the same thing, confirm with the user and run `action=repoint`. `add_to_shopping` answers with what it added.

For the shared Grocy inventory contract used by SpaMaster and AutoVac, see [Grocy Inventory Component](../plugins/grocy.md).

### Actions

| Action | Description |
|--------|-------------|
| `provision` | Builds parts + chem catalog from a model preset using `provision_bom` — handles unit resolution, product create/find, meta update, HA label tagging (`spamaster,spamaster_part` / `spamaster,spamaster_chem`), chore create/find and chore tagging. A new product starts at zero stock; nothing is booked. Two BOM calls: parts + chem supplies. Idempotent — safe to re-run. |
| `status` | Returns catalog with current stock levels, last-replaced dates, reorder flags. A maintenance action such as a filter rinse is not stock: it is never reordered and uses no spare. A stock that cannot be read is `unknown`, and one counted in a different unit from `min_stock` is `needs_reconcile`; neither is reordered (5.23.0). |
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
2. Calls `provision_bom` twice (parts + chem supplies separately with different HA label sets) — resolves units, creates/finds products with correct `unit_id` at creation time, applies meta (`move_on_open`, `to_location_id`), tags with `spamaster,spamaster_part` or `spamaster,spamaster_chem`, creates/finds chores. A new product starts at zero stock: provision never seeds stock (`stock_seeded` is false)
3. Merges the catalog it built into the stored one in cabinet key `spa_consumables`: an existing entry keeps its chore and settings, a resolved product replaces a stale id, and entries outside the preset stay. It reads the cabinet back and says `verified` only when the stored catalog equals what was written; if no product resolved, the result is an error and nothing is written

A custom `parts` or `chem_supplies` block in `spa_config` is merged over the preset by key (stock, catalog and mappings untouched). With no `model_preset`, the stored catalog preset is used. Provision stops on an empty bill of materials or an already provisioned catalog instead of overwriting the answer, and Inventory uses a stored product id only if that product still exists. `consumables status` reads each product's Grocy stock amount, so stock held at a location other than the catalog's storage location is not reported as 0.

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
| `maintenance_advance` | Should the IQ monitoring sensor's replacement be brought forward? Due or expired by the rule (at most the warning estimate, 1440 hours by default, or 0 hours) is advance, more than the warning estimate left is hold, and a missing or invalid reading is insufficient_evidence, all without a model. This is the monitoring sensor's life, not the salt generator's cartridge. | `advance` / `hold` | none |
| `sensor_trust` | Do the chemistry readings look trustworthy against their own day? `subject=` may name one metric (chlorine, ph, orp, salt). Recent or unknown MPS exposure is `suspect` without a model, since the IQ readings aren't trusted then. Offline or no 24 hour history is insufficient_evidence. | `suspect` / `trusted` | `subject=` optional |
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
