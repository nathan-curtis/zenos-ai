# Zen DojoTools Weather — v1.9.0

> **2027.1.0:** (1.6.0 to 1.9.0) forecasts can carry a [dry window](#dry-window), and two [automations](#weather-watches) watch the forecast and official alerts.

> **2027.1.0:** (1.5.0, 1.5.1) the `forecast_changed` decision also sees how conditions actually changed since the last summary, read through History (6 hours at most).

> **2026.12.0 (1.3.0, 1.4.0):** supports [scheduled decisions](zen_dojotools_oracle_readme.md#modes), and adds the `outdoor_task_reschedule` question.

> **2026.12.0 (1.1.0, 1.2.0):** Weather is an [Oracle](zen_dojotools_oracle_readme.md) host (KF6.5 preview): `forecast_changed`, `hazard_relevance`, `forecast_recheck` and `outdoor_window`. Nothing existing changed, and nothing happens unless the operator turns decision mode on. See [Decisions (KF6.5)](#decisions-kf65).

> **2026.12.0 (1.0.0):** a product weather tool with a locked schema. It keeps what the house forecast script (TheFes' "Weather Forecast") did and adds current conditions, highs and lows, in-code answers, named day parts, a read cert and a KFC.

**File:** `packages/zenos_ai/dojotools/dojotools_weather.yaml`
**Script:** `zen_dojotools_weather`
**The script is read only.** Nothing here changes a device, so there is no actuation cert. The [watches](#weather-watches) raise alerts and announcements.

---

## Overview

Weather now and the forecast, from the house's weather entity. The source is found by label, never by an entity id: the entity labeled `main_weather`, else one labeled `zen_weather` (the older label), else the first `weather.*` entity (the answer says which, as `source.labeled`). What the provider can forecast (daily, hourly, twice_daily) is read from its own `supported_features`. Units are the entity's own, reported in `units`, never converted.

Every answer carries `schema_version: "1.0"`. **The schema is locked: fields are added, never renamed, retyped or removed**, so other tools (Climate first) can read it safely.

---

## Modes

| Mode | What it does |
|---|---|
| `help` (default) | The reference. A bare call never acts. |
| `current` | Conditions now. |
| `forecast` | A window of forecast: an averaged summary, high and low, and flags. |
| `summary` | Scored hazards for the background summary (the seed of the `weather` KFC). |
| `tool_manifest` | Identity, labels and the read cert. |
| `kfc_manifest` | The `weather` KFC definition, for `bootstrap_kfc`. |
| `decision` | Weather's decision templates, for Oracle. Zero inference. |
| `decision_bind` | Called by Oracle, not by an agent: binds the evidence for a template. Needs `zenos.weather.read`. |

### `current`

```json
{ "mode": "current" }
```

Returns `source` (`entity_id`, `labeled`, `forecast_types[]`, `station{}`), `units`, `now{condition, temperature, apparent_temperature, dew_point, humidity, pressure, wind_speed, wind_gust_speed, wind_bearing, cloud_coverage, uv_index, visibility, ozone}` and `as_of`. A field the provider does not have is `null`.

### `forecast`

| Field | Meaning |
|---|---|
| `period` | `auto` (default), `daily`, `hourly` or `twice_daily`. `auto` is hourly for a part of a day, else daily. A daily request falls back to `twice_daily` when the provider has no daily forecast. |
| `length` | Days (daily, twice_daily) or hours (hourly) from the start, 1 to 48. Default 1 day, or 6 hours. |
| `start_date`, `start_time` | An exact start (`YYYY-MM-DD`, `HH:MM:SS`). `start_time` defaults to `00:00:00`. |
| `part` | `now`, `today`, `tomorrow`, `weekend`, `morning`, `afternoon`, `evening`, `night`, `tonight`. A part already over today means tomorrow's. |
| `aggregate`, `include_items` | The averaged summary is always returned; `aggregate=false` or `include_items=true` also returns every item in the window. |
| `time_period_type`, `time_period_length` | The house script's names for `period` and `length`; they still work. |

Day parts come from the household's anchors when they are set (`input_datetime` `zen_morning_start`, `zen_evening_start`, `zen_night_start`; defaults 06:00, 17:00 and 21:00); the afternoon starts at 12:00.

Returns `period{type, start_of_period, end_of_period, items_used, truncated, covered_until}`, `summary{...}`, `flags{...}` and `items` when asked.

`summary` carries the house script's averaged object under the same key names: numbers are averaged (rounded to one decimal), text such as `condition` is the most common value, and `start_of_period` and `end_of_period` are in `period`. It adds `temp_high`, `temp_low`, `precipitation_total`, `precipitation_probability_max` and `wind_speed_max`.

`flags` answers the common questions in code: `rain`, `snow`, `freeze`, `heat`, `wind` and `storm`, each `{expected, first_at, peak}`. Thresholds follow the entity's own units (freeze at 32 °F or 0 °C, heat at 95 °F or 35 °C, wind at 30 mph or 48 km/h and the matching values for m/s and knots).

Errors: `no_weather_source`, `source_unavailable`, `period_unsupported` (with `supported[]`), `start_in_past`, `forecast_unavailable`, `beyond_forecast` (the window starts after the provider's last forecast item; carries `forecast_ends`), `invalid_start` (`start_date` is not a real date), `missing_start` (`start_time` without `start_date`). When the window runs past the end of the forecast, `period.truncated` is true and `period.covered_until` says where the data stops. An hourly window that starts now begins at the provider's first item (this hour or the next), so a length of N reads N items.

### Dry window

With Spook 6.2 or later, `forecast` for `part=now`, `today`, `tonight` or `tomorrow` also returns `dry_window`: the first stretch that stays dry, as `{dry_for_hours, start, end}`. `dry_hours` sets how long it has to last (default 3, 1 to 24). `dry_temp_min`, `dry_temp_max` and `dry_wind_max` add limits, in the weather entity's units, and the answer names the limits, its source and the weather entity. It is advice only. On older Spook, or when no stretch is found, the field is left out.

### `summary`

Scored in code for the background summary: `urgency` 0 to 5, `action_required` (3 or more), `reasons[]`, `hazards[]` (`reason`, `first_at`, `peak`, `unit`), `now`, `next_24h`, `watch_entities[]`. It reads the next 24 hours (hourly, else the next two days).

The weather KFC is on the **ambient tier**: Trapper Keeper digests urgency 0 to 3, and 4 or 5 is promoted to a line in the attention list. So only what needs action scores 4 or more:

| Reason | Score |
|---|---|
| `storm` (lightning or hail), `damaging_wind`, `hard_freeze`, `extreme_heat` | 4 |
| `freeze`, `heat`, `high_wind` | 3 |
| `snow_expected` | 2 |
| `rain_expected` | 1 |
| `weather_unavailable` (the source is unavailable) | 2 |
| `no_weather_source` | 1 |

---

## Decisions (KF6.5)

Weather is a host for [Oracle](zen_dojotools_oracle_readme.md), the decision service (KF6.5 preview, off until the operator turns decision mode on). Every template is whole-house: an `area` is `unsupported_scope`. The bind runs `mode=summary`. With no weather source at all, every template is `insufficient_evidence` without a model.

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `forecast_changed` | Has the forecast changed enough since the last weather summary that a fresh one is warranted? | `keep` / `refresh` (refreshes the `weather` kata) | none |
| `hazard_relevance` | Do the hazards in the forecast matter to the household right now? No hazard is nominal and a hazard at urgency 4 or more is always attention, both settled without a model; only lesser hazards are judged. | `attention` / `nominal` | none |
| `forecast_recheck` | Is the forecast uncertain enough that it should be checked again later? A severe hazard is recheck and a clear forecast (no hazard, rain chance 10% or less) is settled, both without a model. | `recheck` / `settled` | none |
| `outdoor_window` | Which of the next morning, afternoon and evening is best for time outside, or none? subject= may name the activity (for example mow the lawn). A part of the day already over means the same part tomorrow. | `next_morning` / `next_afternoon` / `next_evening` / `none` (a choice) | `subject=` optional |
| `outdoor_task_reschedule` | Should one outdoor household task (subject= its id or exact title) move because of the weather? Advice only: nothing is rescheduled. | `reschedule` / `keep_plan` | `subject=` required |

Every template's model question is one `noul` at 0.6 and 0.35 unless the table says it's a choice (the chosen option wins at 0.5 or more). Anything in between, or a missing reading, is `insufficient_evidence`, never a confident answer. Each answer is advice: nothing is changed by a decision.

**Certs:** `zenos.decision.use`, `zenos.decision.component.weather` (level 1, declared in the tool's `tool_manifest`) and `zenos.weather.read`, plus the operator's decision switch. Decide through [Oracle](zen_dojotools_oracle_readme.md): `zen_dojotools_oracle mode=decide host=weather decision_template=<id>`.

`outdoor_window` is the first choice policy: the option the evaluator picks is the outcome when its probability is 0.5 or more. A part of the day that's already over means the same part tomorrow.

---
## Weather watches

Both raise alerts through the alert manager. Neither moves anything in the house.

### Forecast Watch

Needs Spook 6.2. When rain (50% or more), snow or thunder starts to be forecast within 12 hours, it asks for a fresh weather summary. Snow or thunder also raises a house alert and, 10 minutes later, asks for the household summary. It runs only while the weather summary component is on.

On older Spook, Home Assistant disables this one automation and logs `Invalid trigger 'spook.rain_expected'`. The configuration check still passes and the rest of the package loads.

### Severe Alert Watch

Needs Spook. Label an official alert entity `zen_severe_weather`: either a sensor that counts alerts or a binary sensor. Flynn creates the label. A new alert name, a higher count or the sensor turning on raises an alert, and it clears when the entity does. It works whether or not the weather summary is on.

| Alert name contains (English) | What happens |
|---|---|
| Tornado warning, tornado emergency or fire warning | Breaks through quiet hours and is announced |
| Severe thunderstorm warning, tornado watch, flash flood warning or red flag warning | A step below; announced outside quiet hours |
| Anything else, or no names on the entity | A normal warning |

Nothing above the normal tier has fired for real, and the announcement and phone push have not been tested. Do not make this your only tornado warning.

---

## Labels

| Label | On | Meaning |
|---|---|---|
| `main_weather` | the weather entity | The source. The older `zen_weather` label is still read when `main_weather` is not set. Without either, the first `weather.*` entity is used. |
| `zen_severe_weather` | an official alert sensor or binary sensor | Watched by the [Severe Alert Watch](#severe-alert-watch). |
| `outdoor_temperature`, `outdoor_humidity`, `outdoor_wind_speed`, `rain_rate`, `uv_index` | a local station sensor | When present, its value replaces the provider's for that field in `current` (named in `source.station`). |

---

## Certification

`zenos.weather.read` (level 1, stages `i`, `s` and `l`) gates only the background seed (`summary`) and a live drawer mounted on it (stage `l`). Asking in conversation needs no cert. It is declared in `tool_manifest` with `seed_modes: summary@zenos.weather.read:1`, and the KFC's `meta.requires` names the same cert. Grant it with `persona_editor mode=cert_req_grant cert_component=zenos.weather.read cert_stages=isl`. Since 1.0.4 it is in the `zenos_agent_basic` bundle, so the onboarding grant covers it.

---

## Replacing the house script

The house forecast script (`script.weather_forecasts`, TheFes) is hardcoded to one weather entity and returns only the averaged object. `zen_dojotools_weather mode=forecast` does everything it did (its field names still work) and finds the entity by label. Nothing is removed until parity is proven and the household says so; until then the house script stays.
