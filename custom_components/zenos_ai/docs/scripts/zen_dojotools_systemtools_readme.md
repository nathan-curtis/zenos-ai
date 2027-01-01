# Zen DojoTools SystemTools — v5.16.0

> **2027.1.0 (5.11.0):** `tool=pipeline_tuning` lists, previews and sets the summary pipeline settings. See [the settings](../components/systemtools.md#pipeline_tuning).

> **2026.12.0 (5.7.0 to 5.9.0):** `ha_log_viewer` answers what it found (`match_state`, `returned_count`, `match_count`, `match_range`, and a `coverage` block for `search`), and reads a log line with no timezone offset. `zen_health_report` carries advisory `log_findings` for known recurring log noise. The event emitter reserves the kind `room_state_changed`. See the [component page](../components/systemtools.md) for the detail. `ha_log_viewer` `mode=search` honors `lines=N` and sends the first N matching lines in file order; `match_count` counts the whole buffer, `returned_count` and `line_count` count the rows sent, and `truncated` is true when more matched than were sent.

> **2026.12.0 (5.6.2):** an unknown-icon repair is reported as `cosmetic`, not as a missing dependency, so it can't block approval guidance. A real missing service still is a missing dependency.

*`zen_dojotools_ha_log_viewer` v1.6.0 · `zen_dojotools_event_emitter` v1.0.0 (same file).*

*HA lifecycle management, log reading, event emission, and home mode — MCP-exposed*

---

> **Before approval, `zen_health_report` covers only the approval path:** cabinets, Flynn readiness, the internal API, and known issues on Postman, AlertManager, Display and Identity. The full report names the house's areas and devices, so it waits for the pass. **Cabinets near full:** the report adds `warn: cabinet near full` for each cabinet at or past 90% of the 128 KB cap, from `zen_cabinet_health`'s `cabinet_capacity`, naming `expand_drawer` and `expansion_sitrep`. The sensor's own state doesn't change. **Certs (5.4.0):** the full report's `certs` section separates gaps the agent can request (`agent_side`) from ones only a person can fix (`system_side`), with a `next_step`; the pre-approval view carries `certs.system_side`.

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only; `zen_health_report` stays open, trimmed to the approval path until the agent is approved. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

SystemTools is the ZenOS-AI system kernel — platform-level tools for keeping HA healthy and observable, plus the home mode engine that contextualizes everything else.

This package consolidates four script modules and the home mode subsystem:

| Component | MCP-Exposed | Purpose |
|---|---|---|
| `zen_dojotools_systemtools` | **Yes** | Config check, safe restart, reloads, and update management |
| `zen_dojotools_ha_log_viewer` | **Yes** | Log reading in five modes + HA 2025.11+ journal detection |
| `zen_dojotools_event_emitter` | **Yes** | Structured `zen_event` emission to the EventBus |
| `zen_dojotools_ha_api` | **No** | Internal HA API wrapper (do not expose) |
| Home Mode | N/A | Scheduled time-based mode transitions + presence detection |

---

## Setup Requirement

SystemTools requires a long-lived HA token in `secrets.yaml`:

```yaml
ha_bearer: "Bearer <your-long-lived-token>"
```

Generate at: **Settings → Profile → Security → Long-Lived Access Tokens**

This token is read once at script execution — it is never passed in call signatures or exposed to the agent.

---

## zen_dojotools_systemtools

Config validation, safe HA restart, and update management. Every destructive operation requires explicit confirmation.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `tool` | select | — | Which tool to run (see below) |
| `confirm_action` | boolean | `false` | Required `true` for destructive operations |
| `entity_id` | text | — | Required for update actions — the `update.*` entity |
| `do_backup` | boolean | `false` | Create a backup before installing an update |
| `force_action` | boolean | `false` | `cabinet_schema_upgrade` only: run the ACL migration as a repair even when the schema stamp is current |

### Tools

#### `ha_config_check`

Validates your HA configuration without restarting. No confirmation required.

```json
{
  "tool": "ha_config_check",
  "result": "go",
  "valid": true,
  "errors": null,
  "message": "Config check passed."
}
```

Returns `"nogo"` with an errors array if validation fails.

---

#### `ha_restart`

Restarts Home Assistant. Requires `confirm_action: true`.

**Always runs a config check first.** If the config check fails, the restart is blocked:

```json
{
  "tool": "ha_restart",
  "result": "nogo",
  "errors": ["..."],
  "message": "Restart BLOCKED — config check failed. Fix errors before restarting."
}
```

If config is clean, restart proceeds:

```json
{
  "tool": "ha_restart",
  "result": "success",
  "config_check": "passed",
  "message": "Restart initiated."
}
```

---

#### `cabinet_schema_upgrade`

Flips every cabinet to schema v1 (mount-aware) through cabinet admin. Then, when the system cabinet's `acl_schema` stamp is behind (or `force_action: true`), runs Identity's `acl_migrate` with `dry_run: false`.

Answer fields: `result` (`error` when the migration ran and wasn't clean), `message`, and `acl_migrate: {status, changed, remaining, schema_stamped}` (null when the migration didn't run). Run `acl_migrate` as a dry run first if you want to review the class plan; see [Identity](zen_dojotools_identity_readme.md#acl_migrate--bring-every-cabinet-to-acl-v2).

#### `ha_update_install`

Installs an available update. Requires `confirm_action: true` and a valid `entity_id`.

```yaml
tool: ha_update_install
entity_id: update.home_assistant_core_update
do_backup: true
confirm_action: true
```

---

#### `ha_reload_all`

Reloads all YAML domains: automations, scripts, scenes, groups, helpers, timers, counters, schedules, YAML template sensors, MQTT YAML entities, zones, rest/command_line, custom Jinja templates, themes, and the `homeassistant:` core block.

**Config check runs first** — blocked on nogo. **Deferred via scheduler** — script fires `zen_event(kind: deferred_reload_all)` and exits; the Scheduler automation handles the actual reload from automation context. This avoids the `asyncio.InvalidStateError` that occurs when a script calls `homeassistant.reload_all` directly after a `response_variable` child call. Returns immediately with `result: success` and `config_check: passed` when queued.

**LAST RESORT ONLY** — use targeted reload modes (`ha_reload_scripts`, `ha_reload_automations`, etc.) whenever possible. `ha_reload_all` reloads every domain and should only be used when targeted reloads cannot resolve the issue.

A targeted reload can still interrupt: `ha_reload_automations` stops any automation that is mid-run.

---

#### `ha_reload_scripts`

Reloads scripts only. Config check runs first. Deferred via `zen_event(kind: deferred_script_reload)`. Returns immediately.

Use when automations are actively running and you do not want to interrupt them.

**Ships as a hard dependency pair with `dojotools_scheduler.yaml`.** The Scheduler must be loaded to handle the deferred events. Both files must be reloaded together.

---

#### `ha_update_skip` / `ha_update_clear_skipped`

Skip or un-skip a pending update. Both require `confirm_action: true` and `entity_id`.

---

#### `pnotif_list`

List all active HA persistent notifications. Returns `{count, notifications[]}` where each entry has `notification_id`, `title`, `message`, `created_at`.

> **Caveat:** reads `states.persistent_notification` — HA 2025.x+ may store some notifications outside the state machine. `count=0` does not guarantee the HA panel is clear; verify in UI if suspicious.

---

#### `pnotif_raise`

Create a new persistent notification. Fields: `notif_id`, `notif_title`, `notif_message`. All optional — HA generates an ID if omitted.

---

#### `pnotif_edit`

Update an existing persistent notification by re-raising it with the same `notif_id`. Fields: `notif_id`, `notif_title`, `notif_message`.

---

#### `pnotif_dismiss`

Dismiss a persistent notification by ID. Requires `notif_id`.

---

#### `repairs_list`

List all active HA repairs (issues). Reads via the Jinja `issues()` global — the only way to reach HA's Issue Registry from a template; there is no REST endpoint for it (confirmed 404 on `/api/repairs/issues`, WebSocket-only). Returns `{count, issues[]}` where each entry has only `issue_id`, `domain`, `created`, `dismissed_version`, `is_persistent` — `issues()`'s real shape does **not** expose `severity`/`is_fixable`/`title`, so the response no longer fabricates them.

Fixable issues: use `ectoplasm mode=repair_remove` or `mode=repair_ignore_all` with the `domain`+`issue_id` from this list. Spook-created issues have `domain: spook` (not `zenos`).

---

#### `repair_fix`

Fix a single HA repair issue. Delegates to `script.zen_dojotools_ectoplasm` with `mode: repair_remove`. Requires `confirm: true`, `repair_domain`, and `issue_id`. Returns the ectoplasm result.

---

#### `notice_dashboard`

Aggregate system health view. Pulls ZenOS active alerts + persistent notifications + HA repairs in one call. Returns `action_queue[]` — a pre-built list of `{priority, item, tool, call}` entries ready to fire, ordered by urgency. Use this first for triage rather than calling `alertmanager`, `pnotif_list`, and `repairs_list` separately.

**`verbose`** (boolean, default `false`): every section previously restated full detail alongside `action_queue`, roughly doubling response size on any system with more than a couple non-green items. Default now returns counts + a short preview (first 3 items) per section, and `home_mode_anchor_health.conflicts` collapses into one summary entry instead of one per pair. Set `verbose: true` to restore the full untruncated dump.

---

#### `render_dojo`

Returns a rendered copy of the Dojo cabinet contents in prompt-ready format — the same view Friday sees at inference time. Read-only. Useful for debugging what the AI has access to and verifying KFC content is loading correctly.

---

#### `render_system`

Returns a rendered copy of the System cabinet (Cortex, Directives, Purpose) in prompt-ready format. Read-only. Useful for verifying that `zen_admintools_prompt_loader` wrote the expected version of each prompt primitive.

---

#### `envelope_check` (2026-08-14, pilot)

Diagnostic for the canonical `envelope()` macro (Zammad #10297) — calls `envelope()` directly and returns both its output and live diagnostics on the priority-inject drawer (`priority_inject_drawer_entry_count`, `priority_inject_entries_with_display_field`). Note this tool dispatches on a `tool=` field, not `mode=`, unlike the rest of this script. Read-only, no state written. See `zen_os1_jinja.md`'s `envelope()` section for the macro itself.

---

#### `prompt_health`

Returns a prompt health report: token counts per major prompt section (Cortex, identity, active components, zen_summary, home_overview), total estimated context size, and a `budget_ok` flag. Use to diagnose context stuffiness before it degrades agent quality.

---

#### `pipeline`

Returns live pipeline status: which kill switches are active, the last Ninja and SuperSummary run timestamps, component count, and `zen_agent_health` sensor state. Single-call triage view without needing to read individual health sensors.

---

#### Versioned maintenance scripts

Versioned repair scripts live in the Admin/Recovery plane and are not part of the normal conversation-agent surface.

Use `script.zen_admintools_run_repair` with `confirm_action: true` for human-approved maintenance, or run the target `maint/` script directly from Developer Tools when following a release note.

---

## zen_dojotools_ha_log_viewer

Log reader with five access modes. Automatically detects HA 2025.11+ journal mode (no log file) and returns guidance rather than an error.

**Cert (2027.1.0, 1.5.0):** every read mode needs `zenos.system.log_read` level 1, checked before anything is read. A refusal is `status=error` with `can_request`.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | select | `tail` | `tail`, `search`, `full`, `summary`, `page` |
| `pattern` | text | — | Regex pattern (required for `search`) |
| `lines` | number | `5000` | Lines to return (`tail` and `summary`) |
| `start` | number | `1` | Starting line (`page` mode) |
| `count` | number | `500` | Window size (`page` mode) |
| `column` | number | `1` | Where to start within a line (`page` mode) |

### Modes

| Mode | What It Returns |
|---|---|
| `tail` | Last N lines — recent activity |
| `search` | Lines matching a regex pattern |
| `full` | Entire log (auto-truncated at 240KB) |
| `summary` | First N lines from the top |
| `page` | A window of `count` lines starting at `start` |

**Long lines (1.6.0).** A line over 2000 characters is cut in every mode and says which column to continue
from. Read the rest with `mode=page start=<line number> column=<N>`. This needs one Home Assistant restart
after updating, not a reload.

### HA 2025.11+ Journal Mode

From HA 2025.11, `home-assistant.log` no longer exists — logs went to the system journal. If the log file is missing, the viewer detects your HA version and returns a structured `journal_mode` response instead of an error:

```json
{
  "status": "journal_mode",
  "log_file_present": false,
  "expected_behavior": true,
  "root_cause": "core_logging_changed_to_journal",
  "user_guidance": {
    "recommended_actions": [
      "Use Settings → System → Logs",
      "Install HACS file-logger to restore persistent log"
    ]
  }
}
```

### Response Format

```json
{
  "status": "success",
  "mode": "tail",
  "lines_requested": 500,
  "truncated": false,
  "line_count": 312,
  "result": "..."
}
```

---

## zen_dojotools_event_emitter

Emits structured `zen_event` events onto the HA EventBus. Used for observability, breadcrumbs, and trace reconstruction. Does not alter system state.

See the full specification: **[Event Emitter Readme](zen_dojotools_event_emitter_readme.md)**

### Quick Reference

```yaml
mode: emit
component: friday
severity: info
kind: summary_force
summary: Forcing immediate summary of hot_tub_manager
```

Fires a `zen_event` on the EventBus and writes a structured entry to the system log via `system_log.write`. `severity: warn` is mapped to `level: warning` for the log write (core's `system_log.write` only accepts `warning`, not `warn`) — all other severities pass through unchanged.

**Common `kind` values:**

| Kind | Usage |
|---|---|
| `summary` | Standard summary emission |
| `summary_request` | Routine: run one KFC summary now, through the normal gates (see Scheduler docs) |
| `summary_force` | Maintenance only: forced KFC summary (see Scheduler docs) |
| `kata_emit` | Kata state change |
| `heartbeat` | Periodic component health signal |

---

## zen_dojotools_ha_api

Internal HA API wrapper. **Do not expose to the conversation agent.**

Used internally by `zen_dojotools_systemtools` (config check before restart). Provides whitelisted GET access and POST to a fixed set of HA API paths:

```
error_log, events, services, config,
system_health/info, hassio/info, hassio/logs
```

All API calls go to `127.0.0.1:8123` (localhost only). Auth token is read from `secrets.yaml` — never passed at call time.

---

## Supervisor API Probe Infrastructure

Internal, not conversation-agent-exposed. Backs `zen_log_enable` and any future mode that needs Supervisor-level access (container log level, add-on control) rather than Core's own REST API.

- **`zen_ha_cli_probe`** (`shell_command`) — read-only check of whether the Supervisor `ha` CLI binary is reachable from Core's container. Confirmed **not reachable, on every install checked so far** — this is why Supervisor access goes through the REST API instead of shelling out to the CLI.
- **`zen_supervisor_call`** (`shell_command`): one GET or POST to the Supervisor API over its Unix socket (`$SUPERVISOR_SOCKET`), which needs no token. An install without the socket falls back to `SUPERVISOR_TOKEN` over the network, which Home Assistant stops accepting in 2027.6.
- **`mode=zen_supervisor_probe`** — read-only diagnostic. Confirms the Supervisor API answers, via `GET core/info`; `via` says which route (`socket` or `token`). Use this to tell "Supervisor access is broken" apart from "the real command I'm trying to run is broken" before assuming the latter.

---

## Home Mode

Home mode is the system's contextual heartbeat. Friday reads `sensor.zen_home_mode` to understand what phase of the day it is, and the Scheduler uses home mode changes as a trigger for summarization.

### The Eight Modes

| Mode | Typical Time | Meaning |
|---|---|---|
| `Night-Late` | 23:00–06:00 | Sleep / late night |
| `Home-Wake` | 06:00–08:00 | Early wake |
| `Home-Morning` | 08:00–10:00 | Morning routine |
| `Home` | 10:00–17:00 | Normal daytime |
| `Home-Evening` | 17:00–21:00 | Evening |
| `Night` | 21:00–23:00 | Winding down |
| `Away` | Anytime | All occupants absent — **hold state** |
| `Paused` | Anytime | Manual freeze — **hold state** |

`Away` and `Paused` are **hold states** — they block automatic schedule transitions. The system won't advance to the next scheduled mode until the hold is released.

### How Transitions Work

Four automations manage the mode lifecycle:

| Automation | Trigger | What It Does |
|---|---|---|
| `zen_hm_init` | HA start | Evaluates current time window, sets correct mode (skips Away/Paused) |
| `zen_hm_schedule` | Each schedule anchor fires | Evaluates time window, advances mode (skips Away/Paused) |
| `zen_hm_away` | `zone.home` drops below 1 | Sets mode to `Away` |
| `zen_hm_presence_return` | `zone.home` rises above 0 | Releases Away hold, evaluates window |

The time-window evaluator (`script.zen_hm_evaluate_window`) is the single source of truth for the anchor → mode mapping. All automations delegate to it.

### Schedule Anchors

All six time boundaries are configurable via `input_datetime` helpers (Settings → Helpers):

| Helper | Default | Marks Start Of |
|---|---|---|
| `zen_am_start` | 06:00 | Home-Wake |
| `zen_morning_start` | 08:00 | Home-Morning |
| `zen_daytime_start` | 10:00 | Home |
| `zen_evening_start` | 17:00 | Home-Evening |
| `zen_night_start` | 21:00 | Night |
| `zen_late_night_start` | 23:00 | Night-Late |

Change an anchor and the schedule adjusts immediately — no automation edits needed.

### Additional Helpers

| Helper | Purpose |
|---|---|
| `binary_sensor.zen_quiet_hours` | True when inside quiet hours window (midnight-wrap aware) |
| `binary_sensor.zen_work_hours` | True during configured work hours |
| `input_boolean.zen_guest_mode` | Guest presence flag (set manually or by AI) |
| `input_boolean.zen_entertaining` | Hosting/entertaining flag |

`zen_quiet_hours` correctly handles windows that cross midnight (default: 23:00–06:00).

### Paused Mode

Setting mode to `Paused` freezes the schedule. Useful when you want Friday to stop making context-driven changes (during a party, maintenance, etc.). Release it manually by setting the mode back to any other non-hold state.

---

## Dependencies

| Dependency | Purpose |
|---|---|
| `secrets.yaml` → `ha_bearer` | HA API auth token |
| `rest_command.ha_api_get` / `ha_api_post` | HA REST API calls |
| `shell_command.zen_log_*` | Log file access |
| `shell_command.zen_ha_cli_probe` / `zen_supervisor_call` | Supervisor CLI reachability check + Supervisor API calls |
| `zone.home` | Presence detection for Away mode |
| `input_datetime.zen_*` | Schedule anchors and time windows |
| `update.*` entities | Update install/skip targets |

---

## Version History

| Version | Change |
|---------|--------|
| v5.6.1 | `scheduler_anchors` can repair anchors a reset left at 00:00 (every set was refused). A set checks only its own two pairs, a 00:00 neighbor counts as unset, and the reply lists `still_out_of_order`. |
| v5.6.0 | Gate fixes (also in 2026.11.1 as 5.4.4). `cabinet_schema_upgrade` needs `zenos.system.cabinet_lifecycle_control` level 1, checks the schema flip, and skips the ACL migration when the flip was refused or failed. `ha_reload_scripts`, `ha_reload_automations`, `ha_reload_templates` and `ha_reload_template_entities` need `zenos.system.reload_restart` like `ha_reload_all`. |
| v5.5.0 | The health report names the security watchers and any disabled automation. The Zen Security Sentry or the Auto-Arm Watcher unavailable is critical (Home Assistant disables a whole automation when one trigger is invalid; for the Sentry the likely cause is Spook); turned off or missing is a warning. Any other unavailable automation is one warning listing them. A leftover registry entry for an automation that no longer exists isn't counted. `dependencies` carries `security_watchers` and `automations_unavailable`. |
| v5.4.3 | The health report tells a Spook that failed to load from one that isn't installed. On Home Assistant 2026.11 or later, no Spook services at all is one critical issue naming both causes (Spook 5.6 to 5.10 can't load on 2026.11). A Spook older than 5.7.0 is a warning. |
| v5.4.2 | `zen_health_report`'s approval-path check counts only a missing dependency, a notify target the approval push needs. Spook's unknown icon, unknown entity and missing label findings no longer put a fresh install in `system_side`. |
| v5.4.1 | `repair_fix` calls Ectoplasm with `mode:` in place of the deprecated `action_type:` alias, and the `repair_list` hint names `mode=`. |
| v5.4.0 | `zen_health_report` has a `certs` section that says what the agent may do and whose problem a cert gap is. `agent_side` lists each cert the household's responsible agent lacks, at the level and stage it needs and what it holds back; a request fixes these, and `next_step` says which (`zen_dojotools_persona_editor mode=cert_req_grant`, or the `zenos_agent_parity` bundle for several read certs). `system_side` lists what no request can fix (identity policy, a responsible agent that is not onboarded, the ACL schema, the vault, the approval path); tell a person. `tool_side` lists an act a tool cannot take. `posture` shows `seed_cert_mode`, the console override, and components still on the 11 legacy lists that 12 removes. The diagnosis leads with it, and `onboarding_required` from agent health counts as an issue. The pre-approval view carries `certs.system_side`. |
| v5.3.2 | The zen_system KFC uses the health check's staleness thresholds: `zen_summary` is stale past 25 minutes and critically stale past 45, not 15 and 30. A skipped SuperSummary run no longer reads as a critical stale summary. `kfc_manifest` reports the current version. Text only. |
| (2026-08-14) | New `envelope_check` pilot diagnostic — see above. Dispatches on `tool=`, not `mode=`; tool_manifest version wasn't bumped for this addition, flagging per the known version-source normalization gap. |
| v5.2.3 (2026-08-02 patch) | `zen_health_report`'s flat `health_sensors`/`reasons` dict pair replaced with a nested `flynn_ready.dependencies` cascade mirroring the real dependency chain (`labels`, `cabinet`, `monastery` → `ninja_summarizer`/`supersummary`, `agents`, `capsule`) instead of reading as unrelated same-level siblings — `ninja_summarizer`/`supersummary` genuinely feed `monastery_health`'s own rollup, and `flynn_system_ready` itself derives from labels + cabinet + monastery together. No other top-level key (`resolvers`, `kill_switches`, `schema_ok`, the Spook/API `dependencies` block, `known_issues`, `diagnosis`, etc.) changed. Also added capsule visibility (`flynn_ready.dependencies.capsule`: `state`/`schema`/`signature_status`/`reason`) — previously `zen_health_report` had zero signal for essence schema at all, forcing a separate `mode=prompt_health` call. Companion fix in `zen_os_1.jinja`'s `prompt_health_check()`: `error` used to fire for any non-`three_layer` essence, conflating a genuinely missing essence with the universal, fully-functional `legacy` schema every real install (including production) actually runs on. `error` is now reserved for a missing essence; `legacy` reads as `warn`. |
| v5.2.3 (2026-08-01 patch) | The `has_service` check behind `spook_installed` never verified HTTP status — a 401 (bad/missing `ha_bearer` secret) returns a JSON error body that parses fine as "service not found," making `spook_installed: false` indistinguishable from Spook genuinely being absent even though it's installed and running. Now checks the response status is 2xx first; surfaces `api_ok`/`api_status` on the raw check and `internal_api_ok`/`internal_api_status` on `zen_health_report` — diagnostic-only, Gate 0's real label-creation path never reads `spook_installed`. Also added `ai_task_entity_valid`/`ai_task_entity_hint`: the old check only verified the helper was non-empty, not that it was a real `ai_task.*` entity — a malformed value (missing domain prefix) sailed through silently until something downstream crashed calling it. The hint matches by object_id to suggest the likely-intended real entity. |
| v5.2.3 | `check_config`'s response parser handles a raw-string HA response (Content-Type detection miss) instead of silently collapsing to `{}` and always reading as invalid regardless of real config validity. `notice_dashboard` gains `verbose` (default `false`) — see above. |
| v5.2.2 | `zen_health_report` checks for the Spook HACS integration directly (via a narrow `zen_sutra_ha_api` service-existence check for `homeassistant.create_label`, not the full services dump — the full registry is large enough to hit the internal REST-fetch truncation limit and a truncated cut mid-JSON silently misparses) and surfaces `dependencies.spook_installed` plus a top-priority diagnosis line when missing. `homeassistant.create_label`/`rename_label`/`remove_label` are Spook-provided, not core HA — without it, Flynn Gate 0 (auto-create missing labels) fails with an opaque "unknown action" error with zero indication it's a missing prerequisite. New `known_issues` field cross-references every open HA repair against a curated dependency map (ToDo/Calendar/Mail/Teams/Music Assistant/Print Shop/Postman/Inventory/Flynn Stepgate Sentinel), categorizing each as `missing_dependency`/`label_gap`/`informational`/`unclassified` with an install hint — pure visibility, no auto-install, degrades gracefully. New `component_freshness` field surfaces per-KFC-component last-run staleness (`ok`/`stale`/`very_stale`) in the same call, without a separate `mode=pipeline` round trip. Also: the underlying `zen_sutra_ha_api` REST-fetch cases (8 occurrences) were rendering the full untruncated response body through Jinja before their own truncation step ever ran — dead-code truncation for any endpoint whose body exceeds the render limit, which the full `services` listing reliably does on a system with ~84 `zen_*` scripts. |
| v5.2.1 | `zen_health_report` now surfaces `sensor.zen_label_health` directly (`health_sensors.labels`/`reasons.labels`) instead of only inheriting it second-hand through `agent_health`. New `label_cabinet_consistency` block (`consistent`, `label_health_state`, `label_health_missing`, `cabinet_health_state`) — `zen_label_health` and `zen_cabinet_health` derive missing-required-label state from the same source and should always agree; a disagreement is flagged as a `SENSOR CONFLICT` (stale template render, not two real problems) with `ha_reload_templates` as the suggested first move. |
| v5.1.1 | `render_dojo`, `render_system`, `prompt_health` — prompt inspection tools. `pipeline` — pipeline status view. `tool` field resolves `(mode \| default...) or (tool \| default...)` alias for backward compat. Safer `int()` defaults throughout (`\| int(600)`, `\| int(300)`). |
| v5.1.0 | `ha_reload_all` / `ha_reload_scripts` deferred via `zen_event` kinds (`deferred_reload_all`, `deferred_script_reload`). `zen_health_report` reads 7 resolvers + 5 health sensors incl. `zen_agent_health`. HALMark FG-35/36/37 surfaced in help response. |
| v4.8.0 | `pnotif_list`, `pnotif_raise`, `pnotif_edit`, `pnotif_dismiss` — persistent notification CRUD. `repairs_list`, `repair_fix` — HA repairs surface. `notice_dashboard` — aggregate triage view with pre-built `action_queue[]`. |
| v4.5.9 | `ha_reload_all` and `ha_reload_scripts` deferred via `zen_event`. Closes asyncio `InvalidStateError` WONT FIX. All four reload modes now config-check gated. Requires Scheduler support for deferred reload events. |
