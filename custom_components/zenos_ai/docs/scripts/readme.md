# **ZenOS-AI Script Modules**

DojoTools and operational scripts that drive Friday's real-time automation, reasoning, telemetry, storage access, and system reflexes. Each module is fully documented in its own readme.

> **Response envelope (2026.10.0):** most tools here now return the standard OS envelope `{status, mode, tool, result, system_message, caller_token}` — domain fields live under `result`. See [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape) for the shape and the list of tools not yet converted.
>
> **Help standard (2026.10.0):** every agent-callable `zen_dojotools_*` tool answers `mode=help` with `{status: help, message: <string>}`. Tools whose native selector isn't named `mode` (`operator`, `action_type`, `action`, `tool`) accept `mode` as a uniform alias that takes precedence; the legacy field still works. `zen_dojotools_manifest mode=audit_help` checks every tool against this standard.
>
> **Versions:** each tool's own `tool_manifest` version is canonical — it is what `mode=help`, `audit_help`, and ToolMap report. Files carrying several scripts list a version per script; automations with no `tool_manifest` use their file header.

## Internal Tool Map

```mermaid
flowchart LR
  subgraph Authoring["Authoring and Configuration"]
    Assist["Assist / Friday"]
    Scribe["Scribe"]
    Dojo["Dojo Cabinet"]
  end

  subgraph Triggers["Triggers"]
    Scheduler["Scheduler"]
    Camera["Camera"]
  end

  subgraph Decisions["Context and Decisions"]
    Ninja["Ninja Summarizer"]
    Index["Index / HyperIndex"]
    Inspect["Inspect"]
  end

  subgraph Memory["Memory and Summarization"]
    FileCabinet["FileCabinet"]
    Kata["Kata Cabinet"]
    SuperSummary["SuperSummary"]
    Prompt["Live Prompt"]
  end

  subgraph Action["Action and Acknowledgement"]
    AlertManager["AlertManager"]
    Postman["Postman"]
    Human["Human response"]
  end

  Assist --> Scribe --> Dojo
  Dojo --> Ninja
  Scheduler --> Ninja
  Ninja --> Index --> Inspect --> FileCabinet
  Ninja --> FileCabinet --> Kata
  Kata --> SuperSummary --> FileCabinet
  SuperSummary --> Prompt --> Assist
  Camera --> AlertManager --> Postman --> Human
  AlertManager --> FileCabinet
  Postman --> FileCabinet
  Human --> Postman
```

Read this diagram left to right by zone: authoring fills Dojo, triggers start work, Index/Inspect/FileCabinet assemble context for decisions, Kata and SuperSummary compress memory, and action tools like Camera/AlertManager/Postman close the loop with people.

---

## 0. Zen DojoTools Scribe — v5.25.1
**File:** [`zen_dojotools_scribe_readme.md`](zen_dojotools_scribe_readme.md)

Guided authoring and lifecycle management for KF6 artifacts. Full lifecycle: `new_thought` → `patch` → `formalize_scroll` → `publish_kfc`. MCP-exposed — Friday can run the full authoring loop without operator intervention. `zen_dojotools_kungfu_writer` is retired; Scribe is the replacement.

---

## 1. Zen DojoTools AdminTools — per-script versions (see readme)
**File:** [`zen_dojotools_admintools_readme.md`](zen_dojotools_admintools_readme.md)

Ring-2 administrative tools: cabinet repair, template management, label reset, prompt loading, KFC factory deployment, and human-confirmed maint script passthrough. Not MCP-exposed — operator use only. v5.4.21: `cabinetadmin mode=expand_drawer` is retired; FileCabinet's `expand_drawer` makes expansions. v5.3.0: `repair_volumeinfo` self-heals the missing-header case; `prompt_loader mode=whitelist whitelist_type=fc` add path rejects bare `*`/empty-suffix `tool:` entries (KF5 mode-scoped whitelist guard).

---

## 2. Flynn — Stepgate Sentinel & Bootstrap Engine — v5.8.0

**2027.1.0 (5.8.0):** a cabinet that reads `unknown` with no contents raises one notice naming it and how to initialize it by hand. The init step never stamps an `unknown` or `unavailable` cabinet (the vault's first write excepted).
**File:** [`zen_flynn_readme.md`](zen_flynn_readme.md)

Boot guard, initializer, OOBE driver, and prompt fallback. Gates 0–4 drive the full bootstrap sequence. Prompt fallback routes to `prompt_system_flynn()` with zero cabinet dependencies when the system isn't ready. If the system isn't coming up clean, Flynn is why — and where to look first.

---

## 3. Zen DojoTools Profile Editor — v5.7.0 · Persona Editor v1.9.1
**File:** [`zen_dojotools_profile_readme.md`](zen_dojotools_profile_readme.md)

Interactive profile surface for ZenOS-AI identity profiles. Reads and writes AI persona, household, user, and family profile drawers; signs/restores AI essence; and manages AI KFC certifications. Expose to your conversation agent so Friday can configure household details conversationally.

---

## 4. Zen DojoTools Labels — v5.14.2
**File:** [`zen_dojotools_labels_readme.md`](zen_dojotools_labels_readme.md)

Core primitive for label CRUD and entity tagging. Backbone of the label index that powers HyperIndex, KFC components, and cabinet resolution. MCP-exposed — write operations are confirm-gated. All mutating actions emit `zen_event(kind: label_mutation)` and auto-rebuild the compact index. `mode` is now the primary selector (project-wide standardization) — `action_type` remains a deprecated backward-compatible alias.

---

## 5. Zen DojoTools Identity — v5.22.0
**File:** [`zen_dojotools_identity_readme.md`](zen_dojotools_identity_readme.md)

Identity resolver for household members and AI constructs. MCP-exposed. Resolves by label, person entity, cabinet entity, or GUID. Delegates to the same path the prompt uses. Writes the ACL v2 record FileCabinet enforces (`acl_migrate`, `acl_set`, `take_ownership`) and owns the live-ack chokepoint.

---

## 6. Zen DojoTools Scheduler — v5.9.5
**File:** [`zen_dojotools_scheduler_readme.md`](zen_dojotools_scheduler_readme.md)

Trigger orchestrator (the Abbot). Admits components by their Dojo drawer subscriptions and hands them to the `zen_abbot_launch` launcher; requests (`summary_request`, `supersummary_request`), maintenance forces (`summary_force`, `ninja_force`, `supersummary_force`), heartbeat drawer. The same file holds the Housekeeping and Safety Admit automations. Hardware triggers strip to `zen_dojotools_scheduler_custom.yaml`.

---

## 6b. Pipeline Trigger Pattern
**File:** [`zen_pipeline_trigger_pattern.md`](zen_pipeline_trigger_pattern.md)

Guide: fire a component summarizer run from a real-world trigger and act on the monk's output. Covers `zen_event → summary_request`, wait-and-read patterns, and direct MCP path.

---

## 7. Zen DojoTools Summarizers — Ninja v5.23.1 · SuperSummary v4.11.0
**File:** [`zen_dojotools_summarizers_readme.md`](zen_dojotools_summarizers_readme.md)

The KF6 action pipeline — Ninja Summarizer (per-component kata writer) and SuperSummary (whole-home synthesizer). Both MCP-exposed. Pipeline tier split: `direct` (keeper), `ambient` (Trapper Keeper pre-digest + breadcrumb), `system` (background). Trapper Keeper pre-digests ambient-tier katas into a navigation index. SuperSummary run governor (default 300 s gap); a component at its drift threshold asks for the rollup with `supersummary_request`. Context size guard (>200K abort, 28K max_context_tokens). Three kill switches — default off; enable only after pointing at a local inference model. Both act as the household's responsible agent (2026.11.0): seeds are modes the tool declares, and acts need the emit cert held with the Ninja emit stage.

---

## 8. Zen DojoTools Library
**File:** [`zen_dojotools_library_readme.md`](zen_dojotools_library_readme.md)

Knowledge broker and Lens Bus owner. `stack=` routing to registered providers (`paperless`, `radar`, `wiki`, `media`). Generic verbs: `get/find/list/configure/by_anchor`. `section=catalog item_type=book|game|…` unified works catalog backed by Grocy — browse/find/search/add/loan/return with library science (dedup, loan lifecycle, location tracking). Compounding capability tiers: Library alone (Lens Bus) → +Grocy (circulation desk) → +Media Manager (music evidence with playback_hint) → +Room Manager now_playing (room-context evidence). `section=stacks` reads and files scanned documents. `hash_md5` and `slugify` utility tools. `command_interpreter.jinja` removed in 2026.7.0.

---

## 9. Zen Home Mode — 2026.6.0 'Clue'
**File:** [`zen_home_mode_readme.md`](zen_home_mode_readme.md)

Eight-state home presence and time-of-day state machine. Presence-driven transitions, six configurable `input_datetime` anchors, quiet hours, work hours, vacation mode via label. Feeds the Scheduler and Postman sleep gate.

---

## 10. Zen DojoTools History — v5.16.1
**File:** [`zen_dojotools_history_readme.md`](zen_dojotools_history_readme.md)

Recorder statistics query engine. Time-bucketed historical data (5min/hour/day/week/month) for sensors with a valid state_class. Read-only — never modifies history.

---

## 11. Zen DojoTools Utilities — per-script versions (see readme)
**File:** [`zen_dojotools_utilities_readme.md`](zen_dojotools_utilities_readme.md)

General-purpose collection: `calculator`, `dice_roller`, `announce` (TTS by area label), `wait`, `volume_auditor`, `help` (system overview, help proxy, and a paged tool directory with one-line summaries). `notification_router` is deprecated — use `zen_dojotools_postman` instead.

---

## 11a. Zen DojoTools Climate — v2.6.0
**File:** [`zen_dojotools_climate_readme.md`](zen_dojotools_climate_readme.md)

GET+SET for `climate` and `fan` entities with topology context (open doors and windows, area sensors, HVAC bleed portals, natural vent advisory); setters need `zenos.actuation.climate_control`. Moved out of the Utilities bundle into its own file in 2026.12.0.

---

## 11b. Zen DojoTools Weather — v1.9.0
**File:** [`zen_dojotools_weather_readme.md`](zen_dojotools_weather_readme.md)

Weather now and the forecast with a locked schema (`schema_version` 1.0): the source is the entity labeled `main_weather`, else the first `weather.*`; `current`, `forecast` (averaged summary, high and low, flags for rain, snow, freeze, heat, wind and storm, named day parts) and a scored `summary` for the ambient-tier weather KFC. Read only; `zenos.weather.read` gates only the background seed.

---

## 12. Zen DojoTools Core (FileCabinet GC) — v4.7.2
**File:** [`zen_dojotools_core_readme.md`](zen_dojotools_core_readme.md)

FileCabinet garbage collector. Enforces drawer hide/delete/recycle lifecycle. `gc`, `recycle`, `hide`, `unhide`, `dry_run`. Protected drawers (`_prefix`, VolumeInfo, schema keys) are never touched.

---

## 13. Zen DojoTools SystemTools — v5.17.0
**File:** [`zen_dojotools_systemtools_readme.md`](zen_dojotools_systemtools_readme.md)

HA lifecycle management: config check, safe restart, update install/skip. Log viewer (five modes). Structured `zen_event` emission. `render_dojo` and `render_system` template render tools. `prompt_health` prompt integrity checker. `pipeline` summarizer pipeline status. Internal HA API wrapper (do NOT expose). Requires long-lived HA token in `secrets.yaml`. v5.2.0: `kfc_manifest` (KF5 self-registration, `zen_system` rollup component); `home_status`/`home_mode`, `quiet_hours`/`work_hours`, `scheduler_anchors`, `guest_mode`/`entertaining` — see [components/systemtools.md](../components/systemtools.md).

---

## 14. Zen DojoTools Office — Teams v1.4.0 · Mail v5.3.5
**File:** [`zen_dojotools_office_readme.md`](zen_dojotools_office_readme.md)

Microsoft 365 Teams (`zen_dojotools_teams`) and Mail (`zen_dojotools_mail`) via the MS365 integration. Sending (Teams `send`, Mail `create`) is cert-gated on `zenos.comms.pii_disclosure`; Teams presence `set` requires `zenos.comms.teams_control` as of 2026.10.0. Calendar and To Do moved to their own tools (27, 31).

---

## 15. Zen DojoTools Event Emitter — v1.1.0
**File:** [`zen_dojotools_event_emitter_readme.md`](zen_dojotools_event_emitter_readme.md)

Universal, contract-safe telemetry tool for emitting structured ZenOS-AI events onto the HA EventBus. Canonical event shape: `{timestamp, component, severity, kind, summary, metadata, kata, monk}`.

---

## 16. Zen DojoTools FileCabinet — v6.46.0
**File:** [`zen_dojotools_filecabinet_readme.md`](zen_dojotools_filecabinet_readme.md)

Authoritative, health-aware read/write controller for all Cabinet Volumes. Supports create/update/delete, cross-volume move/copy, label indexing, directory listings, JSON-safe parsing, concurrency protection, and health validation. CabCeption nested drawer trees via `/` path separator. VirtualDrawer (cross-cabinet redirect) and LiveDrawer (tool-call-on-read with warm/cold cache). **Tapestry** (`weave`/`weave_preview`/`weave_save`) — multi-cabinet drawer composer; definitions stored as labeled drawers; cycle detection; depth 3 unrolled. `move`/`copy` blocked on mounted drawers by default (`force_action=true` required to transfer mount config intact). `fleet` + `expansion_sitrep` modes. Mode-scoped `tool:mode` callout whitelist entries (KF5 self-registration support) alongside legacy plain/`tool:*` forms. Single exit per action, honest `write_unverified` answers, every write a stated merge or replace, an ACL gate that checks every hop of a mount chain (enforced on a fresh install; audit on an upgrade until the console switch, `prompt_loader mode=fc_acl_mode`), and expansions (`expand_drawer` / `collapse_drawer`) that move a root drawer and its tree to an expansion slot as a permanent redirect. If a drawer changed anywhere in ZenOS-AI, it happened through FileCabinet or the admin door.

---

## 17. Zen DojoTools Manifest — v6.44.0
**File:** [`zen_dojotools_manifest_readme.md`](zen_dojotools_manifest_readme.md)

System manifest broker. Entity namespace scanning (`zen_dojotools_*`, `zen_stack_*`, `zen_sutra_*`). Modes: `cabinets` (zero-persistence cabinet health scanner), `tools`, `identity`, `labels`, `automations`, `audit`, `audit_help`, `health`, `health_refresh`, `autotag`, `publish`, `mcp_sync`, `bootstrap_stacks`, `bootstrap_kfc`, `domains`, `all`. `bootstrap_stacks` auto-registers Lens Bus providers including `script.zen_dojotools_library`. `bootstrap_kfc` auto-registers KF6 self-declaring tools — see [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract). Domain routing table maps domains to authoritative scripts (now built dynamically from `label_entities('zen_domain_*')`, not hardcoded). UMP `tool_manifest` contract supported.

---

## 18. Zen DojoTools Index — v5.9.0
**File:** [`zen_dojotools_index_readme.md`](zen_dojotools_index_readme.md)

Entity-and-label correlation engine. Full topology seed chain per operand (`entities > label > device > integration > area > floor`), four set operators, ZQ-1 post-filter, pagination, and Inspect expansion. A device operand includes its child devices' entities (HA 2026.9+). Index Command now accepts compound/recursive dict DSL (`{operator, index_1, index_2}`) with automatic timeout scaling for nested round-trips. Camera entities return `{analysis, cached_at, cache_age_minutes, snapshot_path, found}` inline and in `domain_context.camera`. Friday's graph engine.

---

## 19. Zen DojoTools Inspect — v5.4.1
**File:** [`zen_dojotools_inspect_readme.md`](zen_dojotools_inspect_readme.md)

Deep-inspection tool for entities. Names in HA's parts (`entity_name`, `device_name`, `area_name`; `friendly_name` is legacy). Labels as `{slug: description}` dict, sanitized attributes, statistics eligibility, optional device forensics, and HA registry modes (`area_info`, `floor_info`, `device_info`, `area/floor/label/zone/person/device_list`, `integration_entities`).

---

## 20. Zen DojoTools Ectoplasm — v6.10.1
**File:** [`zen_dojotools_ectoplasm_readme.md`](zen_dojotools_ectoplasm_readme.md)

Spook/HA extended surface wrapper. Repairs, areas, floors, entity/device lifecycle, label assignment to areas and devices, integration config entries, orphan cleanup. All write actions confirm-gated. Requires Spook integration.

---

## 21. Zen DojoTools Camera — v5.8.0
**File:** [`zen_dojotools_camera_readme.md`](zen_dojotools_camera_readme.md)

Friday's visual surface. Wraps HA camera entities with LLM vision analysis, household-cabinet caching, and label-driven sweep. Modes: `look` (analyze + cache), `read` (cached result), `scan` (sweep all `security_camera`-labeled cameras), `info` (entity attributes + stored `_default_ctx` + cache status), `set_default_ctx` (store per-camera default context call), `help`. `camera_hint` resolves entity from free-text. `sendto` dispatches look results to `image.zen_image_<slot>` (dashboard snapshot) or `person.*` (postman with image).

---

## 22. Zen DojoTools Postman — v5.6.7
**File:** [`zen_dojotools_postman_readme.md`](zen_dojotools_postman_readme.md)

Unified household communications layer. Supersedes `zen_dojotools_notification_router` (script retired; the dispatcher's legacy-name compat arms for it were removed in 2026.7.1 — old callers now get a structured `unknown_tool` fault instead of referencing a nonexistent script). Resolves urgency + target against the authority stack (house ceiling → family floor → user preference) and dispatches to push/TTS/Teams. Supports image attachments, actionable response buttons with push-ack wait, phone TTS audio attachment, `kata_input` pipeline derivation, `breakthrough` gate bypass, full Android `notification_data` passthrough, and `open_dashboard` tap navigation. `zen_postman_response_router` automation bridges `mobile_app_notification_action` → `zen_event(kind: postman_response)` for ack correlation. `author_policy` seeds `postman_profile` drawers. Full `resolve` dry-run audit before sending. **`direct_dispatch`** (v5.1.0) — authority-stack bypass, straight to `notify.*`; requires `override: true` or the call is blocked and logged.

---

## 22b. Zen DojoTool Dispatcher — v5.6.13
**File:** [`zen_dojotools_dispatcher_readme.md`](zen_dojotools_dispatcher_readme.md)

Event-driven inter-tool communication layer — fires `zen_event(kind: dojotool_call)`, routes through a single registered `choose` arm per tool, fires correlated `dojotool_return`. Unregistered tools get a structured `unknown_tool` fault instead of a hard crash. Single-automation architecture since v5.2.0 (2026.6.0) — the old two-tier dispatcher/tool-router split and its `dojotool_route` event are gone. v5.3.0 (2026.7.1) removed the dead `zen_dojotools_notification_router` compat arm (no backing script existed) and added `zen_stack_battery`. The drain router (5.6, 2026.12.0) recovers stale components with a `summary_request`, staleness worked out from each component's own schedule.

---

## 23. Zen DojoTools Locks — v1.9.2
**File:** [`zen_dojotools_locks_readme.md`](zen_dojotools_locks_readme.md)

Room-targetable lock/unlock control for the `lock.*` domain — the gap `zen_dojotools_covers` already closed for `cover.*` had no lock equivalent. Reference implementation for `zen_target_resolve.jinja` (the first shared targeting core, #10308) and for the identity-gate pattern on actuation (stolen from the Portainer container-control codex). `mode=set` is fail-closed on the `zenos.actuation.lock_control` cert until granted; exterior unlock additionally requires a fresh live household-admin ack every call (per-target `cert_scope` override available). Audit-trail emission on real actuations. `mode=inspect` gives real Keymaster code-slot detail with PINs never surfaced. `mode=escalation_request`/`escalation_status` for time-boxed grants via the shared `request_live_ack` chokepoint. Lens Bus provider (`stacks_by_anchor`, `register`/`unregister`).

---

## 24. Zen DojoTools Display — v0.12.10 (2026.10.0 "Tron", beta; finishes in 2026.12.0)
**File:** [`zen_dojotools_display_readme.md`](zen_dojotools_display_readme.md)

Agent-composable casting of a Lovelace dashboard/view to any display in the house — Cast (`cast.show_lovelace_view`), Fire TV/Android TV (wake + ADB VIEW intent into Silk, `com.amazon.cloud9`), and LG webOS (wake + `webostv.command system.launcher/open`), auto-routed per target from `mode=discover`. Devices already running HA Companion route through `zen_dojotools_postman`'s `dashboard_path_override` instead — this tool exists for TVs/displays that can't run Companion at all. A brand-new tool this cycle; these three channels are what's supported for now, and we'd like to hear from anyone who wants another cast surface added. A YAML-mode dashboard for the shared display view is coming soon. DojoTools cadillac shape throughout: single entry/exit, `zen_target_resolve.jinja` resolver, `zen_os_1.jinja` envelope, a `zenos.actuation.display_control` cert gating `show`/`update`/`dismiss` (read modes stay open), Lens Bus registration (`register`/`unregister`/`stacks_by_anchor`). `show`/`update` carry content fields (`title`, `body_markdown`, `image_entity`, `alert_severity`/`alert_text`, `progress`, `view_type`) written to a per-entity household-cabinet session drawer plus one fixed `display_session_current` key — v1 deliberately assumes a single active display at a time (no concurrency handling), so ONE shared template sensor (`sensor.zen_display_surface_state`) and ONE shared Lovelace view (`room-state/display`) project that fixed key, rather than one sensor/view per display. `with_audio=true` delegates to `zen_dojotools_media_manager mode=prefs_apply` for the resolved room — never guesses a source, fails soft (`no_pref`/`no_room`) without blocking the cast. Image pipeline correlates `zen_dojotools_generate_image`'s `image_generated` event against the session's own `session_id` (via a `correlation_id` field on that tool) so a late/stale event for a superseded session is silently dropped. `zen_display_target` label designates which technically-capable entities the household actually offers as displays. An active-use guard on `mode=show` checks the target's live foreground app/source before dispatching, blocking a cast that would interrupt real in-progress media unless `override_active_use=true` is passed. `mode=expire_sessions` clears any idle session drawer, consolidated into `zen_dojotools_scheduler`'s existing `quarter_hour` trigger.

---

## 25. Zen AdminTools CertAdmin — v1.18.1
**File:** [`zen_admintools_certadmin_readme.md`](zen_admintools_certadmin_readme.md)

Admin-only cert issuance/revocation authority for AI persona (`ai_user`) cabinets. Not agent-reachable (`mcp_exposed: false`) — every call is a household-admin action, not something an agent invokes on itself. Grants name the pipeline stages they cover (`cert_stages`), and `zenos_agent_autonomous` covers the summarizer's background sends.

---

## 26. Zen AdminTools KungFu Loader — retired (2026.11)

Retired. Every KFC now self-registers through KF6's self-registering path (each tool's own `mode=kfc_manifest`, registered by `zen_dojotools_manifest mode=bootstrap_kfc` on reload and daily). Its last component, `camera_heartbeat`, moved to `zen_dojotools_camera`'s `kfc_manifest`. See the [KF6 pattern](zen_kf6_pattern_readme.md).

---

## 27. Zen DojoTools Calendar — v1.3.2
**File:** [`zen_dojotools_calendar_readme.md`](zen_dojotools_calendar_readme.md)

HA Calendar domain CRUD, split from `dojotools_office.yaml`. MCP-exposed — `create`/`update` are cert-gated (`zenos.comms.pii_disclosure`) and `delete` requires `zenos.comms.calendar_control` (level 2) as of 2026.10.0; read stays open.

---

## 28. Zen DojoTools Image Generator — v1.1.3
**File:** [`zen_dojotools_image_generator_readme.md`](zen_dojotools_image_generator_readme.md)

MCP-exposed image generation, dispatching `image_generated` correlated by an optional caller-supplied `correlation_id` so an async consumer (e.g. Display Surface) can match a late-arriving event back to the request that triggered it.

---

## 29. Zen DojoTools Provisioner — v1.3.3
**File:** [`zen_dojotools_provisioner_readme.md`](zen_dojotools_provisioner_readme.md)

MCP-exposed household-member/AI-identity provisioning — activates/releases a cabinet. `provision`/`deprovision`/`replace` are cert-gated (`zenos.system.cabinet_lifecycle_control`) as of the 2026.10.0 cert-gate rollout. `mode=help` returns the full field reference and gate order.

---

## 30. Zen DojoTools Query (ZQ-1) — v5.2.0
**File:** [`zen_dojotools_query_readme.md`](zen_dojotools_query_readme.md)

Deterministic entity selector for Home Assistant — the compiled-filter query engine underneath Index/Inspect's targeting. Matches names by display name, entity name or device name.

---

## 31. Zen DojoTools ToDo — v5.8.0
**File:** [`zen_dojotools_todo_readme.md`](zen_dojotools_todo_readme.md)

MCP-exposed HA to-do list CRUD. `create`/`update` are cert-gated (`zenos.comms.pii_disclosure`) and `delete` requires `zenos.comms.todo_control` (level 2) as of 2026.10.0; read stays open.

---

## 32. Zen AdminTools Cabinet Writer — v1.8.2
**File:** [`zen_admintools_cabinet_writer_readme.md`](zen_admintools_cabinet_writer_readme.md)

The admin door: the one writer for structural, system and vault cabinet writes that FileCabinet refuses by design. Not MCP-exposed. Every write names its caller, is logged, and is verified on the cabinet before it answers. `merge` writes only the changed keys; the door is system access: agent and console writes are checked and recorded, not enforced.

---

## 33. Zen AdminTools Identity Writer — v1.2.2
**File:** [`zen_admintools_identity_writer_readme.md`](zen_admintools_identity_writer_readme.md)

Flynn's own admin door for the identity wiring the Sentinel does at boot, before any user or agent exists. Admin plane: never exposed to agents, and its only caller is the Flynn Sentinel.

---

## 34. Zen DojoTools Oracle — v1.1.0 (2026.12.0, prototype, off by default)
**File:** [`zen_dojotools_oracle_readme.md`](zen_dojotools_oracle_readme.md)

The decision service (KF6.5). A host component's declared template asks a small, typed question through Home Assistant's `ai_task.evaluate` (`noul`, `choice`, `score`) and gets a typed decision back, for example whether a fresh summary is warranted. It judges and never acts. `ask` takes the agent's own questions, advisory only. Gated by the operator's `input_boolean.zen_decision_enabled`, `zenos.decision.use` and `zenos.decision.component.<host>`. Seven hosts (Room Manager, Weather, SpaMaster, Service Desk, Taskmaster, Plant water and electrical); a template names its own outcomes, and `subject=` asks about one item.

---

## 35. Zen DojoTools Act Emitter — v1.0.2 (2026.12.0, internal)
**File:** [`zen_dojotools_act_emitter_readme.md`](zen_dojotools_act_emitter_readme.md)

The one place a background act is gated and sent: the Ninja's act rail as its own script (`zen_sutra_act`, not MCP-exposed). Kill switch, the tool's declared emit cert at stage `e`, the declared act and arguments, and a preview mode for decision-picked acts.

---

# Summary

If Friday performs an action, reads something, correlates entities, inspects a device, updates a drawer, or leaves a breadcrumb — it came from here.

---

## 36. Zen DojoTools Telephony (House Phone) — v1.3.11 (2027.1.0)
**File:** [`zen_dojotools_telephony_readme.md`](zen_dojotools_telephony_readme.md)

Finds the house phone, reports its state, calls approved destinations, answers, and speaks. It does nothing until a line is set up with `mode=setup`, and inbound is off by default. Separate certs for reading call history, calling and answering. Needs the SIP integration.
