# Zen DojoTools Scribe — v5.25.1

> **2027.1.0:** `disable` can [pause a component](#pause-a-component) and have it turn itself back on.

> **2027.1.0 (5.25.1):** preflight reads an act stage declared as `a` or `act` the same as `e`.

> **2026.12.0 (5.23.0):** a decision template may be a [plan](#plan-templates-v5230) instead of questions.

> **2026.12.0 (5.22.1, 5.22.2):** `enable` and `disable` are in the mode selector, so a strict-schema caller can choose them. `mode=help thinking_guide` carries the authoring guide: decisions, approval and reapproval, acts and `act_live`, when not to author a component, evidence and governors.

> **2026.12.0 (5.17.0 to 5.22.0):** a component can carry a [decision](#decision-v5170), asked by [Oracle](zen_dojotools_oracle_readme.md#authored-hosts) and by the Scheduler before the component's summary. Enabling one records an approval and asks for its certs; editing it parks the component. A decision may declare an [act](#declared-act-v5220), and `mode=enable act_live=true` turns live acts on after a phone approval.

> **2026.12.0 (5.16.0, 5.16.1):** with decision mode on, turning on a component that can be [decision gated](zen_dojotools_scheduler_readme.md#the-decision-gate) also asks for the scheduler-stage certs the gate needs, one ask per cert, keeping the stages and level already held.

> **2026.11.1 (5.15.0):** `enable` and `disable` work on every component, including tool-owned live mounts that `bootstrap_kfc` registered from a tool's `kfc_manifest`. Turning an act component on runs the preflight that asks for its emit cert.

*Guided authoring and lifecycle management for KF6 artifacts — MCP-exposed*

> **Versioning note:** The script version (v1.8.0) tracks Scribe's internal feature history. The ZenOS-AI package version (5.1.0) tracks the overall DojoTools package release. Both axes are independent.

---


> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).
## What Scribe Does

Scribe is the authoring tool for the KF6 ecosystem. It manages the full lifecycle of
**thoughts**, **scrolls**, and **KFCs** — from blank draft to published, running component.

It is fully MCP-exposed. Friday can use it directly. A capable LLM with access to Scribe
can design, scope, draft, refine, formalize, and publish a working KFC component without any
operator intervention beyond initial label design.

---

## The Artifact Lifecycle

Scribe treats artifacts as living documents with three formal states:

```
thought (draft)  →  formalize_scroll  →  scroll (formal, RO)  →  publish_kfc  →  KFC (live in Dojo)
```

| State | Class | What It Is |
|---|---|---|
| `draft` | `thought` | Mutable working document. Patch freely. |
| `formal` | `scroll` | Locked for review. Read-only. Can be promoted. |
| Published | `kfc` | Live component definition in the Dojo. Scheduler picks it up. |

**Drawer name = primary index key.** The artifact class is semantics — not a key prefix.
A `thought` named `water_manager` and a `kfc` named `water_manager` are the same drawer
in different states.

---

## Modes

| Mode | What It Does |
|---|---|
| `help` | Return full doctrine, contract, and examples. Start here. |
| `read` | Read an existing thought, scroll, or KFC. |
| `new_thought` | Scaffold a new mutable draft — auto-creates the label, runs Index to capture scope, writes the full component payload. |
| `patch` | Update only the fields you specify. Existing content is preserved. |
| `replace` | Replace the full payload explicitly. Requires `replace_confirm: true`. |
| `clear_field` | Remove named fields from the payload. Requires explicit field list. |
| `delete` | Delete the drawer entirely. Requires `delete_confirm: true`. |
| `formalize_scroll` | Lock the artifact as formal and read-only (`artifact_state: formal`). Applies `zen_scroll` label — hard RO via FileCabinet. |
| `publish_kfc` | Press a formal scroll to the Dojo as a live KFC. Requires `artifact_state == formal` and `publish_confirm: true`. A `meta.requires` is checked against the cert catalog first (see Safety Model). |
| `republish_kfc` | Edit-and-republish an existing KFC without going through the formal scroll gate. Reads the current KFC from the Dojo, merges any supplied field changes, runs the full trim block (label create-or-update, `icon` sync, chonk warning). Use after `patch` when label sync is needed, or standalone to sync only the label description. |
| `dry_run` | Preview scope discovery and authoring guidance without writing anything. |
| `list_triggers` | Return all available scheduler trigger IDs. |
| `enable` | Shorthand — patch `meta.enabled: true` without a full rewrite. |
| `disable` | Shorthand — patch `meta.enabled: false` without a full rewrite. |
| `repair` | Detect and flatten wrapper-accumulated drawer corruption. `dry_run: true` by default — set `false` to write. |

**Default:** No input → `mode: help`.

### Pause a component

`mode=disable` with `until=<date or date-time>`, or `until_entity=` and `until_state=`, turns the component off for now. A check every ten minutes turns it back on. A pause that could never end is refused. Changing the component's decision drops the timed resume. While off or paused, its row in the prompt says so and carries no old urgency.

`mode=list_paused` names every component that is off, paused or never turned on, and what turns each back on.

---

## The Scope Model

Every KFC component has two identity concepts that often differ:

| Concept | Field | Purpose |
|---|---|---|
| **Corpus identity** | `label` / `primary_index_key` | The durable label and drawer key that defines what this artifact *is*. |
| **Index scope** | `label_1` + `label_2` + `operator` | The entity set the component reasons over when it runs. |

**Simple case:** Set `label` only. Scribe uses it as both corpus identity and index scope.

**Advanced case:** Set `label_1` + `label_2` + `operator` to bound a more precise entity set — cross-label AND/OR/NOT/XOR queries, or `*` for hypergraph traversal.

Scribe calls `zen_dojotools_index` automatically during `new_thought` to capture a live scope snapshot. The result becomes part of the thought payload — the LLM knows what the component will see before it writes a single line of `component_summary`.

---

## Component Group Model

One corpus may host a parent context plus multiple component views — all sharing a clock,
trigger set, and labelset:

| Field | What It Does |
|---|---|
| `primary_index_key` | Shared corpus identity — the parent thought drawer key |
| `component_key` | Published component view key (what goes into the Dojo) |
| `parent_component_key` | Links subcomponents to a parent |
| `shared_schedule_group` | One clock, one group name |
| `shared_trigger_subscriptions` | One trigger list for parent and all subcomponents |
| `shared_delay_seconds` | One stagger delay for the whole group |
| `shared_labelset` | One label set applied across the group |

Use this when one domain (e.g., `water_manager`) needs multiple summarizer views
(`water_manager_flow`, `water_manager_pressure`) under one shared schedule.

---

## Key Fields Reference

### Core Identity

| Field | Purpose |
|---|---|
| `key` | Prime index key / drawer name — the artifact's canonical identifier |
| `friendly_name` | Human-readable title |
| `artifact_class` | `thought`, `scroll`, or `kfc` |
| `cabinet_entity_id` | Target cabinet (defaults to Dojo) |
| `label` | Base label — corpus identity; auto-created if `auto_create_label: true` |
| `version` | Semantic version string |

### Scheduling

| Field | Purpose |
|---|---|
| `trigger_subscriptions` | Comma-separated scheduler trigger IDs |
| `delay_seconds` | Summarizer stagger delay (0–300s) |
| `custom_trigger_override` | Explicit trigger override for this run |
| `drift_threshold` | Urgency score at or above this value triggers forced supersummary. Default 5. |
| `emission_cooldown_minutes` | Minimum minutes between urgency/action emissions. Default 60. |
| `suggested_act_event` | Static suggested_act_event slug for this KFC — must be a registered dojotool slug or blank. |

### Minimum Level (KF6, v5.8.0)

| Field | Purpose |
|---|---|
| `requires_cert` | Sets `meta.requires.cert`: the cert the household's agent must hold, granted for stage `s` (Ninja seed), before this component runs or shows in the prompt. Works on `new_thought`, `patch`, `republish_kfc` and `publish_kfc`; on a publish it overrides the scroll. |
| `requires_level` | Sets `meta.requires.level`, the minimum level of that cert. An empty `requires_cert` with `requires_level: 0` clears the requirement. |
| `master_switch` | `input_boolean` entity ID that gates this component (optional). Preserved for backward compat. |

### Component Content

| Field | Purpose |
|---|---|
| `component_summary` | One-line operational description (what Friday sees) |
| `icon` | MDI icon for the KFC label (e.g. `mdi:water`). Set on first publish via label create; preserved on subsequent updates. |
| `component_instructions` | Monk guidance for the Ninja Summarizer |
| `more_info` | Extra rationale, references, design notes |
| `what_it_does` | Plain-English description of the collection's purpose |
| `what_good_looks_like` | Nominal behavior guide |
| `what_bad_looks_like` | Non-nominal behavior guide |
| `urgency_rules` | What elevates urgency in this component |

### Policy Overlays

| Field | Purpose |
|---|---|
| `home_policy` | Home-level behavioral overlay text |
| `target_household` | Household cabinet entity or GUID — scopes `home_policy` to a specific household |
| `family_customizations` | Family-level overlay text |
| `target_family` | Family cabinet entity or GUID — scopes `family_customizations` to a specific family |
| `user_customizations` | User-level overlay text |
| `target_person` | `person.*` entity — scopes `user_customizations` to a specific person. Resolved via identity (covers user and ai_user cabinet types). |

**Targeting:** Each overlay field has an optional target. If no target is supplied the overlay is anonymous — the monk applies it as a general policy without identity context. When a target is supplied, the resolved GUID, display name, and cabinet type are embedded in `policy_overlays` alongside the overlay text. The monk knows exactly who the customization applies to.

`target_person` is a `person.*` entity — never a cabinet entity. The identity resolver determines whether the person backs a `user` or `ai_user` cabinet.

### Scope

| Field | Purpose |
|---|---|
| `label_1` / `label_2` | Index scope labels |
| `operator` | `AND`, `OR`, `NOT`, `XOR`, `*` |
| `filter_json` | ZQ-1 post-filter |
| `expand_scope` | Pass scope through Inspect for entity-level detail |
| `output_fields` | Inspect field shaping when `expand_scope: true` |
| `domain_inspect_domains` | Comma-separated HA domains to restrict step-4b domain inspect (e.g. `"todo,calendar"`). Empty = all entities from index result (default). |
| `domain_inspect_limit` | Max entity count for step-4b domain inspect. Default 25. |

### Seed (v1.4.0+)

`seed` and `area_seed` let a KFC define its context source as a direct tool call instead of a label-based index query.

| Field | Purpose |
|---|---|
| `seed` | JSON string. Concept-first tool call: `{"tool": "zen_dojotools_room_manager", "params": {...}}`. When present, Ninja Summarizer calls this tool instead of running HyperIndex. |
| `area_seed` | JSON string. Location-first variant. `{{area_id}}` slot in params is filled at runtime when `area_id` is passed to the Ninja Summarizer. Used for per-area rollup patterns. |

When publishing a KFC, `seed` and `area_seed` are preserved in the Dojo drawer. When inputs are blank on patch/publish, existing seed values are left untouched.

**Choosing between index_call and seed:**
- `label_1`/`label_2`/`index_call` — concept-first, entity set is the context. Right for most components.
- `seed` — tool-first, tool output is the context. Right when Room Manager, Plant, or a domain tool returns richer context than a label query.
- `area_seed` — like `seed` but spatial. One KFC definition fires per-room with `{{area_id}}` injected. Right for room-scoped ambient awareness.

### Decision (v5.17.0+)

`decision` (JSON) gives a component a decision, so [Oracle](zen_dojotools_oracle_readme.md#authored-hosts) can judge whether a change matters, and the Scheduler can ask it before the component's summary runs.

- **Shape:** 1 to 3 `noul` templates, each with outcomes (including `insufficient_evidence`), thresholds, house scope and no required fields. The component's own seed is the evidence, so there is nothing else to bind.
- **`summary_target`** is empty or the component's own key. Naming any other component is refused. The component is saved **scheduled** (v5.21.0), so the Scheduler's [decision gate](zen_dojotools_scheduler_readme.md#the-decision-gate) asks it before its summary when its template has a `keep` outcome.
- **Checked at publish.** `new_thought`, `publish_kfc` and `republish_kfc` check the decision and write nothing when it is invalid (`decision_invalid`).
- **Parked.** A published component with a decision starts off (`meta.enabled` false) until `mode=enable`.
- **Enable is the approval** (v5.18.0). It records `meta.approved`: the responsible agent and a revision of the decision and the seed. With decision mode on, the preflight (v5.19.0) also asks for `zenos.decision.use` and the component's own `zenos.decision.component.<key>` at stages `i` and `c`, and its read cert at `c`.
- **An edit parks it** (v5.18.0, v5.20.0). Changing the decision or the seed turns the component off, clears the approval and revokes its decision cert from the agent that approved it. Disabling alone keeps the certs.

### Plan templates (v5.23.0)

A decision template may hold a `plan` (an [Oracle compose](zen_dojotools_oracle_readme.md#compose) plan, an object of at most 6000 characters) and a `policy {yes_outcome, no_outcome}` instead of `questions`. Publish checks that it has no questions and that the plan is valid, and writes nothing when it isn't.

- **The plan is part of the approval.** Editing it parks the component and revokes the approval, as with the rest of a decision.
- **Enable asks for more.** Besides `zenos.decision.use` and the component's own cert, it asks for the level 3 `zenos.decision.use` grant a plan needs and each inner host's decision cert.
- **What runs** is the stored, approved plan, unattended, as [Oracle describes](zen_dojotools_oracle_readme.md#plan-templates).

### Declared act (v5.22.0)

A decision may declare `act {tool, args[, pick_arg]}`: a `zen_dojotools` tool the act rail can send to (never the Ninja, the dispatcher or the router). The act is part of the approved revision, so changing it parks the component. See [decision-picked acts](zen_dojotools_oracle_readme.md#decision-picked-acts).

- **`act_live` is the operator's.** A publish cannot carry `meta.act_live`. `mode=enable act_live=true` asks the household admin on the phone; `act_live=false` needs no ask. A stale approval switches it off with the rest.
- **Off means preview.** With it off, the whole path runs and logs what would have been sent, and nothing is sent.

### Safety

| Field | Default | Purpose |
|---|---|---|
| `prevent_self_indexing` | `true` | Exclude this artifact's drawer from scope rediscovery |
| `suppress_drawer_feedback` | `true` | Use drawer blurbs as advisory only — prevent feedback loops |
| `auto_create_label` | `true` | Create the base label automatically if missing |

### Audit

| Field | Purpose |
|---|---|
| `caller_id` | Durable audit identity — persisted on every write |
| `caller_token` | Governance token — echoed on every response |

---

## Authoring Flow (LLM-Driven)

This is where Scribe gets interesting. A capable LLM with MCP access can run the full
component authoring loop conversationally:

**Step 1 — Understand available triggers**
```yaml
mode: list_triggers
```
Returns all scheduler trigger IDs. The LLM picks the right ones for the domain.

**Step 2 — Preview scope (optional but recommended)**
```yaml
mode: dry_run
artifact_class: thought
key: water_manager
label: Water Manager
label_1: Water Manager
label_2: Critical Spaces
operator: AND
```
Returns scope guidance and a live index snapshot without writing anything.

**Step 3 — Draft the component**
```yaml
mode: new_thought
artifact_class: thought
key: water_manager
friendly_name: Water Manager
label: Water Manager
label_1: Water Manager
label_2: Critical Spaces
operator: AND
component_summary: "Monitors all water flow sensors and valves. Alerts on active flow during Away mode or at unusual hours."
component_instructions: "Focus on: (1) is there active flow right now? (2) is flow expected given home mode and time of day? (3) any recent anomalies?"
what_good_looks_like: "Flow only during expected times. No continuous drips. Valves closed when away."
what_bad_looks_like: "Flow active in Away mode. Sustained flow >30 minutes. Unexpected middle-of-night readings."
urgency_rules: "Elevate to high if flow detected in Away mode. Elevate to critical if flow sustained >2 hours."
trigger_subscriptions: "water_flow_stop,home_mode_updates,hourly_trigger"
delay_seconds: 30
```

**Step 4 — Refine iteratively**
```yaml
mode: patch
artifact_class: thought
key: water_manager
changes:
  delay_seconds: 60
  more_info: "CPS alert threshold is 3 gallons/hour continuous."
```

**Step 5 — Lock for review**
```yaml
mode: formalize_scroll
artifact_class: scroll
key: water_manager
```
Artifact state moves to `formal`. `zen_scroll` label applied — FileCabinet hard RO from this point.

**Step 6 — Publish to Dojo**
```yaml
mode: publish_kfc
artifact_class: kfc
key: water_manager
publish_confirm: true
```
KFC pressed to the Dojo. Scheduler picks it up on the next cycle. Component is live.

---

## Where Artifacts Live

| Artifact | Cabinet | Why |
|---|---|---|
| `thought` | Any — defaults to Dojo | Working draft; often starts in Dojo for LLM visibility |
| `scroll` | Any | Formal but not yet published |
| `kfc` | **Dojo** | Must be in Dojo — Monastery and Scheduler read from there |

Thoughts and scrolls can live in any cabinet. KFCs must be pressed to the Dojo.
See [Cabinet Placement Guide](../getting_started/cabinet_placement.md) for the full placement model.

---

## Safety Model

Scribe is non-destructive by default:

- **`patch`** — only changes what you specify. Everything else is preserved.
- **`replace`** requires `replace_confirm: true`
- **`delete`** requires `delete_confirm: true`
- **`publish_kfc`** requires `artifact_state == formal` and `publish_confirm: true` — cannot publish a draft
- **Every write that sets `meta.requires` is checked (5.7.0, 5.8.0, KF6)**, on `new_thought`, `patch`, `republish_kfc` and `publish_kfc`, before any live ack. A cert at level 1 or more must be one some tool declares, whose tools allow stage `s` (Ninja seed), at a level within its `max_level`. Otherwise Scribe refuses with `kfc_requires_invalid` and writes nothing, since the Ninja could never run it. It reads the vault's catalog cache, else a live `cert_audit`; if neither answers, it refuses. Set the requirement with `requires_cert` and `requires_level`.
- **Live KFC writes are human-gated.** Publishing, republishing, or a patch, replace, clear_field or delete on a KFC needs `zenos.knowledge.kfc_publish`, or the household admin's approval of that one write through Identity's `request_live_ack` (the console override stands in). Declined or timed out, the write is refused and the refusal carries `live_ack`. A blocked identity, a call the target guard refuses, a publish without `publish_confirm` and a `publish_dry_run` are refused without asking. Each ask is logged as `scribe_live_ack`.
- **Self-indexing guard** — prevents a component from including its own drawer in scope discovery
- **Drawer feedback loop guard** — drawer blurbs are advisory; they don't re-enter authoring context

---

## Integration

| Dependency | Purpose |
|---|---|
| `script.zen_dojotools_filecabinet` | All drawer reads and writes |
| `script.zen_dojotools_labels` | Label create / auto-create |
| `script.zen_dojotools_index` | Scope discovery on `new_thought` and `dry_run` |
| `sensor.zen_dojo_cabinet_resolved` | Default target cabinet |
| `kfc_template` drawer in Dojo | KF6 contract schema — validated on `publish_kfc` |

---

## Notes

- `zen_dojotools_kungfu_writer` has been retired. Scribe is the replacement — richer schema, full lifecycle management, and LLM-native authoring flow.
- **Scribe is fully MCP-exposed.** Friday can use it as a first-class tool.
- For admin-only cabinet repair and system-level operations, see [AdminTools](zen_dojotools_admintools_readme.md). AdminTools is not MCP-exposed.

## Version History

| Version | Change |
|---------|--------|
| v5.17.0 to v5.22.0 | Authored decisions: the `decision` field, parked until enabled, approval at enable, an edit parks and revokes, scheduled by default, a declared `act`, `act_live` |
| v5.15.1 | `new_thought` and `formalize_scroll` count as touching a live KFC when the drawer already at the key is a KFC, so overwriting one needs `zenos.knowledge.kfc_publish` like the other KFC writes. New keys and non-KFC drawers stay open. |
| v5.15.0 | A tool-owned live mount counts as a KFC drawer, so `enable` and `disable` work on every component. A mount with no seed (`alert_manager`) was refused as not a Scribe artifact. |
| v5.14.0 | The preflight doesn't report `never_fires` for a cache slot (`role: cache`). |
| v5.13.0 | `list_triggers` reads the trigger registry (`source: registry`, with each trigger's pack, `fires`, frequency and labels; the static list is only a fallback). The preflight adds `triggers_unregistered`, `triggers_frequent` and `never_fires`. An unregistered trigger never refuses a write. |
| v5.12.0 | The preflight reports `act_problem`. |
| v5.11.0 | `master_switch` is ignored and stored empty: on and off is `meta.enabled` only. `disable` keeps the component's certs and says how to revoke one. |
| v5.10.0 | Turning a component on requests each missing cert for the agent that will run it (you approve each on your phone). Off and on again retries. |
| v5.9.0 | Preflight on `enable`, `publish_kfc` and `republish_kfc`: every cert the run needs (`requires` and the seed's read cert at `s`, the act's emit cert and the chain cert at `e`), checked against the runner agent. `enable` and `disable` write again; they always answered `missing_required`. |
| v5.8.0 | KF6: `requires_cert` and `requires_level` set `meta.requires` on `new_thought`, `patch`, `republish_kfc` and `publish_kfc`. One check covers every write that sets it, before any live ack; `republish_kfc` and a `patch` on a published KFC used to set it unchecked. |
| v5.7.0 | KF6: `publish_kfc` checks `meta.requires` against the cert catalog (`kfc_requires_invalid`). The help and descriptions say KF6. |
| v1.8.0 | `republish_kfc` mode — edit-and-republish path that bypasses the formal scroll gate; merges changes and runs full trim block including label sync. `component_size` feedback on `publish_kfc`/`republish_kfc` responses — reports component_instructions chars, token estimate (~chars/4), % of 16KB FileCabinet drawer limit, and size_tier (ok/advisory/warning/danger). `schedules_summary` field on read responses (count + kata_keys). Patch mode merges `schedules[]` by `kata_key` (upsert) instead of replacing the full array. `publish_kfc` preserves schedules array. `repair` mode — detect and flatten wrapper-accumulated drawer corruption up to 5 levels deep (dry_run default). |
| v1.7.0 | `icon` field added to KFC schema; set on first publish (label create), preserved on update. `publish_kfc` label upsert — creates label if absent, always updates description. Component summary chonk warning (>150 chars). |
| v1.4.0 | `seed` and `area_seed` input fields; parsed into draft and publish payloads. |
| v1.3.0 | Initial release as Scribe. Replaces `zen_dojotools_kungfu_writer`. Full lifecycle management, LLM-native authoring, component group model. |
| v1.0.0 | `meta:` wrapper flattening — FileCabinet `no_autoexpire`/`no_autorecycle`/`description` fields were silently dropped when nested under `meta:`; moved to sibling scope. `formalize_scroll` now applies `zen_scroll` label for true RO enforcement. `clear_field` key-removal fix. `publish_kfc` guards `artifact_state == formal` before pressing. |
