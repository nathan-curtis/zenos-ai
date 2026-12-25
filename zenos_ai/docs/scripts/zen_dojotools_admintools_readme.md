# Zen DojoTools AdminTools

> **2027.1.0:** each AdminTools script now lives in its own file, `dojotools_admintools_<tool>.yaml`, and the combined `dojotools_admintools.yaml` is gone. Scripts, entity ids and modes are unchanged. If you copy files by hand, remove the old one, or every script is defined twice.

**Script versions** (per-script `tool_manifest`, canonical): `reset_template` 5.2.1 · `reset_labels` 1.1.1 · `cabinetadmin` 4.10.1 · `cabinetadmin_factory` 1.1.1 · `prompt_loader` 50.0 (5.21.5) · `run_repair` 5.2.1.

*Ring-2 administrative tools: component registration, cabinet repair, template management, and prompt configuration*

---

> **Response envelope (2026.10.0):** `zen_admintools_reset_template`, `zen_admintools_reset_labels`, `zen_admintools_cabinetadmin`, `zen_admintools_cabinetadmin_factory`, `zen_admintools_prompt_loader`, and `zen_admintools_run_repair` return the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

AdminTools is the **Ring-2 administrative layer** of ZenOS-AI. It handles tasks that fall outside normal runtime behavior: repairing cabinets, pressing schema templates, and loading the AI's identity substrate.

**All tools in this module are admin-only — not MCP-exposed.** They are not accessible to the AI agent and should not be called by Friday during normal operation. Run them via HA Developer Tools → Services.

For KFC component registration (writing Dojo drawers), use `zen_dojotools_scribe` — it is a DojoTools script, **MCP-exposed**, and the correct tool for both Friday and operators.

---

## Scripts in This Module

| Script | Version | MCP-Exposed | Purpose |
|---|---|---|---|
| `zen_admintools_reset_template` | 5.2.0 | **No** | Press zen_template and kfc_template into cabinets |
| `zen_admintools_reset_labels` | 1.1.0 | No | Nuclear: delete all zen_ labels and assignments, trigger Flynn rebuild. Label delete cert and a live ack on every call |
| `zen_admintools_cabinetadmin` | 4.10.0 | No | Inspect, restore, reset, hammer, init, repair_volumeinfo, or reset_all (every cabinet and label, or the Ring-0 cabinets) |
| `zen_admintools_cabinetadmin_factory` | 1.x | No | Factory-stamp or repair a cabinet's VolumeInfo drawer |
| `zen_admintools_kfc_migration_press` | 1.1.0 | No | One-time migration: seed scheduling fields into KFC drawers |
| `zen_admintools_prompt_loader` | 50.0 | No (never exposed) | Load versioned Cortex, Directives, and Purpose (v50 = True North (default/latest), v49 and v48 = True North; v46 retired). Also manages `zen_summarizer_act_whitelist`, `zen_summarizer_seed_whitelist`, and `fc_mount_callout_whitelist` via `mode=whitelist`, the FileCabinet lock via `mode=fc_acl_mode`, and the read-cert switch via `mode=seed_cert_mode` (both console only). Declares `never_expose`: it is never exposed to the agent. |
| `zen_admintools_run_repair` | 5.2.0 | **No** | Human-confirmed passthrough to identity `acl_migrate` (the one repair action) |

> **KFC registration:** `zen_dojotools_kungfu_writer` has been removed. Use `zen_dojotools_scribe` — see `dojotools_scribe.yaml` for full documentation.

---

## zen_admintools_reset_template

Presses the `zen_template` seed into the Kata cabinet and the `kfc_template` seed into the Dojo cabinet.

Called automatically by **Flynn gate-3** if the templates are missing at boot. Can be re-run manually if templates become corrupted — it is fully idempotent.

**Not MCP-exposed.** Run via HA Developer Tools → Services, or trigger Flynn's gate-3 check.

### Behavior

- Reads the Kata cabinet and Dojo cabinet (resolved via labels `zen_summary,zen,summary` and `kfc,dojo,zen`)
- If `zen_template` or `kata_template` is absent from the Kata cabinet, or carries an older schema version → writes its seed template
- If `kfc_template` is absent from the Dojo cabinet → writes seed template
- Each seed is written with `mode: upsert` and `write_mode: replace`, so it creates a drawer that doesn't exist yet (5.1.2; before that the write was an update, which does nothing on a missing drawer, so a fresh install never got its templates)
- Uses `force_action: true` — will overwrite if explicitly needed

### When to Use

- After a fresh install if `sensor.zen_agent_health` reports a schema-related error
- If the `kfc_template` drawer in the Dojo appears corrupted or empty
- If Flynn's gate-3 fires a `dojo_loaded: warn` event

---

## zen_admintools_reset_labels

⚠️ **NUCLEAR** — deletes all `zen_` labels and all their entity assignments. No undo.

Use this when label IDs are corrupt, have wrong names, or you need a full label reinstall. For wiping assignments only (labels survive), use `zen_dojotools_labels` with `action_type: reset` instead.

**Not MCP-exposed.** Admin use only. Needs `zenos.registry.label_lifecycle_control` at level 2, and asks the household admin for a live yes on every call (the console override stands in). Not granted answers `status: denied`.

### What It Does

1. Untags all entities from every label with a `zen_` ID
2. Deletes every `zen_` label (`zen_*` IDs only — non-zen labels are never touched)
3. Fires `zen_resolver_refresh` so resolver sensors re-evaluate immediately

Flynn re-engages automatically: `zen_label_health` flips to `critical` → Stepgate Sentinel fires → Gate 0 recreates labels → Gate 1 re-assigns. No HA restart required (HA 2024.x+ propagates label creation live).

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `confirm` | boolean | `false` | Must be `true` — refuses without it |

### Full Nuclear Reset

To completely rebuild from scratch (cabinets + labels), one call is enough: `zen_admintools_cabinetadmin` with `mode: reset_all` (default `scope: all`) wipes every cabinet and every `zen_` label, and Flynn rebuilds the install as a fresh one. Run it with `dry_run: true` first. See [reset_all](#reset_all-scope-and-dry-run) below.

**After `reset_all` (scope all):**

1. The wipe finishes, then Home Assistant **restarts by itself** (see below). The call's answer may never arrive, because the restart cuts the connection. The wipe has already completed.
2. After the restart, Flynn rebuilds. It waits out its five-minute warm-up window, so expect the cabinets about five and a half minutes after boot, then the labels, the component providers and the Cortex.
3. Then run setup and onboarding as on a fresh install. Throw the console override and re-request certs, as the wipe cleared them.

---

## zen_admintools_cabinetadmin

Ring-2 cabinet maintenance tool. Provisions new expansion cabinets, inspects cabinet state, recovers broken cabinets, and manages mount state. Also handles Ring-0 system cabinet repair and nuclear resets.

**Not MCP-exposed.** Admin use only. Destructive modes require explicit safety gates — do not bypass them. Run `mode: help` for a full operation guide.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | select | `help` | See modes table below |
| `target_cabinet` | entity (sensor) | — | Cabinet to operate on; leave empty for Ring-0 scope (inspect) or not applicable (mount_status, reset_all) |
| `cab_type` | text | `''` | Cabinet type for `init` and `hammer + confirm_init`. E.g. `AI Data Storage Cabinet`, `AI Household Cabinet` |
| `confirm_action` | boolean | `false` | Required for `init` when target state is `unknown` (no recorder history) |
| `confirm_init` | boolean | `false` | `hammer` only — re-stamp fresh VolumeInfo immediately after wipe. Set `cab_type` accordingly |
| `hammer_ok` | boolean | `false` | Required `true` for `hammer` mode |
| `confirm` | boolean | `false` | Required `true` for `reset_all` |
| `scope` | select | `all` | `reset_all` only. `all`: every cabinet and every `zen_` label. `core`: the Ring-0 cabinets only, labels kept |
| `dry_run` | boolean | `false` | `reset_all` only. List the cabinets and labels it would wipe; write nothing |

### Modes

| Mode | Destructive | Description |
|---|---|---|
| `help` | No | Return structured guide: all modes, when to use, field reference |
| `inspect` | No | Read all drawers on the target cabinet and return their values. Always run before any destructive op |
| `init` | Conditional | Stamp a virgin cabinet with VolumeInfo + GUID. Refuses if already initialized (`good`) or has residue (`potentially_bad` — hammer first). Requires `confirm_action: true` when state is `unknown` |
| `hammer` | **Yes** | Clear all drawers + stamp `_hammered` marker. Set `confirm_init: true` to re-stamp immediately. Requires `hammer_ok: true` |
| `restore` | No | Attempt recovery of a cabinet that lost VolumeInfo after HA restart |
| `reset` | **Yes** | Clear all drawers with no audit marker. Asks for the same per-call live household-admin acknowledgement as `hammer` |
| `mount_status` | No | Return mounted/unmounted state for all `zen_cabinet` entities. No target needed |
| `repair_mount` | No | Force `meta.mounted: true` on a stuck cabinet. Does not touch drawer content |
| `repair_dismount` | No | Force `meta.mounted: false` on a stuck cabinet. Mirror of `repair_mount` |
| `reset_all` | **NUCLEAR** | A true fresh start (`scope: all`, the default) or the Ring-0 cabinets only (`scope: core`), then Flynn rebuilds. `confirm: true` and a live household-admin ack required; `scope: all` also needs the label delete cert. See [reset_all](#reset_all-scope-and-dry-run) |
| `flip_schema_version` | No | Toggle `cab_schema_version` in syscab (0=legacy, 1+=mount-aware). Controls Flynn operating mode |
| `repair_volumeinfo` | No | Targeted repair for a cabinet whose `VolumeInfo` is a JSON string instead of a mapping — parses and rewrites as a proper dict. Also self-heals the missing-header case (cabinet in `init` state with no VolumeInfo at all): stamps a fresh header via `cabinetadmin_factory`, no `hammer`/rearm needed. Skips silently if VolumeInfo is already a valid mapping |

Every write-completing mode (`init`, `hammer`, `flip_schema_version`, `reset_all`, `repair_mount`, `repair_dismount`, and the shared `restore`/`repair_volumeinfo`/legacy `reset` fallthrough) fires `zen_resolver_refresh` on completion — `sensor.zen_cabinet_health` is trigger-based (see [sensors/readme.md](../sensors/readme.md#sensorzen_cabinet_health)) and only recomputes on that event, `zen_health_tick`, or `ha_start`. Read-only modes (`help`, `inspect`, `mount_status`) don't fire it.

`init`, `hammer`, `flip_schema_version`, and the `restore`/`repair_volumeinfo`/legacy-`reset` fallthrough each fire it **twice** — immediately, then again 5 seconds later. The immediate fire alone could race the label registry (sensor recomputes before the write it's reacting to has actually landed in `label_entities()`); the delayed second fire is what actually closes that gap. Still pure event timing, never a `states(entity_id)` read — see the sensor doc for why that boundary matters.

### Init classifier

`init` mode classifies the target before acting:

| Class | Conditions | Action |
|---|---|---|
| `virgin` | No VolumeInfo, no `_label_index`, no `_context`, no non-system drawers, no GUID | Delegate to `cabinetadmin_factory` → stamp |
| `good` | VolumeInfo present + GUID present | Refuse: `already_initialized` |
| `potentially_bad` | Any other residue | Refuse: `repair_required` — hammer first |

`unavailable` state (recorder not yet restored) always blocks init. `unknown` state (no recorder history) blocks unless `confirm_action: true`.

### Ring-0 Cabinets

When `target_cabinet` is empty, all 14 Ring-0 cabinets are targeted:

```
sensor.zenos_system_cabinet
sensor.zenos_system_history_cabinet
sensor.zenos_dojo_cabinet
sensor.zenos_kata_cabinet
sensor.zenos_history_cabinet
sensor.zenos_scratchpad_cabinet
sensor.zenos_default_household_cabinet
sensor.zenos_default_household_history_cabinet
sensor.zenos_default_family_cabinet
sensor.zenos_default_family_history_cabinet
sensor.zenos_default_user_cabinet
sensor.zenos_default_user_history_cabinet
sensor.zenos_default_ai_user_cabinet
sensor.zenos_default_ai_user_history_cabinet
```

### When to Use

- **inspect** — routine health check; see what's in a cabinet without touching it
- **restore** — cabinet appears empty after a crash; stamp a marker to confirm it's mounted
- **reset** — nuke a cabinet's contents cleanly (e.g., clear scratchpad, reset history)
- **hammer** — full wipe with audit trail; last resort before re-init
- **init** — fresh cabinet initialization; sets VolumeInfo metadata
- **reset_all** — full nuclear reset + fires Flynn via `zen_cabinet_health` state change (details below). Does **not** call `reset_template` directly — cabinets are still genuinely virgin at this point, and writing template content into them would make cabinetadmin's own classifier see them as `potentially_bad` instead of `virgin`. Flynn's own gate-3 calls `reset_template` idempotently once cabinets are re-stamped and resolvers are settled. If you want to customize the sequence (skip a cabinet, change order), run the steps individually — that is exactly what `reset_all` orchestrates under the hood.

---

### reset_all: scope and dry run

| | `scope: all` (default) | `scope: core` |
|---|---|---|
| Cabinets | Every cabinet a fresh install wouldn't have: the Ring-0 list, every slot in the health map (the vault and expansions included), and every `zen_cabinet`-labelled cabinet, so your provisioned user and AI user cabinets too | The 14 Ring-0 cabinets only |
| Labels | Every `zen_` label on the house is untagged and deleted, your own included. Flynn recreates only its own | Kept |
| Certs needed | `zenos.system.cabinet_lifecycle_control` and `zenos.registry.label_lifecycle_control` at level 2 | `zenos.system.cabinet_lifecycle_control` |

Either way it needs `confirm: true` and a live household-admin yes on every call, and the prompt says how many cabinets and labels it will wipe. Only a cabinet that holds something is wiped; an empty one is listed as skipped.

`dry_run: true` answers `status: dry_run` with `targets`, `target_count`, `skipped_empty`, `labels` and `label_count`, and writes nothing. Run it first.

A clear the cabinet writer refuses is not hidden: the answer is `status: partial` with a `failed` list of `{cabinet, answer}`.

**It restarts Home Assistant (4.10.0).** When the wipe finishes, `restart_ha` (default `true` for `scope: all`, `false` for `scope: core`) restarts Home Assistant, because a wipe that leaves it running leaves the running system out of step with its emptied cabinets. `restart_ha: false` keeps it running. The live approval names the restart, `dry_run` answers `will_restart`, and the restart goes ahead only after the config check passes; a failed check is reported and Home Assistant is left running.

The wipe also clears the console override and every cert, which live in those cabinets: throw the override from the console and re-request certs afterwards. Flynn sets the system cabinet up again as on a fresh install, so the FileCabinet lock arms and then locks once the ACL migration runs.

---

## zen_admintools_cabinetadmin_factory

Factory tool for stamping or repairing a cabinet's `AI_Cabinet_VolumeInfo`, `_label_index`, and `_zen_relationships` drawers.

Use this when a cabinet is missing its metadata header — for example, after creating a new cabinet entity that has never been initialized, or after a cabinet loses its VolumeInfo drawer.

**Not MCP-exposed.** Admin use only.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `confirm_action` | boolean | `false` | Must be `true` — script exits otherwise |
| `cabinet_entity` | entity (sensor) | — | Target cabinet |
| `cabinet_type` | select | `AI Data Storage Cabinet` | Cabinet class (determines flag auto-profile) |
| `cabinet_guid` | text | — | Optional; generates new GUID if blank |
| `force_new_guid` | boolean | `false` | Force GUID regeneration even if one exists |
| `auto_profile` | boolean | `true` | Auto-detect security flag profile from cabinet type |
| `explicit_flag_profile` | select | `standard` | Override flag profile: `system`, `secure`, `public`, `standard` |
| `mount_scan` | boolean | `true` | Scan existing drawers for `[mount:GUID]` links |
| `owner_person` | entity (person) | — | Owner, stamped into the ACL as the person's member cabinet GUID |
| `partner_person` | entity (person) | — | Partner, stamped the same way |

The factory stamps the ACL as v2 (`{v: 2, owner, prime, partners, ops}`) and the cabinet's `class`, from `cabinet_type`. Family membership lives in the `members` drawers, not in the ACL.

### Flag Profiles (Auto-Detected)

| Cabinet Type | Profile |
|---|---|
| Household / Family | `system` |
| User / AI User | `public` |
| Kata / Archive | `system` |
| Chat History | `secure` |
| Default | `standard` |

### When to Use

- Newly created cabinet entity that needs its VolumeInfo drawer stamped
- Cabinet metadata is corrupt or missing after an upgrade
- GUID needs to be regenerated (e.g., cloned from another install)

> **Backup first.** While cabinetadmin_factory is designed to preserve existing data (Repair/Restamp path preserves GUID and mounts), a full HA backup before any schema repair operation is strongly recommended. Cabinet data is not version-controlled — a bad stamp cannot be undone except from backup.

> **RP2 note.** On a live RP2 installation, any write to `AI_Cabinet_VolumeInfo` triggers a full state re-derivation on the cabinet sensor — the state will briefly show `init` until the boot-touch event advances it. `cabinetadmin_factory` automatically fires `cabinet_boot_touch` after every write (both Init and Repair paths), so the cabinet will advance to `online_mounted` within seconds. No manual intervention needed.

---

## zen_admintools_kfc_migration_press

One-time migration tool. Seeds `trigger_subscriptions`, `delay_seconds`, and `kata_key` into the 12 existing KFC drawers that predated the Dojo-driven scheduler (KF4 RC2).

This script has already been run on all production installs. It exists for reference and for fresh installs that import pre-KF4 drawer exports.

**Not MCP-exposed.**

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `dry_run` | boolean | `true` | If true, logs intended writes without executing them |

### Behavior

- Iterates all 12 component drawers in the Dojo cabinet
- Merges `trigger_subscriptions`, `delay_seconds`, and `kata_key` into each using `combine()` — **does not overwrite existing fields**
- Idempotent — safe to re-run

### When to Use

Only needed if you are importing KFC drawers that were written before KF4 RC2. New installs and components written via `zen_dojotools_scribe` already include these fields.

---

## zen_admintools_prompt_loader

Loads the AI's identity substrate: **Cortex**, **Directives**, and **Purpose**. Also manages the summarizer act and seed whitelists via `mode=whitelist`. These three variables define how Friday reasons, what she prioritizes, and how she accesses the knowledge graph.

**Not MCP-exposed.** This is a configuration and prompt-engineering tool, not a runtime script. The loaded values persist in the AI cabinet and are read by the prompt engine at inference time.

### What Gets Loaded

| Variable | Purpose |
|---|---|
| `Purpose` | Role definition — what ZenOS-AI is and what it manages |
| `Directives` | 14 behavioral rules: tone, safety, confirmation patterns, tool preferences |
| `Cortex` | Full reasoning substrate — schema references, DojoTools index, behavior rules, error policy, library access patterns |

### System Cabinet Authorization

`sensor.zenos_system_cabinet` (syscab) is **hard read-only** to `zen_dojotools_filecabinet` — all write actions are wire-blocked, no force bypass. The prompt loader is the designated write path for syscab. This is intentional: it prevents any agent or automation from rewriting the AI's own prompt substrate at runtime.

On every run, the prompt loader also stamps `meta.mounted: true` on syscab — ensuring the cabinet is in `online_mounted` state after load. This is idempotent and safe to re-run.

> **Backup first.** Before running the prompt loader against a production install — especially a version upgrade — take a full HA backup. The syscab Cortex is not version-controlled at the drawer level. If a load is interrupted or the wrong version is selected, restoring from backup is the only recovery path.

### When to Use

- After a fresh install, if the Cortex is empty or missing
- When upgrading the Cortex schema (new version of the reasoning contract)
- When adjusting behavioral rules for a specific deployment

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | select | `load` | `load` — stamp Purpose/Directives/Cortex into syscab. `whitelist` — manage act or seed whitelists. `fc_acl_mode` — the FileCabinet lock (see below). `lens_registry` — the one writer for household lens providers. `codex_registry` — the one writer for household finance codices (`list`/`get`/`register`/`unregister`). Runs queued, up to 25 at once. |
| `cortex_version` | select | `latest` | `latest` or `50` = True North, `49` = True North, `48` = True North. Slot 46 is gone. `mode=versions` (read only) reports what is installed against the latest. Only used when `mode=load`. |
| `sim_mode_allowed` | boolean | — | Stamped into `integrations_config.identity.sim_mode_allowed` only when it is unset; an existing value is never changed. Omitted, the stamp follows Flynn's `input_boolean.zenos_sim_mode_override` (Flynn also keeps the two in step on every boot). `false` fails closed on any simulated/shunted identity result until real Authentik/OIDC (SP1) is live (see `zen_dojotools_identity resolve_caller_identity`). |
| `whitelist_type` | select | — | `mode=whitelist` only. `act` = `zen_summarizer_act_whitelist`. `seed` = `zen_summarizer_seed_whitelist`. |
| `action_type` | select | `list` | `mode=whitelist`: `list` \| `add` \| `remove` \| `reset`. `mode=fc_acl_mode`: `status` (default) \| `audit` \| `enforce`. |
| `item` | text | — | `mode=whitelist add/remove` only. Event kind string (act) or script name (seed). |

Use the `cortex_version` field to select which version to load. The three primitives (Purpose, Directives, Cortex) are versioned together as a set:

| Version | Codename | Notes |
|---|---|---|
| `51` / `latest` | True North | Cortex 50 plus a TOOL CONVENTIONS item, so tool fields need not repeat shared rules (2027.1.0). |
| `50` | True North | Cortex 49 with one change, in the ROUTING directive: Home Assistant's own `GetLiveContext` is not used on this system. The agent is told not to call it, never to relay its advice to expose entities, never to read its error as an entity being missing, to use the index as the way this system finds things, and to say "not found" when the index returns nothing. |
| `49` | True North | Cortex 48 plus one directive, COGNITIVE ROUTING (see the version history). |
| `48` | True North | ROUTING is the first directive; RULE ZERO is gone. The cortex carries only what the agent steers by. |

Selecting `latest` or passing no `cortex_version` loads v50. The v43 'Rule Zero' slot is retired. A load writes purpose, directives, cortex, and `os_release` to the system cabinet with a one-second pause between writes, so consecutive `set_variable` events can't overwrite each other.

The response carries a `write_report`, one entry per key (`purpose`, `directives`, `cortex`, `os_release`) with `status` (`ok`/`failed`), `ts_ok`, `content_ok`, `actual`, and `expected`. A key is `ok` only if its timestamp moved and its content carries the version that was loaded. If any key failed, the overall `status` is `error`.

### The FileCabinet lock (`mode=fc_acl_mode`, 45.3)

The switch for FileCabinet's ACL gate: the system cabinet's `fc_acl_mode` drawer.

| `action_type` | Does |
|---|---|
| `status` (default) | Answers `fc_acl_mode` (`audit` or `enforce`), `set` (whether the drawer exists) and `armed` (whether a fresh install armed it) |
| `enforce` | Locks the gate. Console only |
| `audit` | Unlocks it: denies are logged and let through. Console only |

`audit` and `enforce` need a live console session (`context.user_id`), like `cert_bypass`, and refuse any call no user started, so no agent, script or automation can flip the lock. They write through the admin door and answer `was`, the new `fc_acl_mode` and the `console_user`. Setting it by hand drops a fresh install's arm flag. See the [FileCabinet readme](zen_dojotools_filecabinet_readme.md#access-control-acl-v2).

### Whitelist Management

`mode=whitelist` manages three whitelists in syscab, selected via `whitelist_type`:

| `whitelist_type` | Drawer | Field | Entry format |
|---|---|---|---|
| `act` | `zen_summarizer_act_whitelist` | — | Event kind string |
| `seed` | `zen_summarizer_seed_whitelist` | `allowed_scripts` | Script name |
| `fc` | `fc_mount_callout_whitelist` | `allowed_tools` | `tool` (deprecated) \| `tool:*` (preferred) \| `tool:mode` (KF5 mode-scoped) |

`seed` and `act` replace the deleted `zen_admintools_summarizer_act` and `zen_admintools_summarizer_seed` standalone scripts.

> **Deprecated in 2026.11.0, removed in 2026.12.** The seed and act lists are a bridge. A seed is now a mode the tool declares in its `tool_manifest` `seed_modes`, and an act needs the target tool's emit cert granted with the Ninja emit stage (`cert_req_grant cert_stages=ie`, or the `zenos_agent_autonomous` bundle). `mode=whitelist type=seed|act` still works through 11 and answers with a `deprecated` note naming the replacement. See [Stages](../getting_started/security_certification_manual.md#64-stages). `fc` is the FileCabinet live-drawer callout whitelist used by KF6 self-registering tools — see [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract).

```yaml
# Add Room Manager as a seed source
action: script.zen_admintools_prompt_loader
data:
  mode: whitelist
  whitelist_type: seed
  action_type: add
  item: zen_dojotools_room_manager
```

**`fc`-type add validation:** an `add` request containing a bare `*` (unrestricted wildcard) or a `tool:` entry with an empty mode suffix is rejected outright — the whitelist is never written, and the response is an error naming the offending entry with the expected formats (`tool:mode`, `tool:*`, or plain `tool` — deprecated). This exists specifically so a KF5 tool's `kfc_manifest` self-registration step can never accidentally (or maliciously) open a wildcard or malformed entry on the FC callout whitelist.

### KFC Schema v1.4.0 and Seed Whitelist

`zen_admintools_reset_template` now presses the v1.4.0 `kfc_template` seed into the Dojo cabinet **and** seeds `zen_summarizer_seed_whitelist` into the System cabinet if the drawer is missing (idempotent). Both are seeded at Flynn gate-3 on boot.

`kfc_template` changes from v1.3.x:

- `seed` field added — optional. Tool-first context descriptor: `{"tool": "...", "params": {...}}`. When defined in a KFC, the Ninja Summarizer calls this tool directly instead of running HyperIndex.
- `area_seed` field added — optional. Location-first variant of `seed`. `{{area_id}}` slot in params is filled at runtime by the Ninja Summarizer's `area_id` input. Used for per-area rollup patterns with Room Manager.
- `schema_version` bumped to `"1.4.0"`.

Flynn redeploys the template on next warmup when the version guard detects a stale `kfc_template` drawer. Existing KFCs are unaffected — both fields are optional and absent by default.

### Custom Prompt Material

If you want to ship completely custom Purpose, Directives, or Cortex content, copy the prompt loader script, make your changes, and fire it. The loader is a standard HA script — there's nothing special about it beyond the version-select logic. Custom forks are your own maintenance surface; ZenOS ships the versioned canonical set and that's the extent of it.

---

## zen_admintools_summarizer_seed / zen_admintools_summarizer_act

> **Removed in v5.1.0.** Both standalone scripts have been deleted. Whitelist management is now consolidated into `zen_admintools_prompt_loader mode=whitelist`. Use `whitelist_type=seed` for the seed whitelist and `whitelist_type=act` for the act whitelist.

---

## zen_admintools_run_repair

Human-confirmed passthrough to versioned one-time maintenance scripts. Each repair action targets a specific upgrade path and is designed to run once on the relevant install class. All actions require `confirm_action: true` — the script refuses without it.

**Not MCP-exposed.** Operator use only. Do not expose to unattended LLM pipelines.

### Input Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `repair_action` | select | — | Which repair to run. See table below. |
| `entity_id` | text | — | Optional. `acl_migrate` repairs only this cabinet (default every zen_cabinet). |
| `confirm_action` | boolean | `false` | Must be `true` — refuses without it. |
| `caller_token` | text | — | Opaque correlation token (echoed in response). |

### Repair Actions

| Action | What It Does |
|---|---|
| `acl_migrate` | Identity's cabinet repair: stamps missing ids (a legacy `guid` field becomes the id), converts ACLs to v2, fixes members guids, restores VolumeInfo from and removes stray copies (`ai_cabinet_volumeinfo`, `_ai_cabinet_volumeinfo`). Dry run it first with `zen_dojotools_identity mode: acl_migrate`. |

### When to Use

Run when a cabinet fails identity's ACL schema check (identity answers `acl_schema_upgrade_required`) or when an upgrade note says to. `acl_migrate` is idempotent: a clean cabinet plans nothing. Dry run it first with `zen_dojotools_identity mode: acl_migrate` to see the plan; this passthrough applies it.

---

## Dependencies

| Dependency | Purpose |
|---|---|
| `script.zen_dojotools_filecabinet` | Drawer reads and writes |
| Zen Dojo Cabinet | KFC component registry |
| Zen Kata Cabinet | Summary template storage |
| `sensor.zen_*_cabinet` (Ring-0 set) | cabinetadmin targets |

---

## Version History

| Version | Change |
|---------|--------|
| v5.21.5 | `action_type` is described as the sub-action under a mode (for example `whitelist`: `list`, `add`, `remove`), not an alias; description only. |
| v5.21.4 | The dependency list of each tool in this file now matches the tools it really calls (Cabinet Admin, Cabinet Admin factory, Reset Template, Reset Labels, Run Repair and the Prompt Loader). Manifest report only. |
| v5.21.3 | `codex_registry` refuses a mode another script already claims (`mode_claimed:<case>:<key>`), except the shared housekeeping modes. |
| v5.21.2 | The Prompt Loader reports its own script version as 50.0 in its `tool_manifest` (it still said 48.0). Report string only. |
| v5.21.1 | `mode=versions` reads the installed Cortex however it is stored, so the check no longer answers `unreadable` for a healthy install. |
| v5.21.0 | prompt_loader 50.0: cortex 50 (True North) is cortex 49 with the `GetLiveContext` guidance rewritten (see the version table). Slots 50, 49 and 48 (46 retired). |
| v5.20.0 | `prompt_loader mode=seed_cert_mode` reads `seed_requirements` and `seed_components` from `cert_audit`; the `zenos_agent_parity` bundle is retired. `enforce` asks once per stock bundle that holds a missing cert: onboarding (read certs, stages `is`), background (model spend, `isc`), autonomous (emit, `ise`). Status and apply answers use `seed_certs`, `seed_missing`, `seed_asked` and `seed_asks`. |
| v5.19.0 | cabinetadmin 4.10.0: `reset_all` restarts Home Assistant when it finishes (`restart_ha`, `will_restart`). See [reset_all](#reset_all-scope-and-dry-run). |
| v5.18.0 | prompt_loader `mode=versions`, read only: the latest bundled Cortex version and codename, the supported slots, and how the installed Cortex compares (`current`, `behind`, `ahead`, `missing`, `unreadable` or `inconsistent`). Flynn's [automatic Cortex upgrades](zen_flynn_readme.md#cortex-currency) use it. |
| v5.17.0 | prompt_loader 49.0: cortex 49 (True North) is cortex 48 plus one directive, COGNITIVE ROUTING: Index to discover, specialists for facts, the Ninja and Kata for context, Oracle for bounded judgments, `compose` before inventing, a direct request to the owning tool, a recurring need proposed as a parked Scribe component and enabled only when asked and approved, missing evidence reported and never invented. Slots 46, 48 and 49 (45 retired). |
| v5.16.0 | prompt_loader 48.0: cortex 48 (True North). ROUTING is the first directive (RULE ZERO is gone): the specialist first, help for a capability you don't recognize, a miss on the native side doesn't mean the thing doesn't exist, a denial ends the action on every route, and a clean return from a tool is not proof the action happened. The cortex carries only what she steers by. `latest` = 48; slot 44 retired (slots 45, 46, 48). |
| v5.15.1 | An unset `sim_mode_allowed` is stamped on by default; only an explicit off on `input_boolean.zenos_sim_mode_override` stamps false. Intentional: if the switch goes missing, the system fails secure. |
| v5.15.0 | Help is the default. `prompt_loader`: a bare call or `mode=help` answers help and writes nothing; the load runs only for `mode=load`, and an unknown mode is refused (it used to fall through to the load and re-stamp every prompt slot). `reset_template`, `reset_labels`, `cabinetadmin_factory` and `run_repair` answer `mode=help` like a bare call. |
| v5.14.0 | prompt_loader 46.0: cortex 46 (Open Door), the same text as 45. `os_release` carries only `cortex`, `cortex_codename` and `pressed_at`. `latest` = 46; slot 43 retired (slots 44, 45, 46). |
| v5.13.0 | prompt_loader 45.7: the `seed_cert_mode` enforce parity ask uses stages `ise`. |
| v5.12.0 | prompt_loader 45.6 declares `mcp_exposed=false` and `never_expose`: it holds the lock switches and the cortex. Anything that exposes entities must refuse it. |
| v5.11.0 | prompt_loader 45.5: switching `seed_cert_mode` to enforce stamps the katas of summaries whose read cert is missing, so their data leaves the prompt at once. |
| v5.10.0 | prompt_loader 45.4: `mode=seed_cert_mode` (`status`, `audit`, `enforce`; console only). `status` lists the parity certs still missing; `enforce` asks for parity once (retired in v5.20.0). See [Read certs](../getting_started/security_certification_manual.md#66-read-certs-and-seed-requirements). |
| v5.9.0 | reset_template 5.2.0: `kfc_template` schema 1.5.0 (existing installs re-press it). Its notes give the KF6 rules: `meta.requires` is enforced on the responsible agent with stage `s`, and `suggested_act_event` needs the emit-stage cert. |
| v5.8.0 | cabinetadmin 4.9.0: `reset_all` takes `scope` (`all`, the default: every cabinet and every `zen_` label; `core`: the Ring-0 cabinets) and `dry_run`; `scope: all` also needs the label delete cert; a refused clear is reported (`partial`). reset_labels 1.1.0: the label delete cert at level 2 and a live ack on every call. |
| v5.7.0 | prompt_loader 45.3: `mode=fc_acl_mode`, the console-only FileCabinet lock switch. |
| v5.6.3 | reset_template 5.1.2 writes `zen_template`, `kata_template` and `kfc_template` with upsert, so it creates them on a fresh install. |
| v5.6.0 | cabinetadmin `init` knows the Vault Cabinet type (class `vault`), so Flynn provisions the required vault on boot. cabinetadmin_factory 1.1.0 waits up to 10 seconds for the VolumeInfo GUID to land and answers an error instead of a false "initialized". |
| v5.5.2 | prompt_loader 45.1: `cert_bypass` reads the console user from the session (`context.user_id`), not `whoami`, which shows nothing about the console before the agent holds its pass, so the console override can be switched on before approval. The person falls back to the HA person whose `user_id` matches. The loader's version follows the newest cortex slot. |
| v5.5.1 | Plain cert descriptions for the approval prompt; real `max_level`. |
| v5.5.0 | Cert names under `zenos.*` (one-release alias). |
| v5.4.21 | cabinetadmin's `expand_drawer` is retired, with its `source_cabinet`, `source_drawer` and `space_threshold` fields. Use [FileCabinet's `expand_drawer` and `collapse_drawer`](zen_dojotools_filecabinet_readme.md#expansions--expand_drawer-and-collapse_drawer), the only way to make an expansion. A missing, unknown or retired mode answers help, and help names the replacement. |
| v5.4.20 | cabinetadmin_factory stamps the cabinet `class` from `cabinet_type`. |
| v5.4.19 | cabinetadmin's result carries `repair_results` only for `repair_volumeinfo`; `hammer_ok` defaults to `false` when absent. |
| v5.4.18 | prompt_loader stamps an unset `sim_mode_allowed` from Flynn's `input_boolean.zenos_sim_mode_override`, so a load right after `reset_all` still resolves its caller. |
| v5.4.17 | cabinetadmin `reset_all` wipes: its ack and wipe are gated on `confirm` and the ack's answer. |
| v5.4.16 | Wipe acks name the console override as the stand-in for the human (identity 5.8.0). |
| v5.4.15 | run_repair 5.2.0 runs identity `acl_migrate`; `maint_4_5_6` and `repair_fam_cab_volumeinfo` are retired. A refusal answers `error`. |
| v5.4.14 | cabinetadmin_factory stamps the ACL as v2; `family_guid` is gone. |
| v5.4.13 | prompt_loader `mode=codex_registry`: the one queued writer for the household finance codex registry. |
| v5.4.12 | prompt_loader runs queued (max 25). |
| v5.4.11 | prompt_loader's syscab `cabinet_ro` stamp writes VolumeInfo unwrapped; system cabinet reads use its resolver. |
| v5.4.10 | Purpose, directives and cortex go through the admin door, verified by `content_verified`. No raw cabinet write events remain in AdminTools. |
| v5.4.9 | Every other AdminTools cabinet write goes through the admin door. `flip_schema_version` reads the stored `{value: N}`. |
| v5.4.8 | prompt_loader no longer chains the retired KungFu Loader; `ship_zen_system` is gone. A prompt load only loads the prompt. |
| v5.4.7 | cabinetadmin refusals hold (cert denial, `hammer_ok`, live-ack denial); `reset` asks the same live household-admin ack as hammer. |
| v5.4.6 | prompt_loader: cortex v45 (Open Door) replaces the v42 slot; `core_tools` names the real log viewer. Selectable versions: 45, 44, 43. |
| v5.3.5 | prompt_loader: `mode=load` returns a per-key `write_report` and reports `error` if any write failed, instead of an unconditional success. |
| v5.3.4 | prompt_loader: v44 has its own purpose/directives copy (header version 44 / Open Door). |
| v5.3.3 | prompt_loader: v44 loads purpose, directives, and `os_release` (cortex 44, Open Door); unreachable v40 branches removed. One-second settle delay after every system-cabinet write, on every version, so none is dropped. `tool_manifest` 44.2. |
| v5.3.2 | Cortex v44 "Open Door" added as latest, replacing the v40 "Room First" slot. Selectable versions: 44, 43, 42. |
| v5.3.1 | prompt_loader: new `sim_mode_allowed` field (default `false`) — stamped into `integrations_config.identity.sim_mode_allowed` on every factory run. OS-level SP1 policy switch (see `dojotools_identity.yaml` `resolve_caller_identity`). Fail-closed default, explicit on every install. `taskmaster` no longer inline-shipped by `ship_zen_system` — it self-registers via KF5. |
| v5.3.0 | cabinetadmin: `expand_drawer` (atomic drawer migration with rollback), `repair_volumeinfo` self-heals missing-header case. prompt_loader: `fc`-type whitelist add rejects bare `*`/empty-suffix `tool:` entries; field renamed `allowed_action_types` → `allowed_tools` (KF5 mode-scoped whitelist). |
| v5.2.0 | Cortex v43 "Rule Zero" added as latest. DojoTools supersede all HA built-ins — domain routing table in directives. v42 'The Answer' retained as prior slot. |
| v5.1.0 | Cortex v42 "The Answer" (v10.0.0) added as latest. Trimmed to 3 version slots: v42/v40/v38. `mode=whitelist` added to prompt_loader — absorbs `zen_admintools_summarizer_act` and `zen_admintools_summarizer_seed` (both deleted). Dispatcher compat shim routes legacy `summarizer_act` calls to `prompt_loader mode=whitelist type=act`. |
| v4.6.1 | KFC schema v1.4.0: `seed` and `area_seed` fields. `reset_template` now seeds `zen_summarizer_seed_whitelist` into syscab. |
| v4.6.0 | Cortex v39 (Home First). Dispatcher spamaster route. |
