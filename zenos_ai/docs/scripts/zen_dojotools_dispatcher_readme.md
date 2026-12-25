# Zen DojoTool Dispatcher — v5.6.23

> **2027.1.0 (5.6.22, 5.6.23):** run records are read from the scratchpad cabinet, and a lens whose provider script is missing or disabled reports `provider_no_tool` instead of failing the request.

> **2026.12.0 (5.6.18, 5.6.19):** a dispatched `zen_dojotools_filecabinet` call with `action_type` `clone` is refused (`admin_only`), because the dispatcher runs with no user behind it and the tool's own check can't see who asked. A message in a dispatched Postman or Announce call that isn't text is passed on as empty, so the tool refuses it cleanly.

> **2026.12.0 (5.6.16, 5.6.17):** the urgency handler finds the Dojo cabinet by its label id, and an exception ticket needs a declared, true [exception condition](#disposition-policy).

> **2026.12.0 (5.6.14, 5.6.15):** the urgency handler enforces a component's [`disposition_policy`](#disposition-policy) and serves a new routine-task disposition, `household_task`.

> **2026.12.0 (5.6.13):** the lens bus carries tool anchors (anchor type `tool`), and the registry keeps a provider's `anchor_match`.

> **2026.12.0 (5.6.x):** the [drain router](#zen_scheduler_drain_router) works out each component's staleness from its own schedule, recovers the `system` tier too, and sends a routine `summary_request`, never a force. It writes one log line per recovery saying why. Flynn's health resummarize sends `summary_request` too. Reload automations.

> **2026.11.0:** The declared-act route. A tool with no hand-written route is called if its `tool_manifest` declares an `act`: the dispatcher reads the declaration itself and calls only that mode, with only the declared args (enum values checked) plus `kata_input`. The payload never picks the mode, and a hand-written route always wins. See [Declared acts](../kung_fu/building_a_kfc.md#declared-acts).

*Automation — no `tool_manifest`, so the file header version is canonical. `zen_dojotools_lens_dispatch` (same file): v1.2.1. An item a provider returns through two anchors is one entry carrying both anchor contexts. A provider that answers `not_configured` with nothing returned reads `unavailable` (`provider_not_configured`), not success with 0.*

**File:** `packages/zenos_ai/dojotools/dojotools_dispatcher.yaml`
**Automations:** `zen_dojotool_dispatcher` and supporting routers (single dispatch automation as of v5.2.0 — see below)

---

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

The Dispatcher is ZenOS-AI's event-driven inter-tool communication layer. Instead of tools calling each other directly via `action: script.*` (which hard-faults if the script is missing or renamed), all tool-to-tool calls go through the dispatcher via the event bus. Unknown tools return a structured error. Nothing crashes.

**Three benefits over direct script calls:**

1. **Fault isolation** — unregistered tools return `dojotool_dispatch_error` rather than killing the sequence.
2. **Version routing** — `tool + version` resolves to a specific script. Tools can be renamed or versioned without touching callers.
3. **Observability** — every inter-tool call is visible on the event bus at no extra cost.

Direct `action: script.*` calls still work and are unaffected. Migrate opportunistically.

---

## Single-Automation Architecture (v5.2.0+)

Before v5.2.0, this was a two-automation design: `zen_dojotool_dispatcher` handled explicit field-mapped tools directly and forwarded everything else via a `zen_event(kind: dojotool_route)` to a second automation, `zen_dojotool_tool_router`, which held the generic arms. As of **v5.2.0 (2026.6.0)**, that split was merged into one automation with one routing table — the `dojotool_route` event and the Tool Router automation are both gone. If you see either mentioned anywhere (comments, old handoffs, memory), it's describing the pre-merge architecture.

```
Caller
  └─ fires zen_event(kind: dojotool_call)
       └─ zen_dojotool_dispatcher
            ├─ Registered arm (choose block, one per tool) → calls backing script → fires dojotool_return
            └─ default (no matching arm) → fires zen_event(kind: dojotool_dispatch_error), error: unknown_tool
```

Listens for `zen_event(kind: dojotool_call)`. The registry is a single `choose` block — one arm per `tool` + `version` pair. Every arm maps payload fields to script fields, calls the script, captures `response_variable: _result`; the automation then fires `dojotool_return` once at the end for every path (including the `default` unknown-tool fault) with the accumulated `_result`.

**Adding a new tool:** add one `choose` arm mapping `_payload.get(field, default)` to the backing script's fields. That's the entire API surface — no second automation, no routing event to fire.

---

## Caller Pattern

```yaml
# 1. Generate a correlation_id (use guidgen or a UUID)
- action: script.zen_dojotools_calculator
  data:
    operator: guidgen
  response_variable: _guid_result

# 2. Arm wait_for_trigger on correlated return
# 3. Fire the dojotool_call event
- event: zen_event
  event_data:
    event:
      kind: dojotool_call
      tool: zen_dojotools_filecabinet
      version: "1"           # optional, defaults to "1"
      correlation_id: "{{ _guid_result.result }}"
      payload:
        mode: get
        volume_entity_id: "{{ my_cabinet }}"
        key: my_drawer
        caller_token: "{{ caller_token }}"

# 4. Receive correlated return
- wait_for_trigger:
    - trigger: event
      event_type: zen_event
      event_data:
        event:
          kind: dojotool_return
          correlation_id: "{{ _guid_result.result }}"
  timeout: '00:00:30'
```

The `correlation_id` field is required. A call without it returns `dojotool_dispatch_error` with `error: missing_correlation_id` and stops.

---

## Event Reference

| Event | Direction | Key Fields |
|---|---|---|
| `dojotool_call` | Caller → Dispatcher | `tool`, `version`, `correlation_id`, `payload` |
| `dojotool_return` | Dispatcher → Caller | `correlation_id`, `tool`, `version`, `result` |
| `dojotool_dispatch_error` | Dispatcher → Bus | `tool`, `version`, `correlation_id`, `error`, `message` |

All events are `zen_event` type. Filter by `event_data.event.kind`.

---

## Tool Registry

One flat `choose` block, one arm per `tool` + `version` pair — no tiering, no duplicate arms:

| Tool | Notes |
|---|---|
| `zen_dojotools_provisioner` v1 | Full cabinet provisioning field set |
| `zen_admintools_cabinetadmin_factory` v1 | Cabinet factory — confirm_action gate |
| `zen_admintools_cabinetadmin` v1 | Cabinet admin — mode/schema_version |
| `zen_dojotools_filecabinet` v1 | Large field set including ACL, label, expiry |
| `zen_dojotools_inspect` v1 | Entity inspection — output_fields, infer, drawer_key |
| `zen_dojotools_query` v1 | Entity query — filter_json, target_entities |
| `zen_dojotools_index` v1 | Index build — index_command, filter_json (JSON-safe deserialization) |
| `zen_dojotools_manifest` v1 | Manifest rebuild — show_hidden, show_stacks, extended |
| `zen_admintools_summarizer_act` v1 | Routes to `zen_admintools_prompt_loader` mode=whitelist |
| `zen_dojotools_urgency_handler` v1 | Catch-all triage lane for `action_required=true` events — see [Urgency Handler](#urgency-handler) |
| `zen_dojotools_todo` v1 | To-do list CRUD |
| `zen_dojotools_calendar` v1 | Calendar read/write |
| `zen_dojotools_security_manager` v1 | Security panel — arm/disarm/read_state |
| `zen_dojotools_postman` v1 | Canonical notification dispatch (`resolve_and_dispatch` default mode) |
| `zen_dojotools_room_manager` v1 | Room topology — portals, occupants, boundary links |
| `zen_dojotools_labels` v1 | Label CRUD — target_entities, label_list |
| `zen_dojotools_covers` v1 | Cover control — position, tilt, scene |
| `zen_dojotools_climate` v1 | Climate control — temperature, hvac_mode, fan |
| `zen_dojotools_spamaster` v1 | Spa master controller — full field set |
| `zen_dojotools_announce` v1 | TTS announcement |
| `zen_dojotools_autovac` v1 | Vacuum management |
| `zen_stack_firefly` v1 | Firefly III Lens Bus provider — direct dispatch arm alongside its registry-based Lens Bus routing |
| `zen_stack_battery` v1 | Battery Notes Lens Bus provider (2026.7.1) — same dual-path shape as firefly above |

**`zen_dojotools_notification_router` was removed entirely in v5.3.0 (2026-07-04)** — no backing script existed for it. A caller using that legacy tool name now falls through to `default` (`unknown_tool`). Use `zen_dojotools_postman` directly instead.

---

## Urgency Handler

`zen_dojotools_urgency_handler` is the catch-all triage lane for `action_required=true` events that fall through both the rollup request (`supersummary_request`, needs `urgency >= drift_threshold`) and the four-layer autonomous-remediation gate (needs `urgency >= push_floor` **and** a non-empty `suggested_act_event`). Those low-urgency, no-automatable-action "needs a human" signals are routed to Taskmaster as a real task (priority scaled from urgency; no Postman push — anything push-worthy already went through the four-layer gate).

- **Dedup.** Every ticket it creates is tagged with a stable per-component tag. It also tags the ticket with the component slug, the anchor the Radar lens finds. Before creating, it searches for an already-open ticket carrying that tag: found → a recurrence note is added to the existing ticket; not found → create, then tag it so the next occurrence finds it. If the tag search finds nothing, it falls back to an exact-title search, since each ticket's title is set deterministically at creation. The tag write is checked after creation, and a failed tag fires `urgency_handler_dedup_tag_failed` so it can be traced.
- **No-signal guard.** When there's no existing ticket **and** `urgency <= 0` **and** both `attention` and `suggested_act_event` are empty (missing, blank, or explicit `null`), `task_create` is skipped entirely and the handler returns `status: suppressed_no_signal` instead of opening an empty "Action required" ticket.
- **Disposition.** The request carries a disposition: `exception_ticket` (a Radar ticket, as before), `household_task` or `none`.

### Disposition policy

A component's own definition may carry a `disposition_policy`. `bootstrap_kfc` stores it in the mounted drawer and rewrites the mount when it changes. With no policy key everything works as before.

```yaml
disposition_policy:
  allowed: [no_action, summary_refresh, household_task, exception_ticket]
  exception_conditions:
    <key>:
      title: "Dishwasher stuck"             # 80 characters at most
      when: {entity_id: binary_sensor.example, state: "on"}
      for_minutes: 30                        # 0 to 1440
  task_conditions:
    <key>:
      title: "Unload the dishwasher"          # 80 characters at most
      when: {entity_id: input_boolean.example, state: "on"}   # one entity, one value, 40 characters at most
```

- **Held to it (5.6.14).** A policy that is malformed, or doesn't list `exception_ticket`, refuses the ticket (`refused_disposition`; nothing is searched, noted or created; a warning is logged), unless the urgency is at the life-safety bypass or above.
- **`household_task` (5.6.15).** The Ninja asks for the first declared condition whose entity is in its state now. The handler re-reads the stored policy and the live state, so a request can't choose the title, entity, state or backend. It creates the item through Taskmaster `task_create ensure=true` (an open item with the same title is returned, never filed twice) and files no Radar ticket. A condition is one entity's state equal to one value: no expressions.
- **Exception tickets (5.6.17).** A policy that allows `exception_ticket` must declare `exception_conditions`. A ticket request names one key; the receiver re-reads the stored definition and the live state, and the entity must equal the declared state and have held it for `for_minutes`. No key, an unknown or invalid condition, one not true now, or none declared is `refused_disposition` with the reason, and nothing is searched, noted or created. A qualifying request is deduplicated on the component and the condition, and its tag and title come from the definition, not from prose. Life-safety urgency, a component with no policy and an unreadable definition are unchanged.
- **Chain target (5.6.17).** A request that carries `chain_target` is suppressed only when that exact target is in the component's `chain_to`, and refused `chain_target_not_declared` when it isn't. No target keeps the old behavior.
- **Refusals** are typed (`refused_disposition` with a reason): `no_policy`, `disposition_policy_invalid`, `household_task_not_allowed`, `task_condition_unknown`, `task_condition_invalid`, `task_condition_not_met`, and `disposition_not_served_here` for any other disposition.
- **Ack suppression happens upstream.** A KFC component acknowledged via `zen_dojotools_alertmanager mode=ack` (with `condition_key` = the component's `kata_key`) never reaches this handler — the summarizer suppresses the emission first. See [AlertManager → Acknowledgements](../components/alertmanager.md#acknowledgements).

---

## Supporting Routers (same file)

### `zen_identity_manifest_router`
Listens for `zen_event(kind: identity_manifest_rebuild)` (fired by Provisioner and CabinetAdmin). Calls `zen_dojotools_manifest` to rebuild `zen_library_manifest` in the household cabinet. Mode: `queued` — provision/deprovision sequences serialize cleanly. Fire-and-forget.

### `zen_label_mutation_router`
Listens for `zen_event(kind: label_mutation)` (fired by Labels on any successful write). Calls `zen_dojotools_index (mode: build_compact_index)` to rebuild `_compact_index`. Also rebuilds on HA start and at 06:00, 12:00, 18:00, 00:00. Mode: `queued` — burst label ops don't race each other.

### `zen_scheduler_drain_router`
Recovery for components the scheduler shed or missed. It sends a `summary_request` (the normal, gated path; see [Scheduler](zen_dojotools_scheduler_readme.md#requesting-a-run)) for one component at a time. Mode: `single`.

**Candidates.** A dojo drawer is a candidate when it is:
- a component drawer: it declares `kata_key` or `trigger_subscriptions` (views and mounts kept in the dojo cabinet are not);
- tier `system`, `keeper`, `direct` or `ambient`;
- enabled (`meta.enabled` not false);
- not a cache slot (`role: cache`): the Ninja skips those, so they never get a timestamp;
- not cooling down: if the Ninja tried it within its staleness window (`zen_ninja_last_run_<kata_key>`) and no fresh kata came of it, it waits for the next window.

**Age and staleness.** The router uses `kfc_freshness` in `zenos_health.jinja` (5.6.9), the same rule SuperSummary uses to flag stale summaries. Age runs from the last successful refresh: `last_run_at` or `generated` in the kata, whichever is newer, found by the drawer's `kata_key`. Stale is twice the component's shortest periodic subscription (`every_10_minutes` 10, `quarter_hour` 15, `hourly_trigger` 60, noon and midnight together 720, one daily 1440). A declared `staleness_minutes` wins, and an event-only component is stale after a day. `overdue` is age as a percent of stale.

**Routes.**
- **Quiet drain:** when `sensor.zen_scheduler_queue_depth` stays below 4 for 3 minutes (and below `drain_below`, default 3, from `zen_scheduler_config`), it takes the most overdue component that is at least half way to stale. `system` sorts first.
- **Starvation check:** every 10 minutes, whatever the pressure, it takes the first component past its staleness.

**Record.** The request carries `reason: drain_router`, `route`, `age_minutes`, `staleness_minutes`, `staleness_source` (`declared`, `cadence` or `default`), `tier`, `overdue_pct` and `pressure`, and one info line goes to the system log (logger `zen_drain_router`, "drain router requested ..."). Record only.

### `zen_flynn_health_resummarize`
Sends a `summary_request` for `zen_system` whenever `sensor.zen_flynn_health` changes state (not on its per-minute timestamp rewrite), debounced 30s. Ensures kata reflects Flynn recovery or degradation without waiting for the next scheduler cycle. Mode: `single`.

### `zen_cabinet_vi_autorepair`
Catches `cabinet_vi_degraded` events emitted by Inspect when a cabinet VolumeInfo is stored as a JSON string. Calls `zen_admintools_cabinetadmin mode=repair_volumeinfo`. Emits `cabinet_vi_repaired` on success, `cabinet_vi_repair_failed` on error. Mode: `queued, max: 5`.

---

## Caveats

- **`correlation_id` is mandatory.** Calls without it are rejected with `dojotool_dispatch_error` before touching the registry.
- **`zen_dojotools_notification_router` no longer exists.** Removed entirely in v5.3.0 — there was never a backing script behind it, only the dispatcher arm. A caller using the old tool name gets `unknown_tool` now. Use `zen_dojotools_postman` directly.
- **The dispatcher runs `mode: parallel, max: 20`.** Twenty concurrent dojotool calls can be in flight simultaneously. Each receives its own correlated return.
- **`zen_stack_firefly` and `zen_stack_battery` have direct dispatcher arms** in addition to being Lens Bus registry providers. `lens_bus_autoreg.md` states stack providers don't need a dispatcher arm (the registry is the routing mechanism) — these two have one anyway, likely predating or running alongside that pattern. Not a conflict in practice: the arm here is for direct `dojotool_call` invocation, the Lens Bus registry is for `stacks_by_anchor` consumer routing. Worth a look if you're touching either path.
