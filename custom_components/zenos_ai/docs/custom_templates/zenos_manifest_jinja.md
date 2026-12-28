# zenos_manifest.jinja — Shared Manifest Macro Library

**Version:** 1.0.0 (ZenOS-AI 2026.9.0)
**File:** `custom_templates/zenos_ai/zenos_manifest.jinja`
**Status:** New in 2026.7.0. Required for all Level 1+ manifest-compliant tools.

---

## Purpose

`zenos_manifest.jinja` provides the single shared macro that all DojoTools, Sutras, Roots, and AdminTools call to build their `tool_manifest` response. Every compliant tool self-describes — its identity, health, labels it consumes, what it returns, and where it sits in the OS.

Before this library, each tool hand-rolled its own manifest JSON, leading to field drift and schema inconsistency. This macro is the canonical source: add a field here and it propagates to every compliant tool automatically.

---

## Import

```jinja
{%- import 'zenos_ai/zenos_manifest.jinja' as MF -%}
```

Import once at the top of the script's variables step. Do not import inside loops.

---

## Compliance Levels

| Level | Minimum fields | Description |
|-------|---------------|-------------|
| 0 | none | No manifest mode — tolerated, recorded as `compliant: false` |
| 1 | `tool`, `display_name`, `tier`, `version` | Min viable self-description |
| 2 | Level 1 + `health`, `required_labels`, `optional_labels`, lens fields | Full struct |
| 3 | Level 2 + `icon`, `color` | UI styling hints for autotag and dashboard |

---

## `MF.tool_manifest()` — Parameter Reference

```jinja
{{ MF.tool_manifest(
    tool,
    display_name,
    tier,
    version,
    health=None,
    required_labels=None,
    optional_labels=None,
    schema_version='1.0.0',
    consumes=None,
    returns=None,
    failure_policy=None,
    content_policy=None,
    risk_class=None,
    security_act=None,
    modes=None,
    limitations=None,
    evidence_shape=None,
    children=None,
    icon=None,
    color=None,
    managed=None,
    lens_provider=None,
    stack=None,
    mcp_exposed=None,
    self_repair=None,
    audit=None,
    inference=None,
    caller_token=''
) }}
```

### Required parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `tool` | string | Canonical script entity name (e.g., `zen_dojotools_servicedesk`) |
| `display_name` | string | Human-readable tool name (e.g., `Service Desk / Zammad`) |
| `tier` | string | Tool tier — one of `dojotools`, `sutra`, `root`, `admintools` |
| `version` | string | Tool's own semver string (e.g., `0.3.1`) |

### Optional parameters — identity and health

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `health` | mapping | `{'configured': false, 'status': 'unknown', 'notes': ['health not reported']}` | Health block. Must be a mapping with at minimum `configured` (bool) and `status` (string). `notes` is an optional list of strings. |
| `schema_version` | string | `'1.0.0'` | Manifest schema version. Do not change unless the schema itself is versioned. |
| `summary` | string | `None` | What the tool is for, in one line (2026.11.0). Plain ASCII, at most 64 characters; anything longer is cut at a word with `...`. [`help mode=directory`](../scripts/zen_dojotools_utilities_readme.md#paging-the-directory) lists it next to each tool, falling back to `display_name`. A template can't read a script's YAML `description:`, so `summary` is the short form of it: change one, check the other. Reported only when set. Every tool the directory lists sets one. |

### Optional parameters — label contract (lens fields)

These fields are merged into the output at the top level alongside the base identity fields.

| Parameter | Type | Description |
|-----------|------|-------------|
| `required_labels` | list of strings | HA labels this tool requires to function. Omit or pass `None` to suppress. |
| `optional_labels` | list of strings | HA labels this tool uses when present but does not require. |
| `consumes` | list of strings | Semantic input types this tool accepts (e.g., `['label', 'person']`). |
| `returns` | list of strings | Semantic output types this tool produces (e.g., `['ticket_evidence']`). |
| `failure_policy` | any | Describes how the tool behaves on failure. Free-form — string or mapping. |
| `content_policy` | any | Content restrictions or audience rules. |
| `risk_class` | any | Risk classification for this tool's operations. |
| `security_act` | any | Security action or permission requirement. |
| `modes` | list or mapping | Supported operating modes. |
| `limitations` | list or any | Known limitations or constraints. |
| `evidence_shape` | any | Schema description of what the tool writes as evidence. |
| `children` | list | Child tool names for composite/router tools. Must be a sequence. |

### Optional parameters — deployment and Lens Bus

| Parameter | Type | Description |
|-----------|------|-------------|
| `managed` | any | Deployment manager identifier (e.g., `"zenos_ai"` for OS-managed tools). Only emitted when passed. |
| `lens_provider` | bool | `true` if this tool participates in Lens Bus evidence routing. Only emitted when passed. |
| `stack` | string | Stack key this tool registers under in the Lens Bus (e.g., `"firefly_iii"`). Only emitted when passed. |
| `mcp_exposed` | bool | `true` if this tool is exposed to the conversation agent via MCP. Only emitted when passed. |
| `self_repair` | bool | `true` if this tool supports self-repair / auto-remediation on failure. Only emitted when passed. |

### Optional parameters — UI hints (Level 3)

| Parameter | Type | Description |
|-----------|------|-------------|
| `icon` | string | MDI icon string (e.g., `mdi:ticket-outline`). Must be a string or omitted. |
| `color` | string | Color name for dashboard/autotag styling (e.g., `indigo`). Must be a string or omitted. |

### Optional parameters — audit and inference (2026.9.0)

| Parameter | Type | Description |
|-----------|------|-------------|
| `audit` | mapping | Opt-in, describes an audit entry only — the macro cannot emit actions. The calling script must persist it itself (e.g. via `script.zen_dojotools_event_emitter`), same pattern as `essence_signed` events in `dojotools_profile.yaml`. Only merged in when a mapping is passed. |
| `inference` | mapping | Declaration only, e.g. `{'calls_inference': true, 'ai_task_type': 'summarize'}`. Set on any tool that itself invokes `ai_task`/an LLM. Combined over the false-shaped default (see below) — a partial dict overriding only the keys it needs is fine. Omit entirely for a non-inference tool; the macro still emits the full `inference{}` block with the false-shaped default automatically. |

### `inference` — always reported (2026-08-18)

Unlike `audit`, `inference` is **not** opt-in — every `tool_manifest()` call now returns an `inference{}` block, whether or not the caller passes one. Non-declaring tools get this default automatically:

```json
{
  "calls_inference": false,
  "ai_task_type": null,
  "requires_capabilities": [],
  "est_tokens_in": 0,
  "est_tokens_out": 0
}
```

A tool that itself calls `ai_task.*` passes `inference={...}` to override just the keys it needs — the passed mapping is combined over these defaults, not swapped in wholesale. Fields:

| Key | Description |
|-----|-------------|
| `calls_inference` | `true` if this tool ever calls `ai_task`/an LLM itself. |
| `ai_task_type` | What kind, e.g. `'summarize'`/`'generate'`/`'classify'`/`'extract'`. |
| `requires_capabilities` | List, e.g. `['image_understanding', 'tool_use', 'structured_output']` — whatever the underlying `ai_task` call needs. |
| `est_tokens_in` / `est_tokens_out` | Rough per-run estimate, for capacity planning. Not measured or enforced — a declared estimate only. |

Real `ai_task.*` callers were swept 2026-08-18 and now correctly declare `inference`: `ninja_summarizer`, `supersummary`, `zenzork` (`ai_task.generate_data`), `camera` (`ai_task.generate_data` — `image_understanding`/`structured_output` depending on the `structure` param), and `generate_image` (`ai_task.generate_image` — `image_generation`). `systemtools`/`zenos_agent_health` reference `ai_task.*` too, but only for entity-picker plumbing — they correctly do **not** declare `calls_inference: true`.

### Optional parameters — runtime

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `caller_token` | string | `''` | Passed through from the calling script's `caller_token` variable. Used for tracing. |

### Optional parameters — summarizer seeds (2026.11.0)

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `seed_modes` | list | `None` | The read modes the Ninja summarizer may seed a run with, each `'mode'` or `'mode:case'` (Finance declares `run:budget_summary` rather than every `run` case). Reported only when declared. A tool that declares none can't be a seed, except through the old seed whitelist until 2026.12. |

A cert in `certs_required` may also carry `st_ok`: the pipeline stage letters it allows (default `i`, interactive only). `a`, `act` and `emit` mean `e`. `cert_audit` merges them across declarers into the catalog. See [Stages](../getting_started/security_certification_manual.md#64-stages).

---

## Missing-Label Detection (always computed, 2026.9.0)

Unlike every other field above, `missing_required_labels` and `missing_optional_labels` are **not parameters** — they're always computed and returned automatically, checking each tool's own `required_labels`/`optional_labels` (as passed to this same call) against the live label registry (`labels()`). Read-only, no caller action needed. This is the field `zen_dojotools_manifest mode=label_audit` and `mode=repair` aggregate across every tool to build a system-wide label-gap scan (with optional auto-create remediation under `mode=repair` — see that tool's own docs).

---

## OS Version Fields (auto-injected)

The macro injects the following fields automatically at render time. Callers do not set these. The OS version comes from `os_version()` in `zen_os_1.jinja`, never from the cabinet. The cortex fields come from the `os_release` drawer in `sensor.zen_system_cabinet_resolved`, which records the cortex text that was actually loaded.

| Field | Source |
|-------|--------|
| `os_version` | `os_version().version` |
| `os_tag` | `os_version().tag` + `tag_number` |
| `cortex` | `os_release.cortex` |
| `cortex_codename` | `os_release.cortex_codename` |
| `os_release` | `cortex`, `cortex_codename` and `pressed_at` from the drawer, nothing else. A drawer pressed by cortex 45 or earlier also holds a stale list of component versions, which is dropped. |

If the system cabinet is unavailable, these fields default to `'unknown'` or `{}` — the manifest still renders.

---

## Output Format

The macro returns a single-line JSON string. After `| from_json`, the structure is:

```json
{
  "status": "success",
  "tool": "zen_dojotools_servicedesk",
  "display_name": "Service Desk / Zammad",
  "tier": "dojotools",
  "version": "0.3.1",
  "schema_version": "1.0.0",
  "health": {
    "configured": true,
    "status": "ok",
    "notes": []
  },
  "required_labels": ["service_desk"],
  "optional_labels": ["zammad", "tickets", "fulfillment"],
  "missing_required_labels": [],
  "missing_optional_labels": [],
  "icon": "mdi:ticket-outline",
  "color": "indigo",
  "os_version": "2026.8.0",
  "os_tag": "Neo",
  "cortex": "claude-sonnet-4-5",
  "cortex_codename": "Nyx",
  "os_release": { "..." : "..." },
  "inference": {
    "calls_inference": false,
    "ai_task_type": null,
    "requires_capabilities": [],
    "est_tokens_in": 0,
    "est_tokens_out": 0
  },
  "caller_token": "",
  "consumes": ["label", "person"],
  "returns": ["ticket_evidence"]
}
```

Lens fields (`consumes`, `returns`, `failure_policy`, etc.) are only present when passed. Absent fields are not emitted as `null` — they are omitted entirely.

---

## `MF.tool_roots_reply(manifest_json, about)` — Bare-Call Answer

A tool's answer to a bare call (no mode, no input). It reuses the tool's own `tool_manifest`: the question-word keys of its `modes` map (`who`, `what`, `when`, `where`, `where_room`, `route`, `emergency`, `why`, `how`, `relate`, `labels`, `belongs`, `may`, `knowledge`, `read`, `find`) are its roots, each mapped to a real mode (a key whose value is a description rather than a mode name is its own mode). Small on purpose: the global question-word map is on the agent's Roots line, so it isn't repeated here.

- **A tool that declares roots** answers `{status: ok, mode: roots, tool, about, roots, more}`, where `more` points to `mode=help` for every mode and its fields.
- **Any other tool** answers `{status: help, mode: help, tool, about, modes, more}`: help, never an action. Nothing runs without a mode.

`about` is a short label for the answer; when empty the manifest's `display_name` is used for the help form.

---

## Usage Example

Minimal Level 1 call from a tool's `tool_manifest` mode branch:

```jinja
{%- import 'zenos_ai/zenos_manifest.jinja' as MF -%}
{{ MF.tool_manifest(
    tool='zen_dojotools_mynewtool',
    display_name='My New Tool',
    tier='dojotools',
    version='1.0.0'
) }}
```

Full Level 3 call:

```jinja
{%- import 'zenos_ai/zenos_manifest.jinja' as MF -%}
{{ MF.tool_manifest(
    tool='zen_dojotools_servicedesk',
    display_name='Service Desk / Zammad',
    tier='dojotools',
    version='0.3.1',
    health={'configured': true, 'status': 'ok', 'notes': []},
    required_labels=['service_desk'],
    optional_labels=['zammad', 'tickets', 'fulfillment'],
    consumes=['label', 'person'],
    returns=['ticket_evidence'],
    icon='mdi:ticket-outline',
    color='indigo'
) }}
```

In practice, a tool exposes a `tool_manifest` mode branch in its `choose` block:

```yaml
- conditions:
    - condition: template
      value_template: "{{ mode == 'tool_manifest' }}"
  sequence:
    - variables:
        manifest: >
          {%- import 'zenos_ai/zenos_manifest.jinja' as MF -%}
          {{ MF.tool_manifest(
              tool='zen_dojotools_mynewtool',
              display_name='My New Tool',
              tier='dojotools',
              version='1.0.0',
              health=health_check,
              required_labels=['my_label'],
              consumes=['label'],
              returns=['my_evidence']
          ) }}
    - stop: "manifest"
      response_variable: manifest
```

---

## Notes and Constraints

- The macro always returns `"status": "success"` — it is a descriptor, not an executor. Health failures are reported inside the `health` block, not via a top-level error status.
- `required_labels` and `optional_labels` accept a sequence only. Strings are silently replaced with `[]`.
- `children` accepts a sequence only. Non-sequence values are ignored.
- `icon` and `color` must be strings. Non-string values are emitted as `null`.
- The macro does not validate `tier` values. By convention: `dojotools`, `sutra`, `root`, `admintools`.
- OS release fields are best-effort. If `sensor.zen_system_cabinet_resolved` is unavailable, fields degrade to `'unknown'` — do not treat them as authoritative outside the prompt.

---

→ **[Documentation Hub](../readme.md)**
→ **[zen_os_1.jinja reference](zen_os1_jinja.md)**
→ **[zenos_cabinets.jinja reference](zenos_cabinets_jinja.md)**
