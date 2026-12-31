# **Zen DojoTools Query (ZQ-1)**

### **Deterministic Entity Selector for Home Assistant**

**Ships in:** `dojotools_index.yaml`, with the Index tool
**Namespace:** `script.zen_dojotools_query`
**Icon:** `mdi:filter-cog`

---


> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).
# 🧠 Overview

**ZQ-1** is the foundational **deterministic entity filtering engine** used throughout Project Friday.
It acts like a **database WHERE clause** for Home Assistant devices.

It consumes:

* a **base set** of entities (optional)
* a **JSON filter dictionary**
* and produces a **clean, stable JSON array of entity_ids**

Every filtering step is:

* **strict**
* **logical AND**
* **non-expanding** (except domain auto-build)
* **predictable**
* **safe** (no template crashes)
* **idempotent** (same input → same output)

This makes ZQ-1 the “primitive” that higher-level DojoTools rely on, including:

* **Index**
* **Summarizers**
* **Fusion models**
* **Drift detection**
* **RoomState logic**
* **Kata generation**
* **Automation reasoning**

---

# 🎯 Purpose

ZQ-1 gives Friday and the Monastery a **guaranteed-correct, deterministic, reproducible method** for selecting entities in a complex Home Assistant environment.

It ensures:

* No guessing
* No implicit expansions
* No hallucinatory label resolution
* No surprises in output
* Full safety during template runtime

This becomes the “trust anchor” for all higher reasoning.

---

# 🔧 Core Behavior

ZQ-1’s behavior is governed by three simple rules:

### **1. If you provide `target_entities`:**

ZQ-1 will filter **only** that list.

### **2. If `target_entities` is empty AND a `domain` is provided:**

ZQ-1 automatically constructs the starter list from:

```
states[domain] → map(attribute='entity_id')
```

### **3. If both are empty:**

Result is an **empty set**.

**No other logic expands the list. Ever.**

---

# 🧩 Inputs / Fields

```yaml
mode:              # "help" or "query"
log_result:        # boolean — write filter + baselist + result to logbook
emit_event:        # boolean — emit structured zen_event
target_entities:   # optional list of entity_ids
filter_json:       # required JSON dict describing ZQ-1 filters
output_fields:     # reserved, does nothing: Query returns entity ids only
dry_run:           # count and size estimate, without the list
consent_enforced:  # apply location consent to calls no user started (user calls always do)
```

### Mode Behavior

| Mode    | Description                                                       |
| ------- | ----------------------------------------------------------------- |
| `help`  | Returns a full JSON specification (schema, examples, philosophy). |
| `query` | Executes filtering pipeline and returns JSON array of entities.   |

---

# 🧬 Filter JSON Specification

*(Authoritative — ZQ-1 Schema)*

Your `filter_json` must be a **valid JSON object** containing any of these optional fields:

```yaml
domain:             # "light" → restrict or auto-build
label:              # "kitchen" → intersection with label_entities()
area:               # "office" → resolves via area_id() / area_entities()
device_id:          # "abcd1234" → device_entities()
device_class:       # "temperature"

state_equals:       # string — exact match
include_states:     # list[string]
exclude_states:     # list[string]

numeric_above:      # float threshold
numeric_below:      # float threshold

regex:              # string, matched against STATE STRING
entity_id_regex:    # regex_search() against entity_id — SEED if pipe empty, FILTER if pipe has content
friendly_name_regex: # regex_search() against the display name: friendly_name while HA sets it, else device name + entity name. SEED or FILTER. Use (?i) prefix for case-insensitive.
entity_name_regex:  # regex_search() against the entity's own name only (entity_name()). SEED or FILTER. (2026.11.0)
device_name_regex:  # regex_search() against the device's effective name (device_name()). No device, no match. SEED or FILTER. (2026.11.0)

shortcuts:
  numeric:          # require numeric state
  stats:            # require state_class
  temp:             # device_class == temperature
  humidity:         # device_class == humidity
  power:            # device_class == power
  energy:           # device_class == energy
  water:            # device_class == moisture
  binary:           # domain must be binary_sensor
  stats_eligible:   # numeric + state_class + uom + not disabled

sort:
  by:               # "entity_id" | "state" | "name"
  order:            # "asc" | "desc"
```

### All filters apply with **logical AND**.

There is no OR logic — run multiple queries if needed.

---

# ⚙ Execution Pipeline

ZQ-1 executes filters in deterministic order:

```
1. Normalize target_entities
2. Domain auto-build (optional)
3. Filter: domain
4. Filter: label
5. Filter: area
6. Filter: device_id
7. Filter: device_class
8. Filter: state_equals
9. Filter: include_states
10. Filter: exclude_states
10b. Filter: entity_id_regex (SEED if pipe empty, FILTER if not)
10c. Filter: friendly_name_regex (SEED if pipe empty, FILTER if not)
10d. Filter: entity_name_regex / device_name_regex (SEED if pipe empty, FILTER if not)
11. Filter: numeric_above / numeric_below
12. Filter: regex (state string)
13. Filter: shortcuts (all must match)
14. Sort (optional)
```

No step expands results except *domain auto-build*.

---

# 🛡 Error Handling (Guaranteed)

ZQ-1 **never throws** a template error.

All failures become safe behavior:

* invalid float → entity dropped
* missing attribute → dropped
* regex on non-string → dropped
* unknown area/label/device → intersection with empty
* malformed JSON → `{}`
* unknown keys → ignored

This ensures Friday can call ZQ-1 even in uncertain or partial state conditions.

---

# 📤 Return Value

Always returns a JSON object:

```json
{
  "status": "ok",
  "domain": "light",
  "baselist": ["light.kitchen_main", ...],
  "result": "[\"light.kitchen_main\", \"light.table_lamp\"]"
}
```

Internally, `result` is a JSON array encoded as a string.

---

# 🧪 Example Filters

### **Find all lights that are on**

```json
{"domain":"light","state_equals":"on"}
```

---

### **Binary motion sensors in the living room**

```json
{"area":"living room","shortcuts":{"binary":true}}
```

---

### **Temperature sensors above 78°F**

```json
{"shortcuts":{"temp":true}, "numeric_above":78}
```

---

### **Laundry power draw spike**

```json
{"label":"laundry","shortcuts":{"power":true},"numeric_above":500}
```

---

### **Stats-eligible devices in the kitchen**

```json
{"area":"kitchen","shortcuts":{"stats_eligible":true}}
```

---

# 🧭 Usage Instructions

1. Construct a JSON filter object.
2. Run:

```yaml
action: script.zen_dojotools_query
data:
  mode: query
  filter_json: '{"domain":"light","state_equals":"on"}'
```

3. Provide `target_entities` if you want to limit the base set.
4. If you want domain auto-build, leave `target_entities` empty.
5. Use shortcuts whenever possible (optimized path).
6. Treat output as authoritative.
7. ZQ-1 is stateless and idempotent — safe for loops, cycles, and Monastery calls.

---

# 🧱 Position in the DojoTools Architecture

ZQ-1 forms the **ground truth entity selection layer** beneath:

* HyperIndex
* Summarizers
* Fusion
* Drift Analysis
* Reasoning Tools
* Kata Generation
* RoomState Subconscious

Everything that needs a clean, correct, non-hallucinatory device list starts with ZQ-1.

---

# 🔚 Summary

ZQ-1 is:

* deterministic
* safe
* explicit
* non-expanding (except domain auto-build)
* AND-composed
* optimized
* the “truth engine” for entity selection

It is one of the most critical primitives in Project Friday’s internal reasoning stack.

---

## Version History

| Version | Change |
|---|---|
| 5.2.0 | ZQ-1 4.10.0: `entity_name_regex` and `device_name_regex`. `friendly_name_regex` keeps its meaning and matches the device name + entity name once HA stops setting `friendly_name`. |
| 4.5.7 | `friendly_name_regex` filter — `regex_search()` against `friendly_name` attribute; SEED or FILTER mode |
| 4.6.0 | `entity_id_regex` filter — `regex_search()` against entity_id; SEED or FILTER mode. `regex` corrected to use `regex_search()`. `stats_eligible` shortcut added. |
| 4.5.0 | `output_fields` param added (reserved, no-op) — field shaping reserved for future release |
| 4.5.0 | GA release |
