# Zen DojoTools Manifest — v6.45.0 (ZenOS-AI 2027.1.0)

> **2027.1.0 (6.45.0):** a tool that declares its act stage as `a` or `act` is read the same as `e`.

> **2027.1.0 (6.44.0):** a full `cert_audit` reads the saved cert index back and answers `index_saved` and `index_error`. A failed save is logged as an error.

> **2026.12.0 (6.25.0 to 6.29.0): certificate bundles.** `cert_audit` derives `zenos_agent_basic`, `zenos_agent_steward` and `zenos_agent_advanced` from one approved per-member policy (`bundle_policy` in `zen_identity.jinja`) instead of from bundle tags, and `zenos_agent_onboarding` is Basic plus Steward. The parity bundle is retired: `cert_audit` and the saved index return `seed_requirements` (the certs the enabled summaries, acts and model spend need, a computed list nothing grants) and `seed_components` (summary to cert and level), and the asks go through the stock bundles. The answer also names the standard bundles (`bundles_standard`, never the household's custom ones). The saved cert index keeps each cert's allowed stages (`cert_st`), declared maximum level (`cert_max`), the catalog entry of certs declared by Persona Editor and CertAdmin (`catalog_excluded`) and each bundle's member list (`bundle_members`), so readiness, maintenance and delegated bundle edits work from the index without a full scan.

> **2026.12.0 (6.24.0):** each `component_certs` row now carries two separate answers beside the existing `status` and `counts`, which are unchanged. `authority` says what the certs allow: `ok`, `blocks_run` (a stage s cert is missing), `blocks_act` (a stage e cert is missing, so the act is refused) or `audit_gap` (a cert missing only for the audit), with the missing certs. `operational` says what the component is doing: its `state` (`ok`, `off`, `cache`, `never_fires`, `act_broken`), whether it is enabled, its role, whether its triggers are `registered`, `partly_unregistered`, `unregistered` or `registry_unknown`, how its seed is declared (`declared`, `legacy_index` or `none`), and its freshness (`observed` with the age of its last run in minutes, or `unknown`). A component that is off no longer hides a missing cert, and a cert gap no longer hides that a component is off. Nothing is written.

> **2026.12.0 (6.23.0):** the modes and flags that write now check who is calling. `publish`, `bootstrap_stacks`, `bootstrap_kfc`, `health_refresh` and `autotag`, and `repair` with `confirm`, `label_audit` with `auto_create` and `confirm`, and `all` with `force_refresh`, run without a check only when no user started the call (boot, the daily and reload automations, Flynn). A call a user started needs the existing `zenos.system.cabinet_admin` cert (level 1); there is no new cert, and a refused write has changed nothing. Every read stays open: the listings, the audits, `cert_audit`'s derived catalog (a cache), `act_directory`, `display_templates`, `component_certs`, `toolmap`, `mcp_sync` and the help modes.

> **2026.12.0 (6.21.0 to 6.22.1):** new read mode `display_templates` lists the household Display templates that registered KFC providers declare (id, owner, audience, scope, the fields each needs), without binding or writing. `host=` is an exact KFC component key, `display_template=` narrows one host to one template, and `offset=next_offset` continues a long list.

> **2026.12.0 (6.20.6):** `cert_audit`'s derived `zenos_agent_parity` bundle (retired in 6.29.0) now includes the three model-spend certs. The stock bundle `zenos_agent_background` is tagged on the certs themselves, so `cert_audit` needs no change for it.

> **2026.12.0 (6.20.5):** `bootstrap_kfc` creates the `zen_kfc_provider` label when it doesn't exist, with no cert. A reset or a new install has none, and `bootstrap_kfc` only tagged providers when the label was already there, so it tagged nothing and answered `label_missing`.

> **2026.12.0 (6.20.1 to 6.20.4):** `bootstrap_kfc` stores a component's `disposition_policy` (see [the Dispatcher](zen_dojotools_dispatcher_readme.md#disposition-policy)). `act_directory` no longer over-advertises: a shared implementation label (`dojotools`, `zen_kfc_provider`, `tools`, `zen`) never makes an act apply, and an area or device anchor matches no act.

> **2026.12.0 (6.20.0):** new read mode `act_directory` lists the acts the house can be asked to take, and a full `cert_audit` now also saves which tools declare an act. See [`act_directory`](#act_directory).

> **2026.12.0 (6.19.2):** `structure` counts the lens providers it returns; an unreadable registry gives no count and status `partial`.

> **2026.12.0 (6.19.0, 6.19.1):** `cert_audit` takes `scan_tools=` to read only the named tools, and a full audit saves which tools declare each cert and bundle. `bootstrap_kfc` keeps a component's declared `staleness_minutes` on its mounted drawer.

> **2026.12.0 (6.18.1):** `bootstrap_kfc` scans only provider scripts that exist. A removed provider's orphaned registry entry kept its label, and the call to it ended the bootstrap.

> **2026.11.1 (6.17.0, 6.18.0):** `cert_audit` derives the `zenos_agent_onboarding` bundle (basic, steward and parity), the one common set Flynn's OOBE asks for first. `bootstrap_kfc` compares a tool's declared seed with the stored mount's and rewrites the mount when it changed, so a corrected seed reaches an existing install.

> **2026.11.0 (6.10.0 to 6.16.0):** `mode=component_certs` shows every Dojo component, on or off, with each cert its run needs and a status: `off`, `cache` (a `role: cache` slot, 6.16.0), `refused`, `never_fires`, `act_broken`, `act_blocked`, `missing_audit` or `ready`. `cert_audit` builds `zenos_agent_parity` (the read certs enabled summaries need, plus emit certs still carried by the act bridge) and returns `parity_components`. `bootstrap_kfc` stores each mount's `suggested_act_event` and `chain_to` and rewrites on a change, keeping the drawer's own `meta.enabled`. `mcp_sync` answers `critical` (`forbidden_exposed`) when an admin tool is in the agent's tool list. See [the KF6 spec](../kung_fu/building_a_kfc.md#kf6-acts-chains-read-certs-and-triggers-2026110).
**File:** `zen_dojotools_manifest_readme.md`
**Type:** Technical Documentation

---

> **Response envelope (2026.10.0):** `zen_dojotools_manifest` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only; `cert_audit` stays open, because a cert approval prompt reads its descriptions. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

The **Zen DojoTools Manifest** is the ZenOS-AI system manifest broker. As of v6.0.0 it is no longer a cabinet-only scanner — it is the single introspection lens for the entire system: cabinets, tools, identity, labels, automations, and topology.

The broker is **pure read-and-aggregate**. It calls authoritative subsystem scripts and assembles their results. It does not make repairs, rewrite data, or mutate any target system. Mode `cabinets` retains the zero-persistence, read-only cabinet scanner behavior from v5.x. All other modes follow the same discipline.

The crew — Friday, Veronica, Kronk, the High Priestess — rely on this broker as their ground truth for the system's internal geography.

---

## Discovery Model

v6.0.0 replaced the old label-registry approach with **entity namespace scanning**.

Tools are discovered by scanning Home Assistant entity namespaces:

| Namespace prefix | Tier |
|---|---|
| `script.zen_dojotools_*` | dojotools |
| `script.zen_admintools_*` | admintools |
| `script.zen_stack_*` | stacks |
| `script.zen_sutra_*` | sutra |

The domain+prefix combination is canonical. There is no static list maintained anywhere. Any script that appears in these namespaces and is in a callable state (`on` or `off`) is treated as a live tool. Scripts in any other state are tracked as unavailable.

The `tier` field on inputs to modes like `tools`, `audit`, and `autotag` can filter results to a single namespace.

---

## Modes

The `mode` field routes the broker to the appropriate subsystem. Default is `cabinets`.

| Mode | What it does |
|---|---|
| `cabinets` | Cabinet volume scanner — full structural and health snapshot of every AI_Cabinet volume. Default behavior, preserved verbatim from v5.x. |
| `identity` | Household, agent, and persona roster. Calls `zen_dojotools_identity` with `build_identity_manifest`. |
| `labels` | Full label index. Calls `zen_dojotools_labels`. |
| `tools` | Discovers all `zen_*` scripts by namespace scan. Optional `name` field for single-tool lookup; optional `tier` field to filter by namespace. |
| `automations` | Roster of all `automation.zen_*` entities including state and last-triggered timestamps. |
| `structure` | Lens registry topology. |
| `audit` | Gap analysis: unlabeled, broken, and ghost tools. Optionally filtered by `tier`. Scans the full tool roster — `dojotools` + `admintools` + `stacks` + `sutra` (admintools re-included 2026-08-18, see below). |
| `health` | Aggregate health roll-up across subsystems. |
| `autotag` | Tags each discovered tool with its tier label, then reads the labels back: only a tool whose labels actually landed is listed in `tagged`. Any other goes in `failed` as `{entity_id, labels_missing, labels_undefined, error}` (`labels_undefined` names a label that does not exist in HA), and `status` is `partial`. Tools already correct are listed in `already_correct`. `tier=` limits the run to one tier (`sutra` and `sutras` both work); before 6.8.1 it tagged every tier whatever `tier=` said. |
| `publish` | Writes three mini-manifests to the household cabinet: `zen_tool_manifest`, `zen_label_manifest`, `zen_automation_manifest`. Also writes the domain routing table — built dynamically from `label_entities('zen_domain_*')`, no hardcoded domain:entity_id list. Also writes the semantic `roots` (who, what, when, where, why, how, knowledge): the first candidate tool that exists wins for each question word, and the boot prompt renders them as one line. Publish runs on the events a reload itself fires (`service_registered` for scripts, `automation_reloaded`), writes only when content changed, and never listens to events its own actions emit. |
| `mcp_sync` | Reconciles MCP-visible tools against the known tool roster. Requires `mcp_tool_list` (JSON array of entity_ids the agent can see). |
| `bootstrap_stacks` | Auto-registers Lens Bus stack providers. Scans all `zen_stack_*` and `zen_sutra_*` scripts **plus** `script.zen_dojotools_library` (which has no `zen_stack_*` wrapper but is a Lens Bus owner). Calls `tool_manifest` on each, registers any that declare `register_mode` and are not already in `lens_registry`. Idempotent — safe to run repeatedly. See [Lens Bus Auto-Registration](../plugins/lens_bus_autoreg.md). |
| `bootstrap_kfc` | Auto-registers KFC self-declaring tools. Calls `kfc_manifest` on each provider, writes live drawer mounts into the dojo cabinet, including each component's declared `pipeline_tier` (default `keeper`). A changed tier, or a changed `meta.requires` (6.9.0), triggers a rewrite; only `requires` is compared in `meta`, so a component disabled through Scribe stays disabled. Finds providers by the `zen_kfc_provider` label or by a `tool_manifest` that declares `kfc_manifest` (via Toolscan), tags any that lack the label, and registers the union; the result reports `labeled_now` and `label_missing`. Fires on `homeassistant_start` + daily `00:01`. See [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract). |
| `health_refresh` | Runs a full per-tool compliance scan and caches the result to the `_health_report` cabinet drawer. `mode=health` reads this cache first, falling back to a live check only if the cache is absent. |
| `domains` | Live tool/domain/peers graph — which tool owns which domain and what else shares that domain. |
| `toolmap` | The declared dependency graph of the tools: one node per tool with a rollup (`green`, `degraded`, `self_contained` or `unknown`) and one edge per declared dependency. Read. See [`mode=toolmap`](#modetoolmap--the-dependency-map). |
| `resolve` | Whether tools can be used: `target=` a tool name, or several. Read. See [`mode=resolve`](#moderesolve--one-tool-one-answer) |
| `stacks_by_anchor` | The ToolMap lens (provider `toolmap`). Read. See [The ToolMap lens](#the-toolmap-lens). |
| `audit_help` | Scans every discovered `zen_*` tool against the help standard (reference: `dojotools_locks.yaml`). Compliant requires **both** `mode=help` returning `{status: help, message: <non-empty string>}` (envelope-aware — unwraps `.result`; `zen_dojotools_index`'s composite help is a documented passthru exception) **and** `mode=tool_manifest` returning a complete manifest (`tool`, `version`, `display_name`, `required_labels`, `health`). `gap_detail` reports `[tool, help_ok, manifest_ok]` so you can see which half failed. Internal-only `zen_sutra_*`/`zen_stack_*`/`zen_codex_*` tools aren't agent-callable (each is fronted by a compliant `zen_dojotools_*` host), so they're skipped without live calls and reported under `exempt`/`exempt_tools`, never `gap`/`gap_tools` — a fully compliant page reports `gap: 0`. Paged via `page`/`page_size`. |
| `label_audit` | Read-only gap scan: calls `tool_manifest` on every discovered `zen_*` tool, aggregates `missing_required_labels`/`missing_optional_labels` (`include_optional` default `true`). Reports gaps, creates nothing. Scans the full tool roster including `admintools` (see below). |
| `cert_audit` (`my_certs` included) | Same fan-out shape as `label_audit`, for KFC certifications instead of labels — calls `tool_manifest` on every discovered tool (full roster including `admintools`) and aggregates whatever each one self-declares in its own `certs_required` field into `catalog: {cert_name: {declared_by: [tools], display_name, description, detail, max_level, gates, live_ack_required_for, grant_via}}`. `description` is the short plain line the approval prompt shows; `detail` is the long form. A short-form entry (`{cert, level, modes}`) is filled in with its gates, description and `max_level`. `exclude=` adds tools to skip, which certadmin uses so a grant doesn't recurse. This is the live replacement for a hand-maintained cert catalog file — `zen_dojotools_persona_editor`'s `cert_grant`/`cert_revoke` read this to validate a cert name isn't a flat typo before the real gate (a live household-admin ack) fires. Catalog membership is a spell-check, never the security boundary — a tool can self-declare whatever it wants here; what actually validates the claim is the live ack, unchanged. `status: issues_found` plus a populated `conflicts` array is the one real authoring bug this catches without an external file to typo-check against: the same cert name declared by two or more tools with a mismatched `max_level`. A tool declaring `certs_required` needs no separate registration step anywhere else — calculated fresh on every call, nothing to keep in sync. `my_certs` cross-references the catalog against `target=`'s actual holdings — held/level/scope per cert — read through `zen_admintools_certadmin mode=cert_list`, the same path `persona_editor` uses. `target=` optional, defaults to the default AI user. One call now answers both "what cert types exist" (`catalog`) and "what do I hold" (`my_certs`); `my_certs_note` is populated if the certadmin read fails, and the response still returns `catalog` alone in that case. |
| `act_directory` | (6.20.0) The acts the house can be asked to take, read live from each owner tool. See [`act_directory`](#act_directory). Read, no cert. |
| `display_templates` | (6.21.0) The household Display templates registered KFC providers declare: id, owner, audience, scope, required and optional fields. `host=`, `display_template=`, `limit=` (page size, 1 to 50, default and maximum 50), `offset=` (continue with `next_offset`). Read, no cert, no binding. |
| `repair` | Confirm-gated remediation — wraps `label_audit`'s scan, creates missing labels and syncs KFC-bound label description/icon/color. Scans the full tool roster including `admintools`. See [`mode=repair`](#moderepair--label-remediation) below. |
| `all` | Full system manifest. Calls subsystems directly and aggregates. If `force_refresh: true`, runs `publish` first to refresh cached drawers. |
| `tool_manifest` | Self-description. See below. |
| `help` (2026-08-18) | Full per-mode reference, including field requirements and `cert_audit`'s `my_certs` shape. The top-level tool `description` was trimmed from 2735 to 657 characters and now points callers at `mode=help` instead of carrying the full per-mode prose inline. See [`mode=help`](#modehelp--full-reference) below. |

### Mode fields

| Field | Relevant modes | Description |
|---|---|---|
| `mode` | all | Broker operation. Default: `cabinets`. |
| `show_hidden` | `cabinets` | Include hidden/system volumes. |
| `show_stacks` | `cabinets` | Include `online_unmounted` (stacks) cabinets. Default false. |
| `extended` | `cabinets`, `all` | Return full metadata (cabinets) or extended manifests (all). |
| `name` | `tools`, `label_audit`, `cert_audit` | Filter to a single tool (`tools`) or substring-filter the scan target list (`label_audit`, `cert_audit`). |
| `target` | `cert_audit` | Whose cert holdings to report in `my_certs`. Omit for the default AI user. |
| `tier` | `tools`, `audit`, `autotag` | Filter by namespace tier: `dojotools`, `admintools`, `stacks`, `sutra`. |
| `force_refresh` | `all` | Bypass cached drawer reads, force live subsystem calls. |
| `mcp_tool_list` | `mcp_sync` | JSON array of entity_ids visible to the calling agent via MCP. |
| `confirm` | `repair` | Must be `true` to actually create/sync labels. Omit or `false` for a dry-run preview (`would_*` fields). |
| `include_optional` | `label_audit`, `repair` | Default `true` — include optional (not just required) label gaps. `false` scans/repairs required labels only. |
| `force` | `repair` | Rewrite every existing KFC label's description/icon/color this run. Requires `force_ack`. |
| `force_labels` | `repair` | Rewrite only the named KFC label(s). Requires `force_ack`. |
| `force_ack` | `repair` | Must be the exact literal string `yes I meant to do that` for `force`/`force_labels` to take effect — anything else silently downgrades to the safe skip-existing default. |
| `caller_token` | all | Governance stub — echoed in response. |


### act_directory

`mode=act_directory` (6.20.0) answers "what can the house be asked to do on its own?" It reads each owner tool's `tool_manifest` `act {mode, args}` and its emit cert (stage `e`), and returns one list. Each entry has the act's id, its owner, a description, each argument (type, `required`, `set_by`, and the options the owner reports now, at most 50), the emit cert, whether the household agent holds it, whether the master switch (`input_boolean.zen_action_emission_enabled`) is on, the owner's readiness and a revision.

- An act applies through its exact tool owner or an owner label that isn't generic. A shared implementation label (`dojotools`, `zen_kfc_provider`, `tools`, `zen`) never counts, and an area or device anchor matches no act, because where a tool sits isn't what an act is for.
- `name=` narrows it to one tool. `anchor_type=tool|label|entity|device|area_id` with `anchor_ids=` (comma separated or a JSON list, at most 20) narrows it to the owners that apply.
- Which tools declare an act comes from the index a full `cert_audit` saves (key `acts`), so run a full audit after installing a tool that declares one. [Inspect](zen_dojotools_inspect_readme.md) shows the same index as `domain_context.act_options`.
- **Discovery only.** No model call, no provider call, no write and no grant request. An owner that isn't exposed to the agent is neither listed nor counted. Listing an act is not permission to take it: the [act emitter](zen_dojotools_act_emitter_readme.md) still decides at emission.

---

## Domain Routing Table

`mode=publish` writes a domain routing table to the household cabinet under `zen_tool_manifest`. This table is the system's authoritative answer to "which tool owns which domain."

It is defined statically in the broker and written out on every `publish` run. Agents that need to route a user request to the right tool should read this table rather than guessing from tool names.

| Domain | Script |
|---|---|
| `rooms` | `script.zen_dojotools_room_manager` |
| `food` | `script.zen_dojotools_kitchen` |
| `knowledge` | `script.zen_dojotools_filecabinet` |
| `calendar` | `script.zen_dojotools_calendar` |
| `identity` | `script.zen_dojotools_identity` |
| `lights` | `script.zen_dojotools_lights` |
| `climate` | `script.zen_dojotools_climate` |
| `covers` | `script.zen_dojotools_covers` |
| `todos` | `script.zen_dojotools_todo` |
| `announce` | `script.zen_dojotools_announce` |
| `security` | `script.zen_dojotools_security_manager` |
| `media` | `script.zen_dojotools_media_manager` |
| `contacts` | `script.zen_dojotools_rolodex` |
| `tickets` | `script.zen_dojotools_servicedesk` |
| `inventory` | `script.zen_dojotools_inventory` |
| `wiki` | `script.zen_dojotools_filecabinet` |
| `finance` | `script.zen_dojotools_finance` |
| `system` | `script.zen_dojotools_manifest` |

Design note: room-oriented queries prefer `room_manager` over raw entity state queries.

---

## admintools Tier Re-Inclusion (2026-08-18)

The scan-target builders for `mode=audit`, `label_audit`, `cert_audit`, and `repair` had silently excluded the entire `admintools` tier since 2026-07-29. That exclusion was a workaround, not a design decision: `zen_admintools_kitchen_sync` had no `mode=tool_manifest` branch and unconditionally evaluated `{{ limit | int }}` before any mode check — the `limit` field's default is UI-only and is never injected on a raw service call, so any bare `tool_manifest` scan against it threw `'limit' is undefined`. `zen_admintools_kungfu_loader` had a related gap: it silently normalized an unrecognized `tool_manifest` mode to `status` and ran a real filecabinet read instead of erroring.

Both are fixed — `kitchen_sync`, `kungfu_loader`, and `reset_labels` all now have proper `mode=tool_manifest` branches — and all four scan-target builders once again include `admintools`. `tools`/`audit`/`cert_audit`/`label_audit`/`repair` modes now scan the full tool roster (`dojotools` + `admintools` + `stacks` + `sutra`) for the first time since the 2026-07-29 workaround landed.

This is a different thing from `mode=health_refresh`'s scan target, which **deliberately** excludes `admintools` as a security perimeter — that exclusion is untouched by this change.

---

## `mode=help` — Full Reference

The tool's top-level `description` field used to carry the entire per-mode reference inline, which pushed it past the 2048-character soft limit and buried the actual UMP contract detail (per-mode field requirements, the `my_certs` shape, etc.) in prose. `description` is now 657 characters and points callers at `mode=help` for the full reference instead.

`mode=help` is an early exit — same shape as `mode=tool_manifest` — before any mode normalization or cabinet resolution, with no side effects. It returns a `summary` plus a `modes` mapping of every mode name to a one-line description (including `cert_audit`'s `my_certs` behavior), and echoes `caller_token`.

---

## `mode=repair` — Label Remediation

Deliberately named `repair`, not `repair_labels` — labels are the only fixable [`zen_health_report` `known_issues`](zen_dojotools_systemtools_readme.md) category today, not the only one planned. As more categories become automatable, they dispatch from this same mode by category — callers and Spook's own install-hint text keep pointing at `mode=repair` without ever needing to change.

Today: a confirm-gated wrapper around `label_audit`'s scan+create logic, plus KFC-bound label description/icon/color sync. This is the entry point Spook's `unknown_label` repair issues point callers at — Spook self-clears those specific issues on its own next scan once the underlying label exists; this mode never touches the Issue Registry directly.

```yaml
zen_dojotools_manifest:
  mode: repair
  confirm: true          # omit or false = dry-run preview only
  include_optional: true # default true — false scans required-labels only
```

### Missing-label creation

Scans every discovered `zen_*` tool's `missing_required_labels`/`missing_optional_labels` (from `tool_manifest`'s always-computed fields — see [`zenos_manifest.jinja`](../custom_templates/zenos_manifest_jinja.md)) and creates whatever's missing via `zen_dojotools_labels`. New labels that happen to be KFC-bound (see below) get their description/icon/color baked into the same atomic create call — never created blank then patched.

### KFC label description/icon/color sync

A label is "load-bearing" for a KFC component when that component's own `kfc_manifest` entry declares `label: <name>`. That component's `component_summary` is the authoritative description for the label.

**Existing** KFC labels are **skipped by default** — no content-diff check, just "already exists → don't touch it." This is deliberate: HA has no native `update_label` service (only `create_label`/`rename_label`/`remove_label`), so "update" is actually implemented as **delete → create → re-tag every entity that carried it**. Entity associations are restored from a pre-capture, but **AREA and DEVICE associations are not** (`label_entities()` only sees entities) — permanently gone if the delete/recreate cycle runs on a label anything besides an entity was ever tagged with. That risk isn't worth paying on every routine repair run for a label that hasn't actually changed.

Two explicit overrides, both requiring `force_ack` to be the **exact literal string** `yes I meant to do that` — anything else silently downgrades the request to the safe skip-existing default, surfaced as `force_blocked: true` in the response, never a silent no-op:

| Field | Effect |
|-------|--------|
| `force=true` | Shotgun — rewrites every existing KFC label this run. |
| `force_labels=["autovac", ...]` | Scalpel — rewrites only the named label(s), everything else still skipped. |

A successful force-rewrite returns a `warning` field spelling out exactly what needs manual reapplication (any area/device association on that label).

### Response fields

| Field | Description |
|-------|--------------|
| `status` | `repaired` \| `issues_found` \| `clean` (dry-run: `issues_found` \| `clean`) |
| `tools_with_gaps` / `tools_with_optional_gaps` | Per-tool missing-label detail |
| `created_labels` | All labels created this run (plain + KFC) |
| `kfc_labels_created_with_description` | New KFC labels, created with description/icon/color in one call |
| `kfc_label_descriptions_synced` | Existing KFC labels actually rewritten this run (force path only) |
| `kfc_labels_skipped_existing` | Existing KFC labels left alone |
| `would_create` / `would_sync_kfc_label_descriptions` / `would_skip_existing_kfc_labels` | Dry-run equivalents |
| `force` / `force_labels` / `force_blocked` | Echo of what was requested and whether it was honored |
| `warning` | Populated on a force-rewrite or a blocked force request — see above |
| `errors` | Per-tool `tool_manifest` call failures, if any |

### Automatic firing

`zen_manifest_repair_labels` automation runs `mode=repair confirm=true` on HA startup and daily at `00:00:15` — staged to fire before `bootstrap_stacks`/`bootstrap_kfc` (`00:00:30`/`00:01:00`), since those depend on tools already carrying their declared labels. `confirm=true` is safe here specifically because label creation is scoped, additive-only, and non-destructive — unlike `reload_all`/`restart`, this does not require live operator approval. Idempotent — a clean system is a fast no-op (one `tool_manifest` scan per tool, no writes).

---

## `mode=tool_manifest` — Self-Description

When called with `mode=tool_manifest`, the broker returns its own structured self-description and exits immediately without running any subsystem. This is the UMP (Unified Manifest Protocol) contract: every tool that supports `tool_manifest` describes itself in a standard shape.

The self-description is produced by `MF.tool_manifest()` from `zenos_ai/zenos_manifest.jinja`:

```yaml
tool: zen_dojotools_manifest
display_name: System Manifest Broker
tier: dojotools
version: 6.4.13
health:
  configured: true
  status: ok
  notes: []
required_labels: [dojotools]
optional_labels: [manifest, audit]
consumes: []
returns: [system_manifest]
icon: mdi:sitemap
color: blue
```

Response variable: `result` (containing `system_manifest`).

---

## `mode=resolve` — one tool, one answer

`mode=resolve target=<tool>` reads that tool's manifest, then the manifests of what it declares, and answers:

| Field | Meaning |
| --- | --- |
| `state` | `ready`, `absent`, `disabled`, `excluded`, `unconfigured`, `unhealthy` or `unknown` |
| `usable` | true only for `ready` |
| `reason_code` | `dependency_unavailable`, `dependency_disabled` or `dependency_not_configured`, else empty |
| `health`, `next_step` | the tool's own health block, and what to do |
| `dependencies` | each declared tool: `required`, `present`, `state` (the same verdicts as the tool's own), `via`, and `handler_on` for an event link |

Several tools (`target=a,b,c`) answer `tools[]`, ten a page, with `total` and `next_offset`; pass `offset=` for the next page. Each manifest is read once however many tools declare it. Certificates are checked one tool at a time.

With `check_certs=true` the answer adds `certs`: for each certificate the tool declares (8 a page: `certs_total`, `certs_next_offset`, then `offset=`; `certs_held` reads `partial_page` while a page is not all of them), whether you hold it, your level, the highest level, and what it gates. Without it, or when the tool declares none, `permission_checked` is false. 
`operation=<mode>` narrows the check to the certs the tool declares for that mode, at the declared level, and adds `certs_held`: `all`, `some`, `none` or `not_declared`. With `none` the state is `denied`. `some` stays `ready`, because a mode may need both certs, either one, or one only in some cases. `not_declared` means the tool lists no cert for that mode, which does not mean it has no gate.


`entity_id=` with `operation=` answers `out_of_scope` when a cert you hold excludes that entity. `operation_listed` says whether the tool's manifest names that mode; `false` can also mean the tool names its modes another way, so it does not change the state.

The tool's own gate still decides each call, so neither `ready` nor `unknown` is permission. Do not resolve a tool that is itself running the call: Home Assistant refuses a script that calls back into itself.

## `mode=toolmap` — the dependency map

With no `target=`, the answer is a short digest: counts, degraded tools with reasons, broken edges, the tools whose health is unknown, and what to read next. The lists show 20 at a time (`limit=` up to 50); each has its total, and `next_offset` with `offset=` reads the rest. `full=true` returns the whole graph. A `target=` scan returns the graph for that scope.

A dependency declared with `via: event` runs over the event bus. Its edge also names the `event` and `handler`, and reads `handler_off` or `handler_missing` when that automation is not there to do the work.

`mode=toolmap` draws the map of which tool calls which. A tool that calls other tools lists them in its `tool_manifest` (`dependencies`, each with the tool, a `required` flag and a `uses` sentence saying what the call is for and, in most lists, what the caller loses without it). A tool with no list has not declared one; that is not proof it calls nothing. The map reads those lists and sets each edge against the health the same scan collected. It is a read and one scan: the scanner asks each tool in scope for its `tool_manifest` once, and the map adds no calls of its own.

What it shows is declared, not observed: a coupling nobody declared is not shown, and the `zen_root_*` REST wrappers have no `tool_manifest`, so they are not nodes and carry no edges.

The scan covers the scripts named `zen_dojotools_*`, `zen_admintools_*`, `zen_stack_*`, `zen_sutra_*` and `zen_codex_*`. The Manifest itself is left out of the scan (a script cannot call itself), so an edge to it reads `excluded` and never degrades a caller.

| Field | Meaning |
|---|---|
| `target` | The tool to scope the scan to. Omit it, or pass `full=true`, for the whole system. |
| `depth` | Hops to follow through the declared dependencies, 0 to 10. Default 1, the tool and its direct dependencies. 0 scans only the tool: it lists the tool's declared edges, but every dependency reads `missing`. |

| `direction` | With `target=`: `downstream` (default, what it depends on), `upstream` (what depends on it) or `both`, as many hops as `depth`. |
| `tool_domain`, `tool_label`, `tool_status` | Keep the tools in a help domain, carrying or named by a label, or reading a verdict (`degraded`, `unconfigured` and so on), with their edges. `tools_total` counts them. |
| `dep_kind`, `edge_status` | Keep edges of one kind (`required`, `optional`, `event`) or status. |
| `offset`, `limit` | Page the answer; `next_offset` reads the rest. |

Each node carries an `operational` rollup:

| Rollup | Meaning |
|---|---|
| `green` | The tool reports itself configured and `ok`, has at least one declared dependency, and every required dependency is `ok`, `unknown` or `excluded` in the same scan. |
| `degraded` | The tool reports itself not configured, warned, disabled or unavailable (a tool that does not answer `tool_manifest` reads `unavailable`), or a required dependency is absent, disabled or unhealthy. `reasons` says which. |
| `self_contained` | The tool declares no dependencies and is healthy. It is a leaf, or has not declared its calls yet. |
| `unknown` | The tool's `tool_manifest` answers `ok` but carries no `health` block, so nothing is known either way. It is not treated as unhealthy, and an unknown dependency never degrades the tool that calls it. A tool with unknown health and a failing required dependency still reads `degraded`. |

Each node also carries `state`, the same verdict `resolve` gives for that tool, and `tool`, `health`, `mcp_exposed`, `kfc_active`, `dependency_count`, `operational` and `reasons`. The answer adds `scanned` (the number of nodes), `scope` (the target and depth), `generated_at` and a `note`.

Each edge carries `from`, `to`, `required`, `uses` and an `edge_status`: `ok`, `unhealthy`, `unknown`, `not_scanned` (the script exists but is outside this scan), `missing` (there is no such script), `disabled` or `excluded` (the dependency is the Manifest, which the scan leaves out). A dependency that was not scanned never degrades its caller; read its own health from a scan that targets it. The `summary` counts the nodes in each rollup.

Optional dependencies add edges but never degrade a caller: a tool that works without one and only loses a feature declares it with `required: false`. Their edge still reads its status; it just does not change the caller's rollup.

A trimmed answer for `mode=toolmap target=zen_dojotools_timekeeper depth=0`: both edges read `not_scanned` at depth 0.

```yaml
edges:
  - {from: zen_dojotools_timekeeper, to: zen_dojotools_identity, required: false, edge_status: not_scanned,
     uses: "resolve_caller_identity gates timer and alarm changes; without it those changes refuse and the time reads still work."}
  - {from: zen_dojotools_timekeeper, to: zen_sutra_ha_api, required: false, edge_status: not_scanned,
     uses: "Calls Home Assistant timer services through the API sutra; without it timers cannot be started or changed."}
nodes:
  - {tool: zen_dojotools_timekeeper, health: {configured: true, status: ok}, dependency_count: 2, operational: green, reasons: []}
scanned: 1
scope: "target=zen_dojotools_timekeeper depth=0"
summary: {green: 1, degraded: 0, self_contained: 0, unknown: 0}
```

Admin tools (`zen_admintools_*`), tools that declare `never_expose`, and the edges to them are shown only to a caller holding `zenos.system.cabinet_admin`, or when no user started the call.

## The ToolMap lens

The map's answers are from each tool's own report, not from calling its backend: `health` is what the tool says about its connection, and a `uses` edge is a declared link, not a proven one. The lens registers itself in the lens registry when `bootstrap_stacks` runs (boot, daily and reload).

Inspect lists a `toolmap` lens for a `zen_*` tool script, and for a label that names a tool (`autovac` is `zen_dojotools_autovac`). Ask for it with `lenses=toolmap` or `+lenses`. It reads only the inspected tools and what they declare. Per tool it returns three evidence items:

| Type | What it holds |
|---|---|
| `health_evidence` | `state`, `usable`, `health_status`, `configured`, `notes` |
| `capability_evidence` | `modes` and `certs` the tool declares |
| `dependency_evidence` | `depends_on` with each tool's state, and `used_by` as of the last `health_refresh` (`used_by_as_of`) |

`used_by` comes from the daily and startup health scan, which does not read admin tools. The same visibility rule as `toolmap` applies.

Nothing is cut without a way on. A call reads five tools; a `paging_evidence` item names the rest and the call that reads them. A tool's lists show 20 at a time; a list with more carries `next_offset` and `next`, the exact call:

```
zen_dojotools_manifest mode=stacks_by_anchor anchor_type=tool anchor_ids=["zen_dojotools_autovac"] offset=20
```

With several tools `offset=` pages the tools; with one tool it pages that tool's lists.

## Cabinet Scanning (`mode=cabinets`)

This is the v5.x behavior, preserved verbatim as one mode among many.

The cabinet scanner enumerates all Home Assistant sensor entities, detects those containing `AI_Cabinet_VolumeInfo`, and produces a complete structural and health snapshot. It performs **zero persistent health storage** — all health is computed fresh on every run. The only write it performs is emitting the compiled manifest JSON to `zen_library_manifest` in the Family Cabinet.

No repairs. No rewrites. No silent mutations. The cabinet scanner is strictly an MRI — never the surgeon.

### What it scans

**Volume metadata** — GUID, friendly name, schema version, context blocks, flags, timestamps (`last_changed`, `last_updated`).

**Drawers** — all drawers except system/hidden drawers, drawers starting with `_` or `.`, and `AI_Cabinet_VolumeInfo` (always hidden). Mount-point drawers are annotated with their target `entity_id` or `volume_id`.

**ACLs** — the cabinet's ACL principals from the shared ACL v2 record (`CABS.acl_record`): `owner`, `prime` and `partners`, as GUIDs. Empty slots are left out.

**Labels** — canonical label list with hidden/system label filtering. Override with `show_hidden: true`.

**Health** (runtime-only, never stored):
- `ready` — all conditions nominal
- `warning` — capacity threshold exceeded (163,840 characters, about 83%)
- `error` — GUID mismatch or unreadable volume

Write access is blocked on: read-only flag, schema version mismatch, storage warning. Read access is blocked only in severe cases.

**Capacity** — character-based, max 196,608 chars per volume, warning at 163,840.

### Output shape (per volume)

```json
{
  "<entity_id>": {
    "entity_id": "sensor.example_cabinet",
    "friendly_name": "Example Cabinet",
    "context": {},
    "metadata": {
      "id": "<guid>",
      "schema_version": 1.0,
      "labels": [],
      "timestamps": {
        "last_changed": "ISO-8601",
        "last_updated": "ISO-8601"
      }
    },
    "stats": {
      "drawer_count": 0
    },
    "capacity": {
      "chars_used": 0,
      "chars_max": 196608,
      "percent_used": 0.0,
      "warning": false
    },
    "access": {
      "writeable": true,
      "readable": true
    },
    "drawers": [
      "drawerA",
      "drawerB [mount:sensor.target_volume]"
    ],
    "drawer_index": {
      "label1": ["drawerA"]
    },
    "acls_by_category": {
      "owner": ["<cabinet GUID>"],
      "prime": ["<cabinet GUID>"]
    },
    "health": {
      "status": "ready",
      "guid_mismatch": false,
      "storage_warning": false,
      "writeable": true,
      "readable": true
    }
  }
}
```

---

## MCP Exposure

The manifest broker is exposed to agents via MCP as `zen_dojotools_manifest`. Agents should call `mode=tool_manifest` first to confirm the tool is live and read its self-description. Use `mode=all` for a full system snapshot; use `mode=publish` before `mode=all` with `force_refresh: true` if stale cached data is a concern.

The `mcp_sync` mode exists specifically to reconcile what an agent can see through MCP against what the broker knows is registered. Use it to detect gaps in MCP tool visibility.
