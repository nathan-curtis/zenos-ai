# ZenOS-AI AlertManager

> **2027.1.0:** (5.8.0) `mode=alert_scan` is a read-only check of every `alert_manager` entity that returns only those in an alert state (`limit` default 40, at most 50, with `offset`). It seeds the Alert Manager summary, which before saw only the first 25 labeled entities.

**Version:** 5.7.2

> **2026.11.1 (5.7.0):** the `alert_manager` component is off on a fresh install. It sends notifications, so turning it on is where the emit cert `zenos.comms.dispatch` is asked for: `zen_dojotools_scribe mode=enable key=alert_manager artifact_class=kfc`. An upgraded install keeps whatever it stores.
**File:** `dojotools/dojotools_alertmanager.yaml`

**Entities:**
- `automation.zen_alert_manager` — fire/clear handler
- `automation.zen_priority_inject_handler` — priority slot write/clear handler
- `script.zen_dojotools_alertmanager` — MCP-exposed CRUD tool (**MCP-exposed**)

---

> **Response envelope (2026.10.0):** `zen_dojotools_alertmanager` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

AlertManager is a fire-once alert deduplication and routing system. It prevents notification fatigue by suppressing repeat notifications for the same condition until it clears and recurs, routes alerts by severity to the appropriate channel, and surfaces error-level alerts into the Room Manager `home_overview` priority context.

Key capabilities:

* Fire-once dedup — same `alert_key` never fires twice while active
* Severity tiers: `info` / `warn` / `error` → mapped to urgency and routing
* Auto-escalation of `error` alerts to Room Manager priority inject slot
* Flexible dispatch: persistent HA notification, Postman, or any `notify.*` service
* No setup required — self-bootstrapping on first event

---

## Alert Surface Flow

```mermaid
flowchart TD
  Source["Component or Friday"]
  Fire["zen_event kind=alert_fire"]
  Manager["zen_alert_manager automation"]
  Active["Household drawer: _zen_active_alerts"]
  Dedup{"alert_key already active?"}
  Notify{"notify_target"}
  Persistent["HA persistent notification"]
  Postman["Postman profile routing"]
  RawNotify["notify.<service suffix>"]
  Severity{"severity = error?"}
  Priority["Household drawer: _zen_priority_inject"]
  HomeOverview["Room Manager home_overview"]
  Human["Human sees, acknowledges, or acts"]

  Source --> Fire --> Manager --> Dedup
  Dedup -->|yes| Active
  Dedup -->|no| Active --> Notify
  Notify -->|persistent| Persistent --> Human
  Notify -->|postman| Postman --> Human
  Notify -->|raw notify| RawNotify --> Human
  Active --> Severity
  Severity -->|yes| Priority --> HomeOverview
  Severity -->|no| HomeOverview
```

Fire-once dedup happens before dispatch. A repeated `alert_fire` with the same active `alert_key` updates nothing and sends nothing until the alert clears or expires.

---

## Clear And Acknowledge Flow

```mermaid
flowchart LR
  Human["Human action"]
  PostmanAck["Postman response"]
  AlertResponse["zen_event kind=alert_response"]
  Cache["Kata drawer: alert_response_<alert_key>"]
  GetResponse["alertmanager mode=get_response"]
  Clear["zen_event kind=alert_clear"]
  RemoveActive["Remove _zen_active_alerts entry"]
  RemovePriority["Remove alert_<key> from _zen_priority_inject"]
  Dismiss["Dismiss persistent notification"]

  Human --> PostmanAck --> AlertResponse --> Cache --> GetResponse
  Human --> Clear --> RemoveActive
  Clear --> RemovePriority
  Clear --> Dismiss
```

Acknowledging a Postman button response and clearing an alert are separate operations. A response records what the human said. A clear removes the active alert and any priority inject provider.

**Write-verification (v5.1.0):** `alert_clear` now wraps the removal/write in an `if: _key in _alerts` guard and always falls through to inject/notification cleanup regardless of whether the key was present — a clear on an already-cleared or unknown alert key no longer silently skips the priority-inject and notification-dismiss steps.

---

## How to Fire an Alert

Emit a `zen_event` HA event:

```yaml
event: zen_event
event_data:
  event:
    kind: alert_fire
    alert_key: unique_slug        # required — used as dedup key and cabinet key
    message: "Human-readable description"   # optional, defaults to alert_key
    severity: warn                # optional — info | warn | error, defaults to warn
    notify_target: persistent     # optional — persistent | postman | zen_display | any notify service name; comma-separate to compose
```

### Postman-specific fields

```yaml
    notify_target: postman
    channel_hint: push            # push | tts | teams
    title: "Override Title"       # defaults to severity label (Warning / Error / Notice)
    image_entity: camera.front    # attaches snapshot
    response_type: yes_no         # none | yes_no | yes_no_ignore | ok_cancel | acknowledge
```

---

## How to Clear an Alert

```yaml
event: zen_event
event_data:
  event:
    kind: alert_clear
    alert_key: unique_slug        # must match the fired alert_key
```

Clearing removes the entry from `_zen_active_alerts`, dismisses the persistent notification if one was created, and removes the alert from the priority inject slot.

---

## Severity Levels

| Severity | Postman Urgency | Priority Inject | Default Title |
|----------|----------------|-----------------|---------------|
| `info` | 3 (low) | No | "Notice" |
| `warn` | 5 (medium) | No | "Warning" |
| `error` | 8 (critical) | Yes → `urgency: critical` | "Error" |

Only `error`-severity alerts are auto-wired to the Room Manager priority inject slot. `warn` and `info` appear in `active_alerts[]` in `home_overview` but do not set `priority_context=active`.

---

## Notify Targets

| Value | Behavior |
|-------|---------|
| `persistent` (default) | Creates HA persistent notification |
| `mobile` | Sends via HA mobile app notify service |
| `postman` | Routes via `zen_dojotools_postman` with authority-stack routing. Household/family `postman_profile` policy applied. |
| `zen_display` | Casts to a screen instead of (or alongside) a push. `display_room` takes a room or a comma list; omit it and [Display picks the screen](../scripts/zen_dojotools_display_readme.md#which-screen-modeshow). No screen means the phone. Silent by itself (no push). |

Use `persistent` for first tests and `postman` when profile-based routing is configured.

### Multi-target composition (comma-separated)

`notify_target` accepts a comma-separated list to fire to more than one channel at once, e.g. `notify_target: postman,zen_display`. Composing `postman` with `zen_display`:

- The push becomes tap-to-open only — `response_type` is dropped from the Postman leg (buttons live on the display instead), and the push opens the dashboard (`open_dashboard: true`, routed to the cast room/view).
- A screen tap answers an ordinary question, never an approval: `zen_dojotools_identity mode=request_live_ack` goes to a phone only.
- Pass `also_notify_buttons: true` to additionally fire a second, independent push carrying the real response buttons — for the case where you want both a tap-to-open push and a normal actionable one.
- `display_room` is optional. When no screen can take the question, the alert goes to the phone with its buttons instead.

This is a rendering destination, not a response source — `zen_display`'s on-screen button row and Postman's push buttons render the same underlying `response_type` choice, whichever channel(s) were composed.

---

## Dedup Mechanism

State stored in household cabinet drawer `_zen_active_alerts`:

```json
{
  "unique_slug": {
    "fired_at": "2026-05-16T12:00:00",
    "message": "Description",
    "severity": "warn",
    "expires_at": "2026-05-17T12:00:00"
  }
}
```

**Fire:** If `alert_key` already present in drawer → silent no-op. If absent → send notification + write entry.

**Clear:** If `alert_key` present → remove entry + dismiss notification + remove from priority slot. If absent → silent no-op.

This means the same condition can re-alert after it clears. The dedup window is "while the alert is active." By default, `alert_fire` stamps `expires_at` 24 hours in the future; pass `clear_after_minutes: 0` for a permanent alert that requires explicit clear.

---

## Priority Inject Slot

`error`-severity alerts write to household cabinet drawer `_zen_priority_inject`:

```json
{
  "alert_<alert_key>": {
    "summary": "message text",
    "urgency": "critical",
    "expires": "ISO timestamp (60 min from fire)",
    "since": "ISO timestamp",
    "entities": ["up to 3 related entity IDs"],
    "display": "prompt"
  }
}
```

**`display`** (2026-08-14, Zammad #10297): optional field on `mode=fire`, `error` severity only — `prompt` (default, unchanged legacy behavior), `tool_response`, `both`, or `none`. Routes whether this priority-inject entry surfaces in the prompt, in a tool's `envelope()` response `system_message` field, both, or neither. The GC sweep that rebuilds this drawer's entries got the same validation applied as the write path — a prior version of that sweep hardcoded a 5-field allowlist and would have silently dropped `display` on the next GC pass regardless of what the write handler set.

Clearing an `error` alert removes it from this drawer.

For alerts, the internal priority provider ID is `alert_<alert_key>`. Users normally do not pass this value to `zen_dojotools_alertmanager`; it is generated when an `error` alert fires and cleared when the alert clears.

### Reading priority state

There is no priority sensor (`sensor.zen_priority_context` was removed in 5.4.3). Each consumer derives the rollup from `_zen_priority_inject` itself, counting only entries whose `expires` is still in the future:

| Consumer | Fields |
|----------|--------|
| `zen_dojotools_alertmanager mode=list` | `priority_context_state`: `active` or `clear` |
| Room Manager `home_overview` | `alerts.priority_context`, `priority_count`, `highest_urgency`, `priority_providers`, `oldest_since` (see below) |
| Home Overview helper sensor (`sensor_helpers.yaml`) | `all_quiet`, `priority_count`, `highest_urgency` attributes |

`highest_urgency` is `critical`, `urgent`, or `""`. `oldest_since` is the ISO timestamp of the oldest active entry.

---

## Room Manager Integration

`home_overview` reads AlertManager state and includes:

```json
{
  "alerts": {
    "priority_context": "active|clear",
    "priority_count": 2,
    "highest_urgency": "critical",
    "priority_providers": ["alert_key1"],
    "oldest_since": "2026-05-16T10:00:00",
    "active_alerts": [
      { "key": "alert_key", "message": "...", "severity": "warn", "fired_at": "..." }
    ],
    "active_alert_count": 3
  },
  "signal": {
    "attention": [...],      // fresh alerts < 4h old
    "stale_alerts": [...],   // alerts >= 4h old
    "all_quiet": false       // true only when no fresh alerts AND priority_context=clear
  }
}
```

---

## Cabinet Drawers

| Drawer | Format | Auto-Expire |
|--------|--------|------------|
| `_zen_active_alerts` | `{alert_key: {fired_at, message, severity, expires_at}}` | Default 24h; `clear_after_minutes: 0` disables expiry |
| `_zen_priority_inject` | `{alert_<alert_key>: {summary, urgency, expires, since, entities}}` | Provider expiry, usually 60 minutes for error alerts |
| `_zen_alert_acks` | `{condition_key: {acked_at, acked_by, note, expires_at, baseline, change_check}}` | `ttl_days` on the `ack` call, default 7 days |

All three drawers are created automatically on first write. The `_` prefix marks them hidden and protected from generic FileCabinet expiry. AlertManager/Core still perform purpose-built TTL cleanup by emitting `alert_clear` for expired alert entries.

---

## KFC Registration (KF6)

`zen_dojotools_alertmanager` self-registers its dojo drawer via `mode=kfc_manifest` (`alert_manager` component) — see [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract). No Scribe authoring step is needed; `zen_dojotools_manifest mode=bootstrap_kfc` discovers and mounts it automatically.

**What wakes it.** The `alert_manager` component subscribes to `ha_start`, `daily_midnight`, `hourly_trigger`, `home_mode_updates`, `alarm_panel`, `zen_leak`, `zen_smoke` and `force_summary`. `zen_leak` (5.6.3) is the Scheduler's label trigger for leak sensors: any moisture sensor labeled `zen_leak` that detects water wakes Alert Manager at once, with no trigger file to write. The wake-up says only that a `zen_leak` sensor fired, not which one. Alert Manager finds the wet sensor in its own snapshot, so give the sensor the `alert_manager` and `alert_when_on` labels as well. `zen_smoke` (5.6.4) works the same way for smoke, carbon monoxide and gas sensors labeled `zen_smoke`. `alarm_panel` (Scheduler 5.3.2) works the same way too: an alarm panel labeled `alarm_panel`, the label Security Manager already finds panels by, wakes Alert Manager when it goes to triggered.

**Upgrading.** An installed system picks up a changed subscription list on its own. `bootstrap_kfc` runs at HA start, after any script or automation reload, and daily at 00:01. It rewrites the `alert_manager` mount whenever the tool's list differs from the stored one, and keeps the component's on/off setting. The reload that installs the update is enough.

---

## Setup Requirements

None. AlertManager is self-bootstrapping.

**Dependencies (must already exist):**
- `sensor.zen_default_household_cabinet_resolved` — household cabinet entity
- `script.zen_dojotools_filecabinet` — drawer read/write
- `script.zen_dojotools_postman` — required only if using `notify_target: postman`

No HA labels, helpers, or input entities required.

---

## Emitting Alerts from Components

Any KFC component can emit alerts. Pattern:

```yaml
- event: zen_event
  event_data:
    event:
      kind: alert_fire
      alert_key: my_component_condition_name
      message: "Describe what went wrong"
      severity: error
      notify_target: persistent
```

And when the condition resolves:

```yaml
- event: zen_event
  event_data:
    event:
      kind: alert_clear
      alert_key: my_component_condition_name
```

Keep `alert_key` stable and unique across all components — it is the dedup key and appears in `home_overview` output.

---

## `zen_dojotools_alertmanager` — MCP Tool

Agent-accessible CRUD interface for AlertManager. Friday can query active alerts, fire, clear, and manage notify policy directly without emitting raw `zen_event` calls.

**MCP-exposed.** Requires a full HA restart to appear in the tool schema on first install (script reload is not sufficient for new script entities).

### Modes

| Mode | What It Does |
|------|-------------|
| `list` | Return all entries in `_zen_active_alerts`: key, message, severity, fired_at, expires_at. |
| `fire` | Fire an alert by key. Queues `alert_fire` event. No-op if key already active (dedup). Returns immediately; state change is async. |
| `clear` | Clear a specific alert by key. Queues `alert_clear` event. Returns immediately. |
| `clear_all` | Clear all active alerts. Returns count of keys cleared. |
| `get_response` | Read the cached ack for a fired alert. Returns `{status: pending}` if the response hasn't arrived yet, or `{status: captured, ack_action, ack_timed_out, ack_device_id}` once captured. |
| `get_policy` | Read the current notify policy from the household cabinet. |
| `set_policy` | Write a new notify policy entry to the household cabinet. Requires the `zenos.alerts.policy_edit` certification (level 1) — see the [Security Certification Manual](../getting_started/security_certification_manual.md). |
| `ack` | Acknowledge a known, non-critical condition so a domain caller can suppress repeat escalation for it. Stores an entry in `_zen_alert_acks` keyed by `condition_key`, expiring after `ttl_days` (default 7). No cert gate — same rationale as `fire`/`clear`. |
| `check_ack` | Read-only: is `condition_key` currently acknowledged? Returns `suppressed: true` plus the stored `baseline`/`change_check`/`note`/`acked_at`, or `suppressed: false` with `reason: no_ack` / `expired`. |
| `revoke_ack` | Delete the ack for `condition_key` early. Returns `existed`. |
| `help` | Return full tool contract and field reference. |

**Default:** No input → `mode: help`.

### Inputs

| Field | Required For | Type | Description |
|-------|-------------|------|-------------|
| `mode` | — | string | Operation mode. Default: `help`. |
| `alert_key` | `fire`, `clear` | string | Alert dedup key — must match the key used at fire time. |
| `message` | `fire` | string | Human-readable description of the alert condition. |
| `severity` | `fire` | string | `info` \| `warn` \| `error`. Default: `warn`. |
| `notify_target` | `fire` | string | `persistent` \| `postman` \| `zen_display` \| any notify service name (e.g. `mobile_app_x`), or a comma-separated combination (e.g. `postman,zen_display`). Default: `persistent`. |
| `clear_after_minutes` | `fire` | number | TTL in minutes. Default: 1440 (24h). Pass `0` for no auto-expiry. |
| `channel_hint` | `fire` (postman) | string | `push` \| `tts` \| `teams` — used when `notify_target: postman`. |
| `image_entity` | `fire` (postman) | string | Camera or image entity to attach a snapshot. Used when `notify_target: postman`. |
| `response_type` | `fire` (postman) | string | Actionable button preset: `none` \| `yes_no` \| `yes_no_ignore` \| `ok_cancel` \| `acknowledge`. Default: `none`. Used when `notify_target: postman`. Response cached to kata cabinet and emitted as `zen_event(kind: alert_response)`. |
| `display_room` | `fire` (`zen_display` in `notify_target`) | string | Optional. Room or comma list. Omit to follow the person home, else the default screen. |
| `also_notify_buttons` | `fire` (postman + `zen_display` composed) | boolean | Default `false`. When both `postman` and `zen_display` are composed, fires a second, independent push carrying real response buttons in addition to the tap-to-open push. |
| `label` | `get_policy`, `set_policy` | string | HA label slug. Targets all entities returned by `label_entities()`. |
| `target_entity` | `get_policy`, `set_policy` | string | Single entity ID. Overrides `label`. |
| `policy_json` | `set_policy` | JSON string | Routing override shape: `{notify_target, channel_hint, suppress_minutes}`. |
| `condition_key` | `ack`, `check_ack`, `revoke_ack` | string | Stable slug for the underlying condition — **not** the ephemeral `alert_key` (e.g. `garage_freezer_thermal_model:thermal_anomaly`). |
| `baseline_json` | `ack` | JSON string | Domain-chosen snapshot of the values `change_check` will later compare against. Handed back verbatim by `check_ack`. |
| `change_check` | `ack` | string | Free-text description of the domain's own materiality rule (e.g. `abs(current.temp_f - baseline.temp_f) > 5`). Stored and returned, **never executed** — see [Acknowledgements](#acknowledgements). |
| `ttl_days` | `ack` | number | Days until the ack auto-expires. Default `7`, range 1–90. |
| `note` | `ack` | string | Free-text context for why the ack was raised. Stored verbatim on the ack entry and returned by `check_ack`. |

### Response

All modes return a structured response via `response_variable`. Shape varies by mode.

**`list` response:**
```json
{
  "mode": "list",
  "active_alerts": [
    {"alert_key": "slug", "message": "...", "severity": "warn", "fired_at": "...", "expires_at": "..."}
  ],
  "alert_count": 1
}
```

**`fire` / `clear` response:**
```json
{
  "mode": "fire",
  "alert_key": "slug",
  "severity": "warn",
  "queued": true
}
```

`queued: true` means the event was fired — state change is asynchronous. Call `list` after a moment to confirm.

**`clear_all` response:**
```json
{
  "mode": "clear_all",
  "cleared_count": 3,
  "cleared_keys": ["key1", "key2", "key3"]
}
```

**`get_response` response — pending:**
```json
{
  "mode": "get_response",
  "alert_key": "slug",
  "status": "pending"
}
```

**`get_response` response — captured:**
```json
{
  "mode": "get_response",
  "alert_key": "slug",
  "status": "captured",
  "ack_action": "YES",
  "ack_timed_out": false,
  "ack_device_id": "abc123"
}
```

The response is read from the kata cabinet drawer `alert_response_<alert_key>`. It is written there when `zen_alert_manager` processes the `alert_response` event from Postman. Call `get_response` after firing with `response_type` set — poll until `status: captured` or until `ack_timed_out: true`.

**`check_ack` response — suppressed:**
```json
{
  "mode": "check_ack",
  "condition_key": "battery_health",
  "suppressed": true,
  "baseline": {},
  "change_check": "",
  "acked_at": "2026-09-22T15:00:00+00:00",
  "note": "",
  "caller_token": ""
}
```

Not suppressed: `{"mode": "check_ack", "condition_key": "...", "suppressed": false, "reason": "no_ack" | "expired", "caller_token": ""}`.

### Acknowledgements

`ack`/`check_ack`/`revoke_ack` are a generic primitive: AlertManager stores and returns the acknowledgement, and the **domain caller** decides what it means. `change_check` is documentation only — stock HA Jinja has no supported way to render a stored string as a fresh template at runtime, so AlertManager never evaluates it. A domain tool that wants materiality checking compares its own current values against the returned `baseline` in its own script logic, and calls `revoke_ack` itself when the condition has materially changed.

**KFC summarizer wiring.** The shared KFC emission chokepoint in `dojotools_summarizers.yaml` calls `check_ack` with `condition_key` set to the component's bare `kata_key` before emitting an escalation to `zen_dojotools_urgency_handler`. If a live ack exists, the escalation is suppressed and an `emission_suppressed` event (`reason: acked`) fires instead. This is coarse, whole-component suppression — a genuinely new problem inside an already-acked component is also suppressed until the ack expires or is revoked. To suppress a KFC-summarized component this way, the ack's `condition_key` **must equal the `kata_key` exactly** (e.g. `battery_health`, no suffix). Suffixed keys (`component:sub_condition`) only make sense for domain tools that call `check_ack` themselves.

### Notes

- `fire` and `clear` return immediately after queuing the event. The actual `_zen_active_alerts` drawer update happens when the `zen_alert_manager` automation processes the event.
- Policy reads/writes target the household cabinet `_alert_policy` drawer.
- **HA restart required on first install** — `zen_dojotools_alertmanager` is a new script entity that does not appear in the MCP schema after a script reload alone.

---

## Postman Integration

### Ack Lifecycle

When `notify_target: postman` is used with `response_type` set, AlertManager routes the notification through Postman with action buttons and waits for a human response.

Fire the interactive alert:

```yaml
event: zen_event
event_data:
  event:
    kind: alert_fire
    alert_key: freezer_door_open
    message: "Freezer door has been open for 10 minutes"
    severity: warn
    notify_target: postman
    channel_hint: push
    response_type: yes_no
```

AlertManager dispatches via Postman. Postman generates a `pm_tag`, sends the push notification with Yes / No buttons, and logs the dispatch to the kata cabinet `zen_postman_log` drawer (keyed by `pm_tag`).

When the user taps a button, `zen_postman_response_router` processes the ack and emits `zen_event(kind: postman_response)`. AlertManager catches this and writes the response to the kata cabinet drawer `alert_response_<alert_key>`, then emits `zen_event(kind: alert_response)`.

**Poll for the response:**

```yaml
zen_dojotools_alertmanager:
  mode: get_response
  alert_key: freezer_door_open
```

Returns `{status: pending}` while waiting. Once the user responds:

```json
{
  "status": "captured",
  "ack_action": "YES",
  "ack_timed_out": false,
  "ack_device_id": "abc123"
}
```

`ack_timed_out: true` means Postman's `response_timeout_s` elapsed with no tap.

**Remove the log entry after consuming:**

After reading the response, clear the Postman log entry:

```yaml
zen_dojotools_postman:
  mode: clear_tag
  tag: <pm_tag>
```

The `pm_tag` is in the `zen_postman_log` drawer in the kata cabinet. Read it from there after `get_response` returns `status: captured`.

This is the caller's responsibility. GC sweeps clean up orphaned log entries over time, but `clear_tag` is the correct primary path — call it explicitly after consuming.

### open_dashboard Pattern

`open_dashboard: true` on a Postman push injects `homeassistant://navigate/<assist_path>` as the notification's tap target. When the user taps the notification, the companion app opens directly to Friday's dashboard.

`assist_path` is stored in the user's `postman_profile` in their user cabinet. If `assist_path` is not set, the field is omitted and tap behavior falls back to the app default.

This is useful as a follow-up after an alert resolves — send a push that lands the user on the dashboard rather than just a notification:

```yaml
zen_dojotools_postman:
  # ... routing fields ...
  message: "Freezer door is closed. All clear."
  open_dashboard: true
```

`open_dashboard` is a Postman-level field, not an AlertManager field. Fire it as a separate Postman call alongside or after the alert, not as part of `alert_fire`.
