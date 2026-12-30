# Zen DojoTools Postman — v5.6.7

> **2027.1.0:** announcements speak on one station; see [Announce](#announce). An announcement with no `target_area` now lowers every playing speaker except the ones announcing. `duck_media=false` turns this off. Not tried with music playing.

> **2026.12.0 (5.6.3 to 5.6.6):** `announce` (Announce 1.3.0) called by a user or an agent needs `zenos.comms.dispatch` level 1 before any satellite, media duck or speech. A call no user started (automations, and the internal notices of Climate, Dispatcher and Security Manager) passes, so if a user or agent started one of those and the agent lacks the cert, the spoken notice is dropped (they are fail-soft). The cert is a Steward bundle member, interactive stage. A kata that supplies no text (attention false, empty or a number) is skipped with `no_message` and nothing is sent; at life-safety urgency it still says Action required.

> **2026.12.0 (5.6.2):** a push to a notify service that doesn't exist is answered, not thrown. `push_send` first asks whether the exact service is there. If it isn't, it writes one warning that names the service and how to set it up, and answers `missing_service`, with no raw "Service not found" error in the log. The delivery check doesn't count it as a push that went out, so a call that wanted a tap answers `no_channel` at once instead of waiting. If the check itself can't answer, the push is sent as before.

> **2026.12.0 (5.6.1):** the script's icon is `mdi:email-outline` (the old name isn't in the icon set, which raised an unknown-icon repair).

> **2026.11.0:** Postman declares its act, `resolve_and_dispatch` (no args), next to its emit cert `zenos.comms.dispatch`. Its hand-written dispatcher route still wins, so nothing changes.

**File:** `packages/zenos_ai/dojotools/dojotools_postman.yaml`
**Script:** `zen_dojotools_postman`
**CANONICAL COMMS TOOL — unified household notifications**

---

> **Response envelope (2026.10.0):** `zen_dojotools_postman` and `zen_dojotools_announce` return the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only; `resolve_and_dispatch` stays open, because it carries the approval push. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

Postman is the canonical household communications layer and supersedes `zen_dojotools_notification_router` (deprecated). It resolves notification intent against the authority stack (house ceiling → family floor → user preference) and dispatches to the appropriate channel(s) with full gate enforcement.

Every send goes through the same pipeline: sleep gate check → urgency tier → channel selection → away policy → dispatch. `resolve` mode runs the whole evaluation read-only so Friday can predict what would happen before committing to a send. `zen_postman_response_router` automation bridges push notification taps into `zen_event(kind: postman_response)` for ack correlation.

---

## Dispatch Flow

```mermaid
flowchart TD
  Request["Caller: component, alert, or Friday"]
  Resolve["Postman resolve"]
  Profiles["Read postman_profile stack"]
  House["House ceiling: sleep gate, work gate, life safety bypass"]
  Family["Family floor: escalation policy (SP1 seed)"]
  User["User preference: push targets, TTS satellite, urgency tiers, away policy"]
  Decision{"Would dispatch?"}
  Blocked["Return blocked reason"]
  Channels["Select channels"]
  Push["notify.<push target slug>"]
  TTS["assist_satellite or announce"]
  Teams["Teams send"]
  Log["Write zen_postman_log"]
  Event["Emit audit zen_event"]

  Request --> Resolve --> Profiles
  Profiles --> House --> Family --> User --> Decision
  Decision -->|no| Blocked
  Decision -->|yes| Channels
  Channels --> Push
  Channels --> TTS
  Channels --> Teams
  Push --> Log
  TTS --> Log
  Teams --> Log
  Log --> Event
```

`resolve` stops at the decision and returns the audit. `resolve_and_dispatch` continues through channels, log, and event emission.

---

## Action Button Ack Flow

```mermaid
sequenceDiagram
  participant Caller
  participant Postman
  participant Mobile as Mobile App
  participant Router as zen_postman_response_router
  participant EventBus as HA EventBus

  Caller->>Postman: resolve_and_dispatch(response_type=yes_no)
  Postman->>Postman: generate pm_tag
  Postman->>Mobile: push with action buttons and tag
  Postman->>EventBus: wait for zen_event(kind=postman_response, tag)
  Mobile->>Router: mobile_app_notification_action
  Router->>EventBus: zen_event(kind=postman_response, tag, action)
  EventBus-->>Postman: matching response event
  Postman-->>Caller: ack_action, ack_timed_out, pm_tag
```

AlertManager uses this same path when `notify_target: postman` and `response_type` is set. Other tools can either wait on Postman's return value or subscribe independently to `zen_event(kind: postman_response)`.

---

## Modes

| Mode | Dispatches | Logs | Description |
|---|---|---|---|
| `resolve` | no | no | Evaluate authority stack, return would-dispatch result. Browse and debug. |
| `resolve_and_dispatch` | yes | yes | Full send — resolve + dispatch + kata log + audit event. |
| `author_policy` | no (policy write) | no | Write or update a `postman_profile` drawer in any cabinet. |
| `clear_tag` | no | yes (removes) | Remove a log entry from `zen_postman_log` by `pm_tag`. Requires `tag=<pm_tag>`. Returns `{removed: true/false}`. |
| `direct_dispatch` | yes | yes | Bypass the entire authority stack — no cabinet reads, no quiet/work-hours tier mapping — and dispatch straight to `notify.*` against a caller-supplied `notification_targets` list. Requires `override: true` or it logs a blocked attempt and returns an error coaching the caller to ask the operator instead. See [direct_dispatch](#direct_dispatch) below. |
| `help` | no | no | Return full schema, drawer seeds, and example calls. |

---

## `direct_dispatch`

Backwards-compat replacement for the retired `zen_dojotools_notification_router` script — if you're migrating an old caller that used to hit `notification_router` directly, this is the equivalent path, now inside Postman.

**This is an escape hatch, not the normal path.** `resolve_and_dispatch` (the authority-stack-aware mode above) is almost always what you want — `direct_dispatch` exists for callers that need to hit a `notify.*` target directly and don't want the ceiling/floor/preference resolution in the way.

```yaml
zen_dojotools_postman:
  mode: direct_dispatch
  notification_targets: "Admin Devices"
  title: "..."
  message: "..."
  override: true   # required — omit or false and the call is blocked
```

**Fields:** `notification_targets` (one or more of the 5 named groups: `Admin Devices`, `Family Devices`, `Family Devices (Verbose)`, `Default User Phone`, `Secondary User Phone`), `override` (boolean, default `false` — the "I know what I'm doing" switch).

**Gates:**
- **`override: true` is required.** Without it, the call is refused, logged to `zen_postman_log` as `direct_dispatch_blocked`, and the error response coaches the caller to ask the operator rather than retry with `override`.
- **Non-Admin targets are still quiet/work-hours gated** unless `breakthrough: true` is also passed. `Admin Devices` always fires regardless of hours.
- A successful dispatch logs a `direct_dispatch` entry to `zen_postman_log` (targets, override, caller_token) — same audit trail as `resolve_and_dispatch`.

---

## Authority Stack

Three policy layers are evaluated in order. Each narrows what the next layer can do.

```
house cabinet  → postman_profile  (ceiling: sleep gate, life_safety_bypass, work_gate)
family cabinet → postman_profile  (floor: escalation — SP1, not yet active)
user cabinet   → postman_profile  (preference: urgency_tiers, push_targets, away_policy)
```

**Life safety bypass:** urgency >= `life_safety_bypass` (default 9) bypasses all gates including sleep. Use for fire/smoke/CO notifications. Setting `breakthrough: true` has the same effect for gate evaluation without requiring a high urgency level.

**Sleep gate:** When the `zen_quiet_hours`-labeled binary sensor is `on`, or the `zen_home_mode`-labeled input_select is `Night` or `Night-Late`, notifications below `block_below_urgency` (default 9) are blocked. Bypassed by life_safety threshold.

**Work gate:** `block_tts: true` in `house.work_gate` suppresses TTS during work mode (does not block push).

---

## Urgency Tiers

| Tier | Urgency | Default channels |
|---|---|---|
| low | 1–3 | push |
| medium | 4–6 | push |
| high | 7–8 | push, tts |
| critical | 9–10 | push, tts (bypasses all gates if >= life_safety_bypass) |

Channels are defined per-tier in the user's `postman_profile.urgency_tiers`. These are overridden by house gates and away policy.

---

## Channels

### `push`

Dispatches to `notify.<slug>` where slug is derived from the user's `push_targets` list (default: `Admin Devices`). Push bypasses `notification_router` to preserve native dict types required for action buttons and image data.

**A fresh install has no phone yet.** Set one up with the Home Assistant companion app (it adds a `notify.mobile_app_<phone>` service), then add a notify group named `admin_devices` that contains it, or name other targets in your `postman_profile` `push_targets`. Until then every push answers `missing_service` with one plain warning, and the console override still lets live approvals pass without a phone. See [install](../getting_started/install.md).

**Push target name → notify slug mapping:**

| Name | Slug |
|---|---|
| Admin Devices | admin_devices |
| Family Devices | family_devices |
| Family Devices (Verbose) | family_devices_verbose |
| Default User Phone | default_user |
| Secondary User Phone | secondary_user |

### `tts`

Routes to `assist_satellite.announce` or `assist_satellite.ask_question` (when `response_type` is set and `tts_satellite` is configured in the user profile). Falls back to `script.zen_dojotools_announce` if no satellite is configured.

**Phone TTS (audio attachment):** When `urgency >= 9` or `force_audio: true` and push is active, Postman calls `tts_get_url` to generate audio from the configured TTS engine, then attaches it to the push notification as an `audio` data field so the handset speaks the message as an alert sound.

### `teams`

Dispatches to `script.zen_dojotools_teams action=send`.

---

## Announce

`zen_dojotools_announce` (1.4.0) speaks on **one** station. First match wins:

1. the `satellite_entity` or `target_area` you name;
2. at `urgency` 9 or more, every satellite at once;
3. when exactly one person is home, their `postman_profile` `tts_satellite` preference;
4. the satellite labelled `zen_announce_default`. With no label, one satellite, never all.

```json
"tts_satellite": { "mode": "follow_me", "preferred": "assist_satellite.living_room" }
```

`mode` is `fixed` (the preferred satellite), `follow_me` (the room the person is in) or `handset` (no speaker,
push to the phone). A `preferred` with no `mode` means `fixed`.

A station that cannot speak falls to the default and then a phone push. `target_only: true` speaks at the chosen
target or not at all. A satellite labelled `zen_announce_never` is never spoken or asked on, even at urgency 9.

---

## Image Attachments

Use `image_entity` (preferred) or `image_url` for push notification images. `image_entity` takes precedence if both are set.

| `image_entity` type | Resolved URL |
|---|---|
| `image.zen_image_<slot>` | `/local/zen_<slot>.jpg` |
| `image.<other>` | `state_attr(entity, 'entity_picture')` |
| `camera.<entity>` | `/api/camera_proxy/<entity_id>` |
| a label name (no `.`) | resolved to the first `camera.*` or `image.*` entity carrying that label, then as above |

The companion app fetches `data.image` lazily on notification open — camera and generated images do not need to be pre-fetched before dispatch.

**Two-step pattern for generated images:** Call `zen_dojotools_generate_image` first → get slot back → pass `image.zen_image_<slot>` as `image_entity`. Both calls complete fast with no timeout risk.

---

## Actionable Notifications (Response Buttons)

Set `response_type` to add action buttons. Postman auto-generates a `pm_tag`, attaches buttons to the notification, and waits for a tap (or voice response via satellite) up to `response_timeout_s` (default 60s).

| `response_type` | Buttons |
|---|---|
| `yes_no` | Yes / No |
| `yes_no_ignore` | Yes / No / Ignore |
| `ok_cancel` | Ok / Cancel |
| `acknowledge` | Got it |
| `none` | No buttons (default) |

**How it works:**
1. Postman auto-generates `pm_tag` (format: `pm_<epoch_s>`) and injects it into the notification
2. If TTS + satellite: `ask_question` blocks until voice response or timeout
3. If push only: waits for `zen_event(kind: postman_response, tag: pm_tag)` up to `response_timeout_s`
4. `zen_postman_response_router` automation converts `mobile_app_notification_action` → `zen_event`
5. Response fields in return: `pm_tag`, `ack_action` (YES/NO/etc or '' on timeout), `ack_timed_out`

Other automations can also listen for `zen_event(kind: postman_response)` filtered by tag without blocking the Postman caller.

---

## Field Reference

| Field | Mode(s) | Default | Description |
|---|---|---|---|
| `mode` | all | — | Required. Operation mode selector. |
| `target` | resolve, resolve_and_dispatch | — | `person.*` entity for notification target. |
| `urgency` | resolve, resolve_and_dispatch | `1` | 1–10. Maps to tier. |
| `message` | resolve_and_dispatch | — | Text to deliver. |
| `title` | resolve_and_dispatch | — | Optional notification title. |
| `channel_hint` | resolve, resolve_and_dispatch | — | Preferred channel (push, tts, teams). Prepended to tier channel list, still subject to gates. |
| `image_entity` | resolve_and_dispatch | — | HA image or camera entity, or a label carried by one. Takes precedence over `image_url`. |
| `image_url` | resolve_and_dispatch | — | URL or local path for push image. |
| `audio_url` | resolve_and_dispatch | — | Audio file URL. AIFF/WAV/MP3/MPEG4, max 5 MB. Companion app only. |
| `tag` | resolve_and_dispatch | — | Notification tag for replace/update/clear patterns. Auto-generated when `response_type` is set. |
| `response_type` | resolve_and_dispatch | `none` | Actionable button preset. |
| `response_timeout_s` | resolve_and_dispatch | `60` | Seconds to wait for button tap. Range 10–300. |
| `force_audio` | resolve_and_dispatch | `false` | Bypass urgency >= 9 gate for phone TTS audio attachment. |
| `open_dashboard` | resolve_and_dispatch | `false` | On tap, navigate to `assist_path` from the user profile, or to `dashboard_path_override` if provided. Injects `clickAction` and `url` as a plain relative path into the notification data — companion app opens the dashboard directly. **Not** the `homeassistant://navigate/...` custom URI scheme — that pattern is unreliable on Android (disambiguation dialogs, no verified-link guarantee); a plain relative path resolved against the configured HA server is the tested-working form. No-op if neither `assist_path` nor `dashboard_path_override` is set. |
| `dashboard_path_override` | resolve_and_dispatch | — | Relative path (e.g. `/zenos-cast/room?session=abc123`) used as the notification's `clickAction`/`url` instead of the user's fixed `postman_profile.assist_path`. Only applies when `open_dashboard=true`. For dynamic per-call destinations (e.g. Zen Display Surface sessions) where the target isn't the user's static assist dashboard. |
| `notification_data` | resolve_and_dispatch | — | Raw dict passed to notification data field. See Android fields below. |
| `kata_input` | resolve_and_dispatch | — | Kata payload dict from ninja pipeline. Derives `title`/`message` from `component`, `period`, `attention`, `suggested_act_desc` when explicit values are not set. |
| `breakthrough` | resolve_and_dispatch | `false` | If true, bypasses house sleep gate regardless of urgency. Equivalent to urgency >= life_safety_bypass for gate evaluation only. |
| `response_required` | resolve_and_dispatch | `false` | Flag delivery record for ack. SP1: ack watch not yet implemented. |
| `scope_id` | author_policy | — | Resolver sensor or cabinet entity to write policy into. |
| `policy_key` | author_policy | `postman_profile` | Drawer key to write. |
| `policy_type` | author_policy | — | `new_channel` or `update_existing`. |
| `channel_definition` | author_policy | — | Policy dict to write or merge. |
| `caller_token` | all | — | Opaque token echoed in all responses. |

### `notification_data` passthrough — Android fields

These replace the per-field parameters from the deprecated `notification_router`. Pass them as a dict to `notification_data`.

| Field | Description |
|---|---|
| `channel` | Android notification channel name — configure sound/vibration in app settings |
| `importance` | `min` / `low` / `default` / `high` / `max` |
| `color` | Hex color e.g. `#f44336` |
| `notification_icon` | MDI icon e.g. `mdi:cctv` |
| `sticky` | bool — stays after tap |
| `persistent` | bool — non-dismissible (requires tag) |
| `alert_once` | bool — alert on first delivery only (requires tag) |
| `vibrationPattern` | e.g. `100, 1000, 100, 1000` |
| `ledColor` | RGB LED color (Android only) |
| `visibility` | `public` / `private` / `secret` |
| `timeout` | int seconds — auto-dismiss |
| `clickAction` | URL or Lovelace path to open on tap |
| `group` | Notification group key for override/update |
| `tts_text` | Handset TTS text (Android system voice fallback) |
| `media_stream` | Media stream to start with notification |
| `car_ui` | bool — Android Auto / CarPlay visibility |
| `ttl` | `0` for high-priority delivery |

Merge order: `notification_data` < `image_url` < `audio_url` < `tag` < `response_type` actions (later wins).

---

## Cabinet Drawers

### `postman_profile` — household cabinet (ceiling)

```json
{
  "life_safety_bypass": 9,
  "sleep_gate": { "block_below_urgency": 9 },
  "work_gate": { "block_tts": false }
}
```

### `postman_profile` — user cabinet (preference)

```json
{
  "push_targets": ["Default User Phone"],
  "tts_satellite": { "preferred": "assist_satellite.living_room" },
  "tts_engine": "tts.home_assistant_cloud",
  "tts_engine_label": "",
  "assist_path": "/lovelace/main",
  "urgency_tiers": {
    "low":      { "channels": ["push"] },
    "medium":   { "channels": ["push"] },
    "high":     { "channels": ["push", "tts"] },
    "critical": { "channels": ["push", "tts"] }
  },
  "away_policy": { "push": "allow", "tts": "block" }
}
```

`tts_engine` is optional. When it is unset, Postman uses the first `tts.*` entity carrying the `zen_tts` label.

`tts_engine_label`: when set, resolves the TTS engine from the first `tts.*` entity carrying that label. Falls back to `tts_engine` string if no match.

### `postman_profile` — family cabinet (floor)

```json
{}
```

SP1: escalation loop fields (`response_required_at`, `escalation_window_minutes`, `escalation_targets`). Seed with empty dict for now.

### `zen_postman_log` — kata cabinet

Written after every `resolve_and_dispatch`. Contains `timestamp`, `target`, `urgency`, `tier`, `channels`, `pm_tag`, `ack_action`, `ack_timed_out`. Last-write-wins (SP1: log capping).

---

## `resolve` Return

```yaml
status: resolved
would_dispatch: true          # false if blocked
blocked_by: null              # or "house_sleep_gate"
urgency: 5
tier: medium
target: person.resident
person_state: home
is_away: false
channel_hint: ""
channels: [push]
notification_data: {}
gates:
  bypass_all_gates: false
  sleep_blocked: false
  is_sleep: false
  work_block_tts: false
  life_safety_bypass: 9
  sleep_block_below: 9
policy_sources:
  house_profile_present: true
  user_profile_present: true
  family_policy_present: false
caller_token: ""
```

## `resolve_and_dispatch` Return

```yaml
status: dispatched            # or "blocked_sleep"
tier: medium
channels: [push]
pm_tag: pm_1744000000         # set if response_type used
ack_action: YES               # or "" on timeout
ack_timed_out: false
audio_url: ""
caller_token: ""
```

---

## `author_policy` — Setup

Run three calls on first install to seed the authority stack. Safe to re-run with `update_existing` at any time. `scope_id` must be the **resolver sensor** state (which holds the active cabinet entity_id), not a cabinet entity directly.

```yaml
# 1. House ceiling
- action: script.zen_dojotools_postman
  data:
    mode: author_policy
    scope_id: sensor.zen_default_household_cabinet_resolved
    policy_key: postman_profile
    policy_type: update_existing
    channel_definition:
      life_safety_bypass: 9
      sleep_gate: { block_below_urgency: 9 }
      work_gate: { block_tts: false }

# 2. User preference
- action: script.zen_dojotools_postman
  data:
    mode: author_policy
    scope_id: sensor.zen_default_user_cabinet_resolved
    policy_key: postman_profile
    policy_type: update_existing
    channel_definition:
      push_targets: [Default User Phone]
      urgency_tiers:
        low:      { channels: [push] }
        medium:   { channels: [push] }
        high:     { channels: [push, tts] }
        critical: { channels: [push, tts] }
      away_policy: { push: allow, tts: block }
```

No family floor to seed yet: family escalation isn't implemented, and a missing family `postman_profile` is treated as empty. (`author_policy` refuses an empty `channel_definition`, so don't try to seed `{}`.)

---

## `zen_postman_response_router` Automation

Bridges `mobile_app_notification_action` events (push notification button taps) into `zen_event(kind: postman_response)` so Postman's push-ack wait and any independent subscriber can correlate by tag.

**What it fires:**
```yaml
event_type: zen_event
event_data:
  event:
    kind: postman_response
    tag: "{{ tag from notification }}"
    action: "YES"       # or NO, OK, CANCEL, ACK, IGNORE, etc.
    device_id: "{{ source device }}"
    severity: info
```

Ships in `dojotools_postman.yaml`. Runs `mode: parallel, max: 10` — concurrent taps from multiple household members are handled independently.

---

## `kata_input` Pipeline Integration

When the ninja summarizer pipeline emits a component, it can call Postman directly by passing the kata dict as `kata_input`. Postman derives `title` and `message` from the kata payload automatically if explicit values are not provided.

**Derivation logic:**
- `title` → `{component | title} — {period | title}` (e.g. `Security Manager — Morning`)
- `message` → `attention` field, falling back to `suggested_act_desc`, then `'Action required.'`

**Example — pipeline emission:**
```yaml
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 6
    kata_input: "{{ monk.data }}"   # full kata dict from ninja output
    notification_data:
      channel: ZenOS
```

**The emit stage (2026.11.0).** When the Ninja sends through Postman on its own, the household's responsible agent must hold `zenos.comms.dispatch` with the Ninja emit stage (`e`). Postman's catalog entry allows `ie` (interactive and Ninja emit), so the cert is a member of `zenos_agent_autonomous`; granting that bundle is the one-step way to turn routine background sends on. A life-safety send skips the stage check. See [Stages](../getting_started/security_certification_manual.md#64-stages).

---

## Migration from `notification_router`

`zen_dojotools_notification_router` is deprecated. Map its fields to Postman as follows:

| `notification_router` field | Postman equivalent |
|---|---|
| `title` / `message` | `title` / `message` (unchanged) |
| `notification_targets` | `notification_data` → `push_targets` in user `postman_profile` |
| `breakthrough` | `breakthrough: true` field |
| `kata_input` | `kata_input` field (same dict shape) |
| `importance` | `notification_data: {importance: high}` |
| `color` / `sticky` / `channel` / etc. | `notification_data: {color: ..., sticky: ..., ...}` |
| `quiet_hours` / `work_hours` gates | Replaced by postman authority stack (house `sleep_gate`, `work_gate`) |

---

## Examples

```yaml
# 1. Audit before sending
- action: script.zen_dojotools_postman
  data:
    mode: resolve
    target: person.resident
    urgency: 5
  response_variable: check
# check.would_dispatch → proceed or skip

# 2. Simple dispatch
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 5
    message: "Front door unlocked."
    title: "Security"

# 3. Camera frame with yes/no question
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 7
    title: "Motion at front door"
    message: "Someone is at the door. Let them in?"
    image_entity: camera.front_doorbell_camera
    response_type: yes_no
    response_timeout_s: 60
    notification_data:
      channel: Security
      color: "#f44336"
  response_variable: result
# result.ack_action → YES or NO or ''

# 4. Generated image with question
- action: script.zen_dojotools_generate_image
  data: { image_prompt: "Hot tub status visualization", slot: canvas }
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 5
    message: "Hot tub ready. Open it?"
    image_entity: image.zen_image_canvas
    response_type: yes_no

# 5. Security alert with sticky notification
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 8
    title: "Security Alert"
    message: "Motion in back yard."
    image_entity: camera.back_yard_camera_high_resolution_channel
    tag: security_backyard
    notification_data:
      sticky: true
      channel: Security
      color: "#f44336"
      alert_once: true

# 6. Kata pipeline — title/message derived from ninja output
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 6
    kata_input: "{{ monk.data }}"
    notification_data:
      channel: ZenOS

# 7. Breakthrough gate bypass — send during sleep regardless of urgency
- action: script.zen_dojotools_postman
  data:
    mode: resolve_and_dispatch
    target: person.resident
    urgency: 5
    breakthrough: true
    title: "Package delivered"
    message: "UPS left a package at the front door."
```

---

## SP1 — Not Yet Implemented

- Per-target user cabinet resolution (all targets currently use default user cabinet)
- Family escalation loop
- `zen_postman_log` capping (currently last-write-wins)
- Work gate activation condition
- Content policy per channel
- Ack watch / `response_required` escalation

## SP2 — Planned

- Label-based push routing: set `push_device_labels: true` in user profile to use `zen_postman + zen_channel_push + person` label intersection on `device_tracker.*` entities instead of the `push_targets` name list.
