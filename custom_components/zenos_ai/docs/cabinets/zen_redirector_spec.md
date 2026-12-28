ZenOS-AI DojoTools Volume Redirector v2

Overview

Why This Logic Lives In Its Own Automation

The Volume Redirector is intentionally pulled out of FileCabinet and implemented as a standalone automation because it serves two critical architectural purposes:

1. It Is Used By More Than FileCabinet

The redirector is a shared service used by:

FileCabinet

The Zen Library Manifest validator

Any component that needs to read or write cabinet data

Runtime components that need cabinet metadata (e.g., Room Manager, Taskmaster, Trash Trakker, Friday’s internal subsystems)


By isolating the redirector, every subsystem can rely on a single, consistent dispatch point for cabinet-aware operations.

2. Embedding This Into FileCabinet Would Make FileCabinet Brittle

If the redirector logic were baked directly into FileCabinet:

Every change to cabinet routing would require editing FileCabinet’s internal script.

Any user customization (different cabinet layouts, differing entity IDs) would force local forks.

The FileCabinet codebase would balloon with routing logic that does not belong to it.


Separating the redirector keeps FileCabinet clean, stable, and portable.

3. Automations Allow Event-Based Triggering That FileCabinet Cannot Perform

Home Assistant automations:

Can listen to multiple event types.

Can branch routing logic without templating event names (which HA forbids).

Provide a neutral execution environment where brittle elements can be isolated.


FileCabinet cannot do any of this internally — it cannot “listen” for events.

4. The Redirector Is Not a Customization Point

The redirector (automation id `zen_dojotools_volume_redirector`, in `packages/zenos_ai/zenos_cabinets.yaml`) routes the 20 canonical Ring-0 cabinets, and the cabinet entity IDs are fixed in that package. Earlier versions asked users to edit a stub of entity IDs. That is no longer needed or supported:

There is no stub to edit.

All the routing logic stays untouched and safe.

The system is resilient to updates because nothing in it is user-edited.


5. This Architecture Creates a Clean, Stable, and Extensible Path Forward

New subsystems that need cabinet access simply write through FileCabinet (or the admin door), which fires the legacy events. A new canonical cabinet is a change to the cabinet package:

1. Adding its entity ID to the redirector's recognized volumes.


2. Adding a routing block for it.



Nothing else changes.

This separation is deliberate, tested, and absolutely required for long-term maintainability.

Home Assistant has one very sharp edge: event_type: cannot be templated. ever.

This is the entire reason the Redirector exists.

FileCabinet needs to translate generic legacy events like:

set_variable_legacy

remove_variable_legacy

clear_variables_legacy


…into cabinet‑specific event calls, such as:

set_variable_zenos_system_cabinet

remove_variable_zenos_kata_cabinet

clear_variables_zenos_default_household_cabinet


Under normal circumstances, we’d simply template the event name and be done. But because HA forbids templated event names, FileCabinet has no way to dynamically dispatch writes.

The Redirector fills that missing capability. It acts as a translation firewall between legacy calls and cabinet‑aware targets.

It:

Validates the target volume

Confirms manifest identity

Ensures GUID consistency

Determines the correct static event name

Emits telemetry

And only then fires the cabinet‑specific write


Without this layer, FileCabinet would be forced into brittle, unsafe hardcoding.


---

Purpose

The Volume Redirector provides:

A safe translation layer for legacy variable events.

Manifest-aligned validation of every cabinet.

A single deterministic routing system for set/remove/clear.

Strict protection from misrouted or unsafe writes.

Full telemetry for debugging and observability.



---

Trigger Events

The redirector listens for:

set_variable_legacy

remove_variable_legacy

clear_variables_legacy

dojo_volume_redirector_probe


Legacy events are routed; probe events are inspected but never written.


---

Key Responsibilities

1. Probe Handling – Non‑destructive validation of a cabinet.


2. Manifest Validation – Ensures the cabinet is known, recognized, and correct.


3. Routing – Selects the correct set_variable_<cabinet>, remove_variable_<cabinet> or clear_variables_<cabinet> event.


4. Telemetry – Emits detailed result events for debugging.




---

Manifest Validation Logic

Extracts from the Zen Library Manifest:

Manifest entry

Cabinet metadata

Manifest GUID (authoritative)

Cabinet GUID (advertised by sensor)


If they do not match → guid_mismatch = true. The probe answers `warning` (instead of `ready`) and the routing result reports the mismatch; the mismatch does not by itself stop a routed write.


---

Recognized Volume List

The 20 canonical Ring-0 cabinets (variable name: entity):

vol_system: sensor.zenos_system_cabinet
vol_system_history: sensor.zenos_system_history_cabinet
vol_dojo: sensor.zenos_dojo_cabinet
vol_kata: sensor.zenos_kata_cabinet
vol_history: sensor.zenos_history_cabinet
vol_scratch: sensor.zenos_scratchpad_cabinet
vol_household: sensor.zenos_default_household_cabinet
vol_household_history: sensor.zenos_default_household_history_cabinet
vol_family: sensor.zenos_default_family_cabinet
vol_family_history: sensor.zenos_default_family_history_cabinet
vol_user: sensor.zenos_default_user_cabinet
vol_user_history: sensor.zenos_default_user_history_cabinet
vol_ai_user: sensor.zenos_default_ai_user_cabinet
vol_ai_user_history: sensor.zenos_default_ai_user_history_cabinet
vol_expansion_1 to vol_expansion_5: sensor.zenos_expansion_cabinet_1 to sensor.zenos_expansion_cabinet_5
vol_vault: sensor.zenos_vault_cabinet


---

Canonical Volume Name Mapping

The volume name reported in telemetry is built from the cabinet's device name and entity name (HA naming, 2026.11), falling back to its `friendly_name`, and finally to the entity ID without the `sensor.` prefix when the name is empty or `unknown`/`unavailable`/`none`/`null`. There is no fixed name map.



---

Probe Result Event – dojo_volume_redirector_probe_result

Contains:

status: ready | warning | error

manifest_entry_found

recognized_volume

manifest_guid

cabinet_guid

guid_mismatch

failure_reason


Probe mode allows callers to check correctness without writing anything.


---

Routing Result Event – dojo_volume_redirector_result

Contains:

status: success | error

action: set | remove | clear

event type chosen

volume IDs

key + value length

timestamp option

manifest/cabinet GUIDs

manifest flags

result or failure



---

Default Case

If a volume is valid but no route matches:

status: error
failure: unmatched_volume_route


---

Safety Guarantees

Redirector enforces:

No writes to unknown volumes.

No writes missing keys.

A manifest entry that is not yet populated is a `volume_missing_from_manifest` warning, and the write is allowed so a fresh install can bootstrap.

A GUID mismatch is reported (probe `warning`, `guid_mismatch` in the routing result) and does not itself halt a routed write.

Clear telemetry on every failure.



---

Public Version Notes

All person‑specific and private cabinet references are sanitized for GitHub. Logic remains exact.


---

New in v2: Probe, Hardening & Debug Features

🔍 Probe Mode

A safe “what would happen if…” call.

Returns structured fields:

recognized_volume

manifest_entry_found

manifest_guid vs cabinet_guid

guid_mismatch

failure_reason


Probe mode is heavily used by:

Friday

Kronk

The Monastery

Testing tools



---

🛡️ Hardening

Version 2 introduces significant safety:

GUID validation

Manifest ancestry checks

Strict volume recognition

Early-stop guards on failures


If anything is suspicious → stop, emit telemetry, do not write.


---

🧪 Debug Telemetry

If log_events: true in the triggering event:

The entire transaction is logged

Includes resolved cabinet and routing path

Useful for development and deep troubleshooting



---

Setup Requirements

The redirector does not auto-discover cabinets. It ships with the 20 canonical Ring-0 cabinet entity IDs listed above, and nothing needs to be configured.

1. Cabinet Entity IDs Are Fixed

Example:

vol_kata: sensor.zenos_kata_cabinet

The cabinet sensors in `zenos_cabinets.yaml` use these IDs. A cabinet that is not one of the 20 is answered `volume_not_recognized`.


---

2. Ensure Correct Cabinet Event Handlers Exist

Each cabinet must expose three event handlers, and they must match exactly the trio the redirector fires:

set_variable_<cabinet_slug>
remove_variable_<cabinet_slug>
clear_variables_<cabinet_slug>

where the slug is the cabinet's name, for example `zenos_kata_cabinet` or `zenos_expansion_cabinet_1`. These event names are listened for by the cabinet's Fes Trigger Sensor in `zenos_cabinets.yaml`, and the redirector depends on them. A clear is sent with `confirm: true`; an unconfirmed clear is dropped by the cabinet.

If you’re unsure what your cabinet exposes, refer to: Fes Trigger Sensor Documentation → “Cabinet Event Handler Requirements”

That guide explains how to:

Identify each cabinet’s slug

Verify the exposed events

Confirm the expected handlers exist


If these handlers are missing or mismatched, you will see failures such as:

unmatched_volume_route

volume_not_recognized


This is intentional — the redirector refuses to guess and protects data integrity.


---

3. What Happens If Something Is Missing

You may see:

volume_not_recognized

volume_missing_from_manifest

unmatched_volume_route

guid_mismatch


These failures are intentional — they protect your data.


---

Conclusion

The ZenOS-AI DojoTools Volume Redirector v2 exists because Home Assistant has sharp edges, cabinets need protection, and FileCabinet deserves to stay elegant instead of becoming a lumbering event-router goblin.

This module serves as the universal, authoritative router for all cabinet-bound writes — legacy, agent, subsystem, and system-level. It:

Prevents accidental or unsafe writes

Maintains manifest and GUID integrity

Provides centralized observability

Keeps FileCabinet lean and maintainable

Ensures every agent and subsystem writes exactly where it should


By isolating routing into a standalone automation, we give developers and end‑users a safe, extensible, future-proof foundation. Adding a cabinet? Easy. Adding a new subsystem that needs cabinet access? Even easier.

For deeper details, examples, or to extend this functionality, see:

Zen Library Manifest Spec

Fes Trigger Sensors Guide

FileCabinet v3 Architecture Notes

ZenOS-AI Kata & Cabinet Design Guide


This redirector is the glue that makes the whole Cabinet ecosystem coherent. Treat it with respect, keep the entity IDs updated, and it will quietly run your world. 