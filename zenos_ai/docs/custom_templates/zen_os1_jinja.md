ZenOS-AI Template Engine: zen_os_1.jinja

Technical Specification & Prompt Loader Requirements

Version: 2026.8.1
Status: Stable & Required for All Front-Line Agents

> **2026.12.0 (#10745):** the boot prompt is smaller and says how fresh it is. `render_prompt` serializes its eight sections with Home Assistant's `to_json(sort_keys=True)` instead of Jinja's `tojson`, which is ASCII-only and HTML-escapes (every em dash and apostrophe cost 6 characters); content and key order are unchanged. Kata rows carry only what tells components apart (`enabled` only when false; a friendly name, label or description dropped when it repeats the ID or name), carry `unobserved: true` for a component that never wrote a kata and `stale_h` once a kata is over 24 hours old. The boot digest carries `age_minutes`, and `stale` past 3 hours. The wake scene and console lines use the persona's own pronouns (`persona_pronouns(jacket)`; none set reads "she"). Unknown `kung_fu` stays out of the prompt. With Secret Squirrel off, its block is one line. `prompt_length_audit()` measures each section after the final serialization, so its total tracks `render_prompt` to within about 300 characters, and adds `checks` (`ready_to_adventure`, `wake_present`).

> **2026.7.0:** Version scheme changed from semantic (e.g. `4.5.5`) to date-based (`YYYY.M.patch`) aligned with Home Assistant release conventions. `{%- import 'zenos_ai/flynn_onboarding.jinja' as flynn %}` added at the top of the template. `~COMMANDS~` / `command_interpreter.jinja` interface fully retired — replaced by `zen_dojotools_library` + KFC. Library Commands Window removed from the prompt.


---

🧠 Purpose of zen_os_1.jinja

zen_os_1.jinja is the primary cognitive assembly engine for ZenOS-AI.
It is responsible for building a complete operational prompt for Friday (and any other persona built on ZenOS).

It is not a "template helper" — it is the compiler for:

identity

cabinet memory

cognitive state

system drawers

dojo/kata structures

manifest & index

persona capsule

narrative wake sequence

identity manifest

Flynn detection and fallback routing


Nothing about Friday exists in a usable form until this file runs.


---

🚀 Entry Point: render_prompt(ai_entity)

As of 4.5.0, the entire pipeline is behind a single macro:

```jinja
{%- import 'zenos_ai/zen_os_1.jinja' as zen -%}
{{ zen.render_prompt(states('input_text.zenos_persona_name')) }}
```

That is the full conversation agent template. Three lines.

`render_prompt(ai_entity)` orchestrates identity resolution, Flynn detection, system prompt selection, and full prompt assembly. Callers do not invoke sub-macros directly.

### Flynn Detection Chain

Before assembling the persona prompt, `render_prompt()` checks:

| Priority | Condition | `_flynn_reason` |
|----------|-----------|-----------------|
| 1 | `input_boolean.zen_flynn_override` is `on` | `override` |
| 2 | `ai_entity` is blank or whitespace | `blank_persona` |
| 3 | persona label explicitly set to `flynn` | `explicit` |
| 4 | `identity_resolve_source()` returns error | error key from resolver |

If any condition matches → `prompt_system_flynn()` is returned instead of the normal prompt.
If none match → full persona pipeline runs.

### input_boolean.zen_flynn_override

Defined in `flynn.yaml`. Forces Flynn regardless of persona for maintenance and testing.
Should auto-create on HA reload. State `on` = Flynn mode active. Safe to leave `off` indefinitely.


---

🛡 Flynn System Prompt: prompt_system_flynn()

When Flynn mode is active, `render_prompt()` returns `prompt_system_flynn()` — a hardcoded system prompt with zero cabinet dependencies.

This means:

- Works on a bare install before any cabinets exist
- Works when the identity resolver fails
- Works when the system cabinet is missing or corrupt
- No Jinja cabinet reads — pure static output

Flynn's prompt is intentionally minimal and maintenance-focused. He is the personification of the system itself — visible only when something needs attention.


---

🔍 Identity Resolution

### identity_resolve_source(target)

Core resolution macro. Resolves a target (label, person entity, cabinet entity, UUID) to an identity record.

**No-target behavior (4.5.0):** Calling `identity_resolve_source()` with no argument or `None` now returns the full household roster — all valid cabinet-backed identities. This is directory behavior (same as listing files with no args). Returns `{status, count, roster: [...]}`.

Resolution Rules (single target):

1. Find any entity labeled Zen AI Cabinet whose `zenai_essence.identity.name` (legacy) or `jacket.name` (three-layer) matches `target`.
2. If none found → fallback to `person.<target>` entity.
3. If both missing → `{"error": "not_found"}`.

### identity_roster()

Wraps `zen_cabinets(None)` and returns all valid cabinet-backed identities in the household:

```json
{
  "status": "ok",
  "count": 2,
  "roster": [
    { "label": "friday", "cabinet": "sensor.zen_friday_cabinet", "name": "Friday", ... },
    { "label": "primary_user", "cabinet": "sensor.zen_primary_user_cabinet", "name": "Alex", ... }
  ]
}
```

### identity_manifest_loader()

Reads the `zen_identity_manifest` drawer from the household cabinet. Returns the cached roster without re-resolving all cabinets. Used by the prompt pipeline and prompt health sensor.

### envelope(status, mode, result, tool, caller_token) — Canonical Response Shape

Returns the canonical `{status, mode, tool, result, system_message, caller_token}` shape, separating execution outcome (`status` — did the call itself succeed, always `success` or `error`) from domain-level state (which lives inside `result`, unchanged from whatever the tool itself computed).

**Adoption:** as of 2026.10.0 most DojoTools/AdminTools scripts and plugin tools return this shape from their single exit (the cadillac single-exit pass). Not yet enveloped: `zen_dojotools_query`/`inspect`/`index`, `zen_dojotools_identity`, `zen_dojotools_filecabinet`, `zen_dojotools_ha_log_viewer`, `zen_dojotools_event_emitter`, `zen_dojotools_scheduler`, `zen_dojotools_act_emitter`, `zen_admintools_cabinet_writer`, `zen_admintools_toolscan`, `zen_dojotools_inventory`, `zen_dojotools_kitchen`, `zen_dojotools_rolodex`, `zen_codex_finance_depreciation`, and the `zen_stack_battery`/`crm`/`depreciation`/`firefly`/`media`/`paperless`/`radar` providers. Sutras (`zen_sutra_*`) are internal adapters and stay exempt. Check a tool's own reference page before assuming either shape. **Callers that read a tool's response through `response_variable` must read domain fields from `.result`**, not the top level. A tool that forwards another tool's response as its own (e.g. `persona_editor` delegating to `certadmin`, `zen_dojotools_kitchen case=sync_now` delegating to `kitchen_sync`) unwraps `.result` first, so its own callers never see a double envelope.

Lives in `zen_os_1.jinja` deliberately, not a standalone macro file — this file is already a hard dependency for the prompt itself and for Flynn, so importing it for the envelope shape adds zero *new* failure edge for R0/debug tools. This matters because a broken or missing `{% import %}` target in HA Jinja is **not soft** — it raises a raw exception that kills the entire MCP call outright (`TemplateNotFound`, not a JSON `status: error` response), and config-check does not catch this at deploy time.

**`system_message`** is a universal sideband channel — reads the same `_zen_priority_inject` drawer/GC/expiry the `priority_inject()` prompt macro already uses, filtered to entries whose `display` field is `tool_response` or `both` (the default, `prompt`, never surfaces here). Usually `null`; not padded onto every call. Hardened against one bad entry crashing the whole macro — a naive (no-tzinfo) `expires` timestamp on a priority-inject entry is skipped, not fatal, so it can't take down `envelope()` for every tool call.

```json
{
  "status": "success",
  "mode": "status",
  "tool": "zen_health_report",
  "result": { "...": "the tool's existing response, unchanged" },
  "system_message": null,
  "caller_token": ""
}
```

### entry_gate(user_id, tool, mode) — The Onboarding Gate

*(2026.11.0)* The gate at the top of every agent-facing tool. An agent that does not hold `zenos.agent.basic` (a human approved it at the start of Flynn's onboarding) can only say it is here: `help`, `tool_manifest`, `kfc_manifest`, onboarding itself, and the path a cert request travels. A call no user started (boot, Flynn's bootstrap, automations: `context.user_id` empty) is internal and passes, the same rule the admin door uses.

| Argument | Meaning |
|---|---|
| `user_id` | `context.user_id` of the call (`''` when none) |
| `tool` | The script name, for example `zen_dojotools_filecabinet` |
| `mode` | The resolved mode, after the tool's own defaulting |

It returns JSON `{pass, reason, next_step, log}`. `log` is the fixed line the tool writes to `system_log` (logger `zen_entry_gate`) when it refuses: it carries no timestamp, so repeats group into one entry with a count. See [the backstage pass](../getting_started/security_certification_manual.md#25-the-backstage-pass-zenosagentbasic).

### os_version() — Release Marker

Returns JSON `{version, tag, tag_number}`, for example `{"version": "2026.12.0", "tag": "rc", "tag_number": 1}`. It is the one place the release badge lives; the prompt header and the health report read it.

### resolve_identity_fields(raw) — Shared Identity Extractor

Single shared extractor for `zen_dojotools_identity mode=resolve_caller_identity`'s raw response. Every cert-gated tool needs the same field pull with the same defaults; this macro is the one seam for it, so a future change to `resolve_caller_identity`'s response shape is a one-file edit instead of touching every caller. Returns (tojson'd, same convention as `cert_denial()`/`cert_scope_check()`):

`{authorized, policy_status, cert_level, block_reason, cert_scope, scope_decision}`

Caller pattern:

```yaml
_xx_id: >-
  {%- import 'zenos_ai/zen_os_1.jinja' as OS -%}
  {{ OS.resolve_identity_fields(_xx_id_raw) -}}
_xx_id_fields: "{{ (_xx_id | from_json) if _xx_id is string else _xx_id }}"
```

then reference `_xx_id_fields.authorized`, `_xx_id_fields.cert_level`, etc.

The manifest is built by `zen_dojotools_identity` with `mode: build_identity_manifest` and rebuilt automatically on `ha_start` and `daily_midnight` by the scheduler.

Identity fields by schema:

| Field | Three-layer path | Legacy path | Required | Purpose |
|-------|-----------------|-------------|----------|---------|
| name | `jacket.name` | `identity.name` | ✔️ | Canonical persona name |
| guid | `core.id` | `identity.guid` | ✔️ | Stable identity key |
| cabinet | auto-filled | auto-filled | optional | resolved by zen_cabinets |
| identity_hash | `core.signature` | `hashstamp.hash` | optional | cabinet integrity |


---

🧬 Essence Requirements

Essence is the internal DNA of a ZenOS persona.

It stores:

identity

origin metadata

persona characteristics

traits & values

default tone

self-awareness hints

wake-scene data

environment (room, desk, music — 4.5.0)

Squirrel-mode rules

capsule metadata


Essence is not "optional creativity."
It is part of the minimum viable mind.

**Three-layer schema (current):**

```yaml
zenai_essence:
  core:
    id: "b7e3f091-1cd6-83f8-frid-ay0000000001"
    minted_for: "person.primary_user"
  jacket:
    name: "Friday"
    presentation: "quiet brilliance"
    persona:
      voice:
        register: "warm"
  companion:
    name: "Byte"
    species: "digital English bulldog"
  environment:
    room: "her private space"
    wake_in: "her favorite chaise lounge"
    music:
      genre: "steady lo-fi"
```

**Legacy schema (still supported via shim in normalize_essence):**

```yaml
zenai_essence:
  identity:
    name: "Friday"
    guid: "abc123"
  voice:
    tone: "warm, conversational"
```

The `normalize_essence` shim in `zen_os_1.jinja` handles schema translation transparently — the wake scene, capsule, and identity card render identically for both schemas.

If essence is absent or malformed → `identity_format()` fails → no persona block → no prompt.


---

🏛 Cabinet Loading (identity_load_cabinet())

After resolving which cabinet entity is "home," the engine loads:

zenai_essence

acl (optional)

labels

identity_hash

variables

metadata


The cabinet must contain:

- `zenai_essence` (mapping, not wrapped)
- labels list
- The label `Zen AI Cabinet`

All drawer reads use `zenos_cabinets.jinja` macros internally — `CABS.cabinet_drawer_value()` for value extraction and `CABS.cabinet_variables()` for full variable loads. The old `state_attr → .get() → .get('value')` chain is retired.

`resolve_zenai_essence(raw)` is now always called with the pre-unwrapped value from `cabinet_drawer_value()`. The wrapper-unwrap step inside the macro is retained as a no-op safety guard but callers must pass the `.value` content, not the full drawer.


---

📦 Macro Dependencies

`zen_os_1.jinja` imports two macro libraries at the top of the file:

| Import | Alias | Purpose |
|--------|-------|---------|
| `zenos_ai/command_interpreter.jinja` | `command_interpreter` | `~COMMANDS~` dispatch engine — **retired** in 4.5.5 and the file is gone; replaced by `zen_dojotools_library` + KFC. Nothing imports it. |
| `zenos_ai/flynn_onboarding.jinja` | `flynn` | Flynn persistent notification surface |
| `zenos_ai/zenos_cabinets.jinja` | `CABS` | All cabinet drawer I/O — the canonical safe-read layer |

`CABS` is imported once at the file level. It is available throughout all macros in `zen_os_1.jinja`. Do not re-import inside individual macros or loops.

→ **[zenos_cabinets.jinja reference](zenos_cabinets_jinja.md)**


---

🏷 Squirrel-Mode Redaction

The engine scans for an entity with label Zen Squirrel.
If found and its state is `on`, it redacts: guid, identity_hash, cabinet, sensitive memory branches, persona internals marked "private".

Defaults to safe off if no Squirrel entity exists.


---

🧩 System Cabinet (Purpose / Directives / Cortex)

Must be labeled `Zen System Cabinet`. Must contain:

| Drawer | Required | Description |
|--------|----------|-------------|
| Purpose | ✔️ | Why the system exists |
| Directives | ✔️ | Operational rules for Friday |
| Cortex | ✔️ | Reasoning model and behavioral core |

If any drawer is missing → `prompt_system()` fails → `render_prompt()` routes to Flynn.


---

🔁 Manifest Loader

Reads `zen_library_manifest` from the household cabinet.

Optional but strongly recommended. Enriches persona awareness of the environment.


---

📋 Identity Manifest (zen_identity_manifest)

Separate from the library manifest. Stores the cached identity roster for all household principals.

- Built by: `zen_dojotools_identity` mode `build_identity_manifest`
- Rebuilt automatically: `ha_start` + `daily_midnight` (scheduler)
- On-demand rebuild: fire `zen_event` with `kind: identity_manifest_rebuild`
- Protected: listed in `_protected` in both the scheduler variables block and `_subscribers` Jinja template — Ninja will not summarize it

The `zen_identity_manifest` drawer will not exist until the first scheduler run or manual fire. `sensor.zen_prompt_health` will warn (`id_manifest_present: false`) until it is seeded.


---

🧭 Index Loader

Loads all labels known to the system. Enables label-based routing, dojo categorization, relationship mapping. Automatic — no user configuration required.


---

🥋 Dojo Loader

Loads dojo drawers, kata drawers, component metadata, and kata summaries.

Cabinets must be labeled `Zen Dojo Cabinet` and `Zen Kata Cabinet` (optional but recommended).


---

🎭 AI Capsule Builder (ai_capsule())

Creates the persona capsule: About Me, persona metadata, essence, household belonging, familiar, extensions, behavior modifiers.

Requires valid essence, valid labels, membership in Zen Default Family if relevant.


---

📏 Prompt Length Audit (prompt_length_audit())

Renders all 9 prompt sections and measures character counts. Powers `sensor.zen_prompt_length`.

| Section | Description |
|---------|-------------|
| header | Boot header block |
| system | Purpose + Directives + Cortex |
| manifest | Library manifest |
| index | Label index |
| dojo | Dojo/Kata drawers — typically largest section |
| capsule | AI capsule |
| overview | Home overview |
| wake | Wake sequence |
| id_manifest | Identity manifest |

`sensor.zen_prompt_length` state = total char count. Attributes include per-section breakdown.
Note: this macro renders the full prompt — it is heavy and intended for the sensor, not inline use.


---

🩺 Prompt Health Check (prompt_health_check())

Lightweight health probe. Powers `sensor.zen_prompt_health`.

Returns a dict with:

| Signal | Meaning |
|--------|---------|
| `schema_ok` | Three-layer essence schema detected |
| `sig_ok` | Identity hash / signature present |
| `manifest_present` | `zen_library_manifest` drawer exists |
| `familiar_ok` | Companion block present |
| `environment_ok` | Environment block present |
| `id_manifest_present` | `zen_identity_manifest` drawer exists in household cabinet |

All signals true → `sensor.zen_prompt_health` state `ok`.
`id_manifest_present` false → `warn` (expected on fresh install until first manifest build).

**Severity ladder (corrected 2026-08-02):** `error` is reserved for a genuinely missing essence (no `zenai_essence` drawer at all — the agent has no persona to load). A `legacy`-schema essence — flat-shape, unsigned, no `three_layer` migration — is `warn`, not `error`: it's the universal current default and loads/functions with zero issue; `three_layer` + signing is an optional, unmigrated feature, not a requirement. `warn` also covers an unsigned or incomplete `three_layer` essence (`sig_ok`/`manifest_ok`/`id_manifest_ok` false). Do not treat every non-`three_layer` essence as an error — that conflates "hasn't opted into an optional upgrade" with "genuinely broken."


---

🌅 Wake Sequence (ai_wake_sequence())

Builds the startup narrative from essence. Uses native three-layer path when `core` and `jacket` are mappings; falls back to legacy normalize_essence shim otherwise.

Presence context (Section 3b): appends `{Name} is home. You surface into focus.` when a person entity with the Zen Default Family label has state `home`.

Essence must contain at minimum:

```yaml
jacket:
  persona:
    voice:
      register: "<string>"
jacket:
  wake_scene:
    intro: "<string>"
```

Missing wake_scene → dull startup. Missing persona voice → inconsistent behavior.


---

🔧 Developer Requirements Summary

| Requirement | Must Have? | Provided By |
|-------------|------------|-------------|
| Zen AI Cabinet | ✔️ | User |
| zenai_essence block (three-layer or legacy) | ✔️ | User |
| jacket.name or identity.name | ✔️ | User |
| core.id or identity.guid | ✔️ | User |
| Zen System Cabinet | ✔️ | User |
| Purpose / Directives / Cortex drawers | ✔️ | User |
| Zen Default Household Cabinet | optional | User |
| Zen Squirrel entity | optional | User |
| Dojo/Kata cabinets | optional but recommended | User |
| input_boolean.zen_flynn_override | auto-created | flynn.yaml |
| zen_identity_manifest drawer | auto-built | Scheduler / Identity tool |


---

☯️ Philosophy

ZenOS-AI is built on:

explicit identity

explicit memory

explicit structure

deterministic loading

transparency

trust


The template engine is the bridge between raw sensor state and a living agentic persona.

### The other macros

These are the remaining macros in `zen_os_1.jinja`. `render_prompt` calls most of them to build the boot prompt. Every one returns text, and the ones that return data return JSON text, so a caller reads it with `from_json`.

**Prompt sections** (called by `render_prompt`)

| Macro | What it returns |
|---|---|
| `prompt_header(ai_user, identity_block)` | The header: `aiuser`, `OS` (the OS version, release tag and Cortex), the three health states, and the live `Model`, `Provider` and `Integration` from `agent_context_loader`. `SUPER_Mode` and `NANO_Mode` are fixed at `off`. With no `ai_user` it returns the anonymous lobby header instead. When an identity block is passed, only its name, entity id, guid and cabinet are carried. |
| `agent_context_loader()` | The conversation or AI Task entity named in `input_text.zenos_conversation_agent`, as `entity_id`, `integration`, `model` and `provider`. Anything Home Assistant can't tell it comes back as `unspecified`. |
| `root_index()` | The compact label index, read from the `_compact_index` drawer of the household cabinet. It gives the label slugs (minus the ones in `compact_index_exclude`) and `stale: true` when the index is older than 600 seconds. If the index has never been built it falls back to the raw label list with `mode: fallback` and says to run `zen_dojotools_index mode=build_compact_index`. It can't rebuild the index itself. |
| `index_loader()` | A shim that calls `root_index()`, kept for old callers. Use `root_index()`. |
| `dojo_loader()` | The Dojo section: one row per component drawer, each with its Kata signal (see `zen_drawer`), plus the Dojo's `kung_fu` branch and version when it knows them and the `zen_summary` digest with its age (`stale` after 180 minutes) and the `home_overview` block. A component that is turned off, or whose `meta.requires` certification the responsible agent doesn't hold, stays out. System-reserved drawers are skipped. A label description shared by several drawers is stated once. |
| `zen_drawer(drawer, value, kata_cab, desc, kata_ts)` | One `dojo_loader` row: the drawer `id` and its `kata` signal (`urgency`, and `attention`, which collapses to `nominal` below urgency 4). A drawer with no Kata yet carries `unobserved: true`, and a Kata older than 24 hours carries `stale_h`. `enabled`, `friendly_name`, `label` and `description` appear only when they add something to the id. |
| `dojo_kungfu_meta(dojo)` | `version` and `branch` from the Dojo's `kung_fu` drawer, or `unknown` for both. |
| `compact_overview()` | The lean house snapshot: `home_mode` and the security, guest, entertainment, vacation, quiet-hours and work-hours flags, plus the per-room states, all read from `sensor.home_overview`. Full per-room depth stays in Room Manager. |
| `agent_queue_inject()` | The AGENT QUEUE block: tickets waiting for the active persona in the household cabinet's `_zen_agent_queue_<name>` drawer, with the calls to read, acknowledge one or acknowledge all. It renders nothing when the queue is empty or missing. |
| `console_check_bridge(idcard)` | One line in the persona's voice that glances at their console and reports how many alerts are flagged and how many queue items wait. It renders nothing when both are zero. |
| `priority_inject_message()` | The most urgent unexpired entry from the `_zen_priority_inject` drawer whose `display` is `tool_response` or `both`, as `class`, `message` and `urgency`, or `None`. An entry with a missing or timezone-less `expires` is skipped, never an error. Use it as a bare leaf (`system_message: "{{ priority_inject_message() }}"`), not through `{% set %}`. |
| `system_cabinet_drawers_raw()` | The System Cabinet's `purpose`, `directives` and `cortex` drawers as `system_prompt`, `system_directives` and `system_cortex`, with `status` `ok` or `missing_system_cabinet`. |

**Identity and wake**

| Macro | What it returns |
|---|---|
| `identity_cab_to_id_card(cabinet)` | The id card for an AI user cabinet (a mapping or its JSON): `identity` (name, entity id, guid, cabinet, `type: ai_persona`, labels, identity hash), the cabinet and its essence, the ACL, and the `squirrel` flag from `input_boolean.zen_squirrel`. Errors come back as `invalid_input`, `invalid_cabinet` or `identity_unresolvable` (the cabinet's owner can't be turned into a person entity). |
| `identity_redact(identity_block, squirrel_mode)` | The identity block as JSON, with the guid, identity hash and cabinet set to null when `squirrel_mode` is true. Nothing in this repository calls it yet. |
| `classify(my_labels)` | The cabinet type for a list of labels: `ai_user`, `user`, `default_family`, `default_household`, `family`, `household`, `system`, `dojo`, `history`, `kata`, `scratchpad`, `prime`, `head_of_household`, `root`, or `unknown`. The first match wins, in that order. |
| `essence_defaults()` | The default essence (the legacy schema) as JSON: a calm, warm persona with a favorite chair, lo-fi music and a companion. Flynn and `normalize_essence` start from it. |
| `render_wake_from_essence(essence)` | The wake narrative. A three-layer essence (`core` and `jacket`) gets a scene built from its name, title, appearance, companion, environment and first lineage line, with pronouns from `persona_pronouns`. A legacy essence goes through `normalize_essence` and the default story. |
| `logon_prompt(ai_entity)` | The login banner: `<persona>@<household>:\> ~LOGIN~`, the handshake line with the ZenOS version, then `~WAKE~`. The names come from the household's `household_name` drawer and `input_text.zenos_persona_name`, lowercase with spaces removed. |

**Health**

| Macro | What it returns |
|---|---|
| `zen_health_block()` | The label, cabinet and Monastery health states, found by their `zen_health` label. Nothing in this repository calls it. |
| `zen_health_status()` | `healthy` or `unhealthy` from the same three states. Nothing in this repository calls it. |

`zen_health_block` renders its answer as a Python dictionary, not JSON, so `zen_health_status` can't parse it. Use `prompt_header`'s three health fields or the health sensors directly.

---

If essence is the soul,
the cabinet is the brain,
the dojo is the skillset,
and the Monastery is the reasoning,
then zen_os_1.jinja is the spine that connects them.
