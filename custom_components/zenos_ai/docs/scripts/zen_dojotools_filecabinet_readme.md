# Zen DojoTools FileCabinet — v6.46.0

> **2026.12.0 (6.44.0, 6.45.0):** `clone` and `transfer_guid` are administrative: the public tool refuses `clone` with `admin_only` before anything is read or written (a call no user started passes), and it is no longer advertised in the tool's actions. A `transfer_guid` clone verifies that every drawer key reached the destination and only then removes the source drawers; otherwise the source is kept and the answer says `skipped_unverified`. Drawer `copy` and `move` are unchanged. Wiki mutations are authorized before any route runs: `create`, `update`, `upsert`, `relabel` and a `copy` or `move` into the wiki need `zenos.knowledge.stacks_edit` level 1, and `delete` and a `move` out of the wiki need level 2. Reads, searches, a copy out of the wiki and the cabinet stack are unchanged.

> **2026.12.0 (6.43.2, 6.43.3):** a `move` or `copy` of a drawer tree confirms every drawer by value, meta and ACL. A move removes nothing until the whole tree is confirmed; otherwise it answers `partial` (`tree_move_incomplete`, `tree_copy_incomplete` for a copy) with the failed keys, and the source stays. Child labels move with the tree. Moving a drawer into its own subtree is refused (`dest_inside_source`). Both FileCabinet scripts run up to 40 calls at once (10 before), so bursts aren't dropped.

> **2026.12.0 (6.41.0 to 6.43.0):** every cross-cabinet mount carries its whole tree: a key under a softlink resolves in the target, as one under an expanded root already did. A mount pointer is refused (`split_tree_refused`) where it would leave a tree's data in two cabinets. `list` and `fleet` report drawer sizes for cabinet triage. See [VirtualDrawer](#virtualdrawer-mount-point), [`set_mount`](#set_mount) and [`list`](#list).

> **2026.11.1 (6.39.0, 6.40.0):** a live KFC mount honours its own stored `meta.enabled`, so Scribe can turn every component on and off, tool-owned mounts included. The wiki stack stays optional: every call into `zen_sutra_wikijs` is skipped when that plugin isn't installed, so the bare call, `tool_manifest` and every cabinet operation work without Wiki.js (`stack=wiki` answers `stack_not_available`).
**File:** `zen_dojotools_filecabinet_readme.md`
**Type:** Technical Documentation
**ZenOS Release:** 2026.11.0 'This Is Spinal Tap'

---

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

The **Zen DojoTools FileCabinet** is the primary read/write controller for **Cabinet Volumes** inside ZenOS-AI. Cabinet Volumes function as structured, drawer-based data stores that hold the crew's operational state, context pockets, lookup tables, mappings, micro-memories, relationship links, and other structured data.

This module implements **100% health-aware** operations. All writes — create, update, upsert, delete, move, copy — are blocked if a volume is unhealthy unless explicitly overridden with `force_action`.

The FileCabinet script is the only sanctioned way for an LLM agent to **mutate** Cabinet data.

### Layer Stack

```
zen_dojotools_filecabinet  (DojoTool, MCP-facing — expose this to MCP)
  ├─ stack=wiki    → zen_sutra_wikijs  (optional, requires WikiJS integration)
  └─ stack=cabinet → zen_sutra_filecabinet  (always available)
                        → CABS (reads) + set/remove_variable_legacy (writes)
```

`zen_sutra_filecabinet` is the engine. It is **not** MCP-exposed. Agents and MCP callers go through `zen_dojotools_filecabinet`; ZenOS scripts call `zen_sutra_filecabinet` directly for get, list, create, update, upsert and delete (one script run instead of two). The wrapper still accepts every action.

Structural drawers (`AI_Cabinet_VolumeInfo`, `meta`, `_label_index`, `_zen_relationships`), the system cabinet and the vault are written only through the admin door, `zen_admintools_cabinet_writer`. FileCabinet refuses those keys.

**Caller origin.** The wrapper stamps `caller_origin: agent` on every engine call it makes. Any other caller of `zen_sutra_filecabinet` is internal. A tool may name itself with `caller_tool: <script>`, as a constant in its own call and never taken from its input; the ACL gate matches it against `@tool:<script>` rules. Identity, the provisioner and Flynn's history mount name themselves. A tool that passes an agent-chosen cabinet and key straight to the engine should stamp `caller_origin: agent` itself.

`stack=wiki` routes to `zen_sutra_wikijs`. FileCabinet is the single surface for both knowledge stacks. The former standalone `zen_dojotools_wikijs` script no longer exists.

---

## Two-Path Rule (Hard Rule)

There are exactly two licensed paths to cabinet data, and they must never be crossed:

| Path | Who uses it | Purpose |
|------|-------------|---------|
| `script.zen_dojotools_filecabinet` or `script.zen_sutra_filecabinet` | Scripts, automations, AI agents, MCP callers (agents only through the wrapper) | All drawer reads and writes |
| `zenos_cabinets.jinja` CABS macros | Templates | Reads |

Scripts write through FileCabinet (or the admin door, for structural keys). Templates read through CABS. Never fire raw cabinet events.

---

## Core Responsibilities

### Drawer Operations
Implements the full CRUD+M model:

- `create` — create a new drawer; errors if key exists (`force_action` overwrites the whole drawer)
- `update` — overwrite an existing drawer (default `write_mode`: replace); `not_found` if the key is missing (`force_action` creates it)
- `upsert` — create if absent, update if present (default `write_mode`: merge)
- `delete` — remove a drawer and cascade to all children
- `move` — transfer a drawer to another key or cabinet; cascade + index migration; refuses a destination that resolves to the source key
- `copy` — copy a drawer; cascade; inherits source labels if no tags supplied
- `relabel` — update the `_label_index` for a drawer without touching its value

Every write states merge or replace: pass `write_mode: merge` or `write_mode: replace`. A read-modify-write caller passes `write_mode: replace`; under a merge, a key the caller removed comes back. `write_mode` wins over the older `merge: true|false` and the legacy `mode: merge|replace`, which still work.

All writes are re-read and verified via `wait_template`. A write the cabinet never confirmed answers `status: error`, `code: write_unverified`, `write_verified: false`, and logs a system_log warning (logger `zen_sutra_filecabinet`), so a caller that never reads the answer still leaves a trace.

### Reads (Four Modes)
1. **Direct Read** (`get`, alias `read`) — read a specific drawer; the content is in `value`; surfaces subdrawers and mount traversal
2. **Directory** (`list`) — list all non-system drawers in a volume; supports `path_prefix` filter
3. **Label + Text Search** (`search`) — match drawers by label via `_label_index` or text scan across key/title/content
4. **Global Manifest** (`manifest`) — delegates to `zen_dojotools_manifest`

### Labeling and Label Index
FileCabinet maintains the volume's `_label_index`, converting:

```
label → [drawer1, drawer2, ...]
```

Labels are:
- lowercased
- slugified
- deduplicated
- filtered to system label registry (unless `create_label: true`)

Broken `_label_index` formats (legacy Python-literal strings) are repaired in flight.

HA Labels **are** the tag system. There is no separate tags field in the storage envelope — labels live in the index drawer, not on the drawer itself.

The index lives in the cabinet a caller addresses, keyed by the drawer's path, so an expanded drawer's labels stay in its host's index. `move`, `copy` and `delete` carry a tree's labels with it (`move` and `delete` take them off the source), and a cross-cabinet copy adds to the destination's index rather than replacing it. `relabel` and `create` answer only after their index write lands.

### Health-Aware Write Pipeline
Before any write, FileCabinet checks:

- cabinet in `init` state (no GUID/identity yet — cannot hold user data)
- volume health status
- GUID mismatch
- read-only flag (cabinet-level or per-drawer `meta.ro`)
- schema compatibility
- storage warnings

If any red flags exist → write blocked unless `force_action: true`.

`sensor.zenos_system_cabinet` is permanently hard read-only; no flag overrides this.

The `init`-state guard is unconditional — `force_action: true` does not bypass it. `mount_cabinet`/`dismount_cabinet` already refused a target cabinet in `init` state; this extends the same refusal to the actual data write path (`create`/`update`/`upsert`/`delete`/`move`/`copy`/`relabel`/`weave_save`), which is what real callers use.

### Protect-Write Mode
All moves verify the destination write before deleting the source. This prevents data loss if the destination write times out.

---

## Storage Format (v6.16+)

Each drawer is stored as an envelope:

```json
{
  "drawer_key": {
    "value": <raw content — string, dict, list, number, bool, or null>,
    "meta": {"expires_after": null, "no_autoexpire": false, "no_autorecycle": false},
    "timestamp": "2026-06-16T12:00:00-05:00",
    "acl": {"ops": {}}
  }
}
```

- `value` is the content. Reads return it in `value`.
- `meta` is always present and holds expiry and drawer flags such as `ro`. A cabinet set keeps `meta` and `acl` instead of rebuilding the drawer; incoming `meta` merges over the stored one.
- `acl` is optional and may set `ops` only. See [Access Control](#access-control-acl-v2).

Expiry stored inside an older drawer's value still counts. FileCabinet GC's `repair` mode moves it into `meta`, and GC normalizes every drawer it moves.

### dict-in / dict-out Contract

v6 callers must pass native dict/list to `value:`. Do **not** `| tojson` before passing. FileCabinet handles serialization internally.

```yaml
# CORRECT
value: "{{ my_dict }}"

# WRONG — do not do this
value: "{{ my_dict | tojson }}"
```

### v1 Envelope Auto-Detection

Old v1-envelope drawers — where `value` is a dict with `v: 1` and a `content` key — are auto-detected on GET, LIST, and SEARCH and unwrapped transparently. The response `value` field contains the unwrapped content. Callers never see the envelope structure.

### content → value Migration

FC GET no longer returns a `content` key. All callers read `.get('value', {})` from the response. The `content` key is an internal v1 artifact that is unwrapped silently.

`result` is only the tool envelope. The `{path: value}` map that `read` once returned in `result` is retired; `read` returns exactly what `get` returns.

---

## CabCeption — Nested Drawer Trees

**Version:** 6.2.0

CabCeption is the `/` path separator feature that allows drawers to form virtual nested trees inside a single cabinet volume. No structural changes are required to the volume — the tree is implied by key naming.

### How It Works

A path like `character_sheet/inventory` is stored as two independent drawer keys:
- `character_sheet` — the parent drawer (may hold its own value)
- `character_sheet/inventory` — the child drawer

The `/` separator is preserved through slugify. Each segment is slugified individually. The cabinet resolves depth as it traverses.

### Path Resolution

When you call `get` on a path, FC:
1. Reads the direct key
2. Scans for immediate children (`character_sheet/` prefix, one level deep)
3. Returns `has_children: true` and `subdrawers: [...]` if children exist

The response is additive — existing callers that do not use CabCeption are not affected.

### Cascade Behavior

`move`, `delete`, and `copy` all cascade to children via prefix scan:

- **delete** `character_sheet` → also deletes `character_sheet/inventory`, `character_sheet/stats`, etc.
- **move** `character_sheet` → `char_sheet` → also moves all children; child writes are verified before source delete
- **copy** `character_sheet` → `character_sheet_backup` → subtree copied

### inspect with Subdrawers

`inspect drawer_key` surfaces subdrawers inline. Use `inspect` to explore tree structure without reading all child values.

### Path Naming

Paths are normalized on input: leading `/` is stripped, each segment is slugified independently, and the `/` separators are preserved. The underscore-prefix rule (requires `force_action` for `_`-prefixed keys) applies to the leading segment only.

---

## Three Drawer Types

### Regular Drawer

A drawer that stores a value directly. The standard case — any drawer that is not a VirtualDrawer or LiveDrawer.

```json
{
  "my_drawer": {
    "value": {"color": "blue", "size": 12},
    "timestamp": "2026-06-16T12:00:00-05:00"
  }
}
```

### VirtualDrawer (Mount Point)

A softlink / mount point. Set via `set_mount`. When FC reads a VirtualDrawer, it transparently redirects to another cabinet's drawer of the same key.

A VirtualDrawer has `mount_point: true` in its `value`:

```json
{
  "my_alias": {
    "value": {
      "mount_point": true,
      "target_guid": "<cabinet GUID>",
      "target_entity_id": "sensor.zenos_expansion_cabinet_1"
    },
    "timestamp": "..."
  }
}
```

Mount traversal is a redirect, not execution. `get`, `create`, `update` and `upsert` resolve the whole chain once (CABS `fc_resolve`, up to 8 hops) and act on the real target. A chain that loops, runs too deep or has no target refuses with `mount_traversal: {status, reason, loop_at, depth, visited}`. Delete, move, copy and the mount commands act on a softlink itself; the pointers `expand_drawer` leaves behave differently (see [Expansions](#expansions--expand_drawer-and-collapse_drawer)).

**A softlink carries its whole tree** (6.42.0, CABS 1.8.0). A child path under a softlink to another cabinet resolves in the target: writes land there, and `get`, `list`, `move`, `copy` and `delete` reach it. The ACL gate checks the target for delete, move, copy and relabel. Deleting a softlink removes the link and never touches the target's data, and no teardown touches a softlink target. Before 6.42.0 only the softlink's own key was redirected, so `history/<x>` under the history mounts stayed in the parent cabinet.

**No split trees** (6.43.0). A mount pointer written over a key that has data at or under it, through `set_mount` or a raw pointer `create`/`update`/`upsert`, is refused with `split_tree_refused` before anything is written; `force_action` doesn't bypass it. Move the data first. Removing or repointing a pointer is still allowed, and `fleet` reports an existing split as a broken mount.

Softlinks and expansions are one chain. At any cabinet on the way, a key under an expanded root hops into that expansion, and a softlink there is followed on. Softlinks from and to expanded drawers are normal.

Mounts are set with `set_mount` (requires `key` + `target_guid`). They are removed with `remove_mount`. The `clone` action copies mount point drawers through to the destination (noted in the response as `mounts_copied`).

Same-volume mounts are blocked — they create a traversal loop.

### LiveDrawer (Tool-Call Mount)

A LiveDrawer absorbs the KF4 schema. It is a VirtualDrawer variant where the mount contains `fc_args` — a JSON object describing a tool call to execute on read.

**LiveDrawer fields inside `fc_args`:**

| Field | Purpose |
|-------|---------|
| `tool` | Script name to call (e.g. `zen_dojotools_inventory`). `action_type` is read when `tool` is absent; a drawer that names two different scripts in the two fields is refused with `tool_call_blocked`, because it could pass the whitelist as one and run as the other. |
| `params` | Params dict passed to the tool call |
| `cache.ttl_seconds` | Cache TTL in seconds |
| `cache.digest_fields` | Optional: field paths to extract from the tool response for caching. Each path returns only its own field. |

**Read behavior:**

- **Warm cache** (within TTL): FC fires the tool call, returns the live result, and refreshes the cache sub-drawer (`<key>/cache`).
- **Cold cache** (auto-expired or never populated): FC returns the cached value from the sub-drawer and signals stale via `mount_traversal.cache: miss`.
- **Bare read** (no TTL configured): FC always returns the cache; never empty because bare reads never expire.

Auto-expiry is managed by FC. The caller does not manage staleness.

LiveDrawers are set via `set_mount` with `fc_args` instead of `target_guid`:

```yaml
mode: set_mount
volume_entity_id: sensor.my_cabinet
key: live_inventory
fc_args: >
  {
    "tool": "zen_dojotools_inventory",
    "params": {"mode": "summary"},
    "cache": {"ttl_seconds": 300, "digest_fields": ["result.count"]}
  }
```

Tool calls are gated by a whitelist stored in `sensor.zenos_system_cabinet` (`fc_mount_callout_whitelist`). If the drawer's `fc_args.tool`/mode combination is not covered by the whitelist, the read returns `tool_call_blocked`, unless the tool is certified for it.

**A certified tool (6.38.0).** On a whitelist miss, FileCabinet asks the drawer's tool for its `tool_manifest`. The read goes ahead when a `certs_required` entry lists the drawer's mode in `modes` and allows `l` in `st_ok`, and the agent the drawer runs as holds that cert at that level with stage `l`. This check is strict whatever `seed_cert_mode` says, since nothing stands behind it. `zen_admintools_*` never qualifies, a drawer whose `tool` and `action_type` name different scripts is still refused, and any error leaves the read blocked. `zen_event` `live_cert_yield` records each one. Print Shop's `summary` is the first such mode: `{cert: zenos.media.print_status, level: 1, modes: ['summary'], st_ok: 'isl'}`.

**Stage `l` (live drawer) cert check.** The drawer's tool runs as the agent responsible for the household (the prime, else the default agent). When the drawer's mode is one the tool gates in its `certs_required`, that agent must hold the cert with stage `l`. `help`, `tool_manifest`, `kfc_manifest` and a bare call are ungated. `seed_cert_mode` decides what a miss does: in audit (the default when the drawer is missing) FileCabinet fires `zen_event` `live_cert_audit` with `would_deny` and runs the call; in enforce it refuses with `live_cert_required`. A tool lists `l` in a cert's `st_ok` before that stage can be granted. Print Shop's `zenos.media.print_status` is the first.

A live drawer whose tool call reads the same drawer back, directly or through another mount (A reads B, B reads A), is refused with `tool_call_cycle_detected`. While a resolution is in flight, FileCabinet keeps a `<key>/mount_resolving` marker on the volume and clears it on every exit. The marker is only checked when the cache misses, and one left behind by a crashed run expires after 30 seconds.

If the called tool returns the standard response envelope (`{mode, status, tool, version, result}`), the LiveDrawer unwraps it immediately and serves `result`, before any `digest_fields` extraction (6.14.0). Tools without an envelope pass through unchanged.

### Whitelist Entry Formats

The whitelist supports three entry formats, parsed via a `tool[:mode]` split:

| Format | Meaning |
|---|---|
| `tool` | Plain tool name — all modes reachable via a live drawer. **Deprecated, backcompat only.** |
| `tool:*` | All modes reachable — explicit wildcard, preferred over the bare-name form above. |
| `tool:mode` | Restricted to exactly one mode — **required for any tool with write-capable modes.** |

Adding a bare `*` or a `tool:` entry with an empty mode suffix is rejected by Admintools on add.

Mode-scoping exists so a live drawer can expose a self-describing or read-only mode (e.g. `kfc_manifest`) without opening any write path on that tool. `zen_dojotools_finance`, for example, is scoped `zen_dojotools_finance:kfc_manifest` only — no live drawer can reach a finance write mode. See [Building a KFC — KF6](../kung_fu/building_a_kfc.md#kf6-two-ways-in-one-contract) for the self-registration flow that writes these entries.

---

## Expansions — `expand_drawer` and `collapse_drawer`

An expansion gives a cabinet more room. `expand_drawer` moves a root drawer and its whole tree (`path` and every `path/...` child) into an expansion slot, and leaves one mount pointer per key in the source cabinet. Each drawer moves unchanged: value, meta and the drawer's own `acl`.

**The rules:**

- **An expansion mounts at a root drawer.** A nested path is refused.
- **One expansion holds one drawer and its children.** A slot that already holds another drawer is refused with `target_holds_another_drawer`.
- **A drawer expands once.** A drawer that is already expanded, or a tree that holds any expansion pointer, is refused before anything is written.
- **An expanded drawer is a permanent redirect for its whole tree.** Reads and writes follow it, and so do children written after the move: they land in the expansion. `get` (children) and `list` show the cabinet and its expansion as one tree.
- **Pointers are immutable.** `expand_drawer` creates them. Only `move`, `delete` and `collapse_drawer` remove them. `set_mount` and `remove_mount` refuse them, and they are never copied, moved or rewritten.
- **An expansion is its host's.** It answers with the host cabinet's ACL, and a drawer's own `acl` travels with it (see [Access Control](#access-control-acl-v2)).

Any root drawer that isn't a system drawer can be expanded; credential and approval drawers do not move. `lens_registry`, one of the household cabinet's biggest drawers, is a good candidate: lens register and unregister write through the central lens writer and read through the pointer, so the registry stays whole. One call moves at most 200 keys per root drawer. A bigger tree is refused with the fix: move some children under a new root drawer (`mode=move`), then expand each root.

### `expand_drawer`

| Field | Required | Meaning |
|---|---|---|
| `source_cabinet` | yes | The cabinet that holds the drawer |
| `path` | yes | A root drawer (no `/`) |
| `target_cabinet` | no | A free expansion slot. Omitted, FileCabinet picks one with room. |
| `space_threshold` | no | Abort if the source cabinet stays at or above this percentage (default 85) |

The call mounts the slot if it needs to, then merges the expansion stamp (`cabinet_class: expansion`, `hosted_by`) into the slot's VolumeInfo. The slot keeps its id, flags and acls. It copies the tree, verifies every key byte for byte, proves each read resolves through the source, and only then reports `success` with `moved_keys`, `bytes_moved` and the source cabinet's space before and after. Any failure rolls everything back.

A bad target (not a slot, or a slot that belongs to another host) answers `status: error` with a `guarded:` reason. No room answers `abort` with `insufficient_target_space` or `no_expansion_slot_has_room`.

### `collapse_drawer`

Takes `source_cabinet` and `path`, and undoes an expansion:

1. **Size preflight.** If the tree won't fit back in the source cabinet, the call is refused with `insufficient_source_space` before anything is written.
2. **Copy back.** The children are copied over their pointers first, and the root last.
3. **Verify.** Every key is compared byte for byte. A failure puts the pointers back and leaves the expansion untouched.
4. **Teardown.** The expansion's copies are removed, the expansion stamp comes off VolumeInfo, and the slot is dismounted. `slot_torn_down` reports it. If the slot doesn't confirm its teardown, the answer is `warning`: the drawer is back and verified, and `expansion_sitrep` shows the slot.

### Move, copy and delete in an expanded tree

`get`, `list`, `move`, `copy` and `delete` work on the real drawers wherever they live. A destination under an expanded root lands in its expansion. Every write is size-checked per destination cabinet before anything is written, and a failed write is taken back. `move` and `delete` drop the source pointers. An operation that empties an expansion (moving or deleting the expanded root) tears it down, so no orphan is left behind.

Softlinks inside an expanded tree are ordinary drawers. `set_mount` and `remove_mount` on a key under an expanded root act in the expansion that holds the tree. `delete` removes a softlink. `move` and `copy` refuse one as they refuse any mount (`force_action` carries the pointer as is). `expand_drawer` and `collapse_drawer` carry softlinks unchanged, and refuse one that would point at its own cabinet afterwards.

**Upgrading:** a slot stamped by the older `expand_drawer` now answers with its host's ACL. The class stamped on the slot itself no longer applies.

---

## stack= Routing

The `stack` field on `zen_dojotools_filecabinet` determines the backend:

| `stack` value | Routes to | Notes |
|---------------|-----------|-------|
| `cabinet` (default) | `zen_sutra_filecabinet` | Always available |
| `wiki` | `zen_sutra_wikijs` | Optional; requires WikiJS integration |
| `all` | Read-only aggregate | List, health, stacks_by_anchor only |

`mode=publish` and `mode=unpublish` publish or unpublish a wiki page or a whole path ([Wiki.js](../plugins/wiki_js.md#published-and-unpublished-pages)). `stack=wiki` is how FileCabinet provides wiki surface access. There is no separate `zen_dojotools_wikijs` script. Specify `stack=wiki` explicitly for all wiki operations — the default is `cabinet`.

Cross-stack copy and move are supported via `destination_stack`.

---

## Action Model

`mode` names the action on both the agent-facing tool and the engine (`mode: get`, like every other tool). `action_type` is a legacy alias and still works, so existing callers are unchanged; new code uses `mode`, and `write_mode` for merge or replace.

### Action Aliases

| Alias | Resolves to |
|-------|-------------|
| `read` | `get` |
| `write` | `upsert` |
| `scan` | `list` |

### `manifest`
Delegates to `zen_dojotools_manifest`. Returns the full Cabinet manifest. Supports `show_hidden_volumes` and `show_stacks`.

### `get`
Read a specific drawer (alias `read`). Returns `value`, `tags`, `updated_at`, the drawer's expiry from `meta`, and optionally `drawers` (immediate children) and `subdrawers` (full CabCeption paths) if the key has children.

Mount traversal is transparent — if the drawer is a VirtualDrawer, FC follows the chain and returns the resolved value with `mount_traversal` metadata. If it is a LiveDrawer with a warm cache hit, FC fires the tool call and returns the result.

### `list`
List all non-system drawers in a volume. Supports `path_prefix` to filter by key prefix. Returns `key`, `title`, `description`, `created_at`, `updated_at` and `bytes` for each drawer, `tree_bytes` for a drawer with children, plus `total_bytes` and the ten largest keys (6.41.0).

### `create`
Requires `path` and `value` (or `title`/`description`). Errors if the key already exists — use `upsert`, or `force_action: true` to overwrite the whole drawer.

### `update`
Full overwrite of an existing drawer. Default `write_mode` is `replace`. Pass `write_mode: merge` to deep-merge instead. Answers `not_found` and logs a warning if the key does not exist — use `upsert`, or `force_action: true` to create it.

### `upsert`
Creates if absent, updates if present (alias `write`). Default `write_mode` is `merge` (deep-merge into existing value). Pass `write_mode: replace` to replace. Atomic — no separate existence check needed from the caller.

### `delete`
Removes the drawer, prunes `_label_index`, verifies deletion, then cascades to all children via prefix scan. The answer counts the children removed in `children_deleted`.

### `move`
Transfers a drawer to `destination_path` (same cabinet) or `destination_volume_entity_id` (cross-cabinet). A destination that resolves to the source key refuses with `code: same_key`. Cascades to all children. The drawer and every child keep their `meta` and their own `acl`, so a move never declassifies a drawer. Each child write is verified before the source child is deleted. Label index is migrated: source index is pruned, destination index is updated with moved labels.

**Mounted drawer protection:** If the drawer is a VirtualDrawer or LiveDrawer, `move` returns `status: error, code: mounted_drawer` with the mount type. Use `set_mount` at the destination key + `delete` at the source instead. Pass `force_action: true` to bypass — the full mount config transfers intact (the mount_point structure moves with the entry, not just `.value`). Without `force_action`, the operation is hard-blocked; a plain move without it would silently strip the mount config, leaving a dead entry at the destination.

### `copy`
Copies a drawer to `destination_path`, or into another cabinet with `destination_volume_entity_id`. Cascades the subtree; a cross-cabinet copy writes the children into the destination. The drawer and every child keep their `meta` (expiry) and their own `acl`, so a copy never declassifies a drawer. If no `tags` are supplied, the source drawer's existing labels are inherited at the destination. A destination write the cabinet never confirms answers `write_unverified`, and the copy then skips the labels and children.

**Mounted drawer protection:** Same guard as `move`. Copying a mount without `force_action: true` is blocked to prevent silent mount config loss at the copy destination.

### `relabel`
Updates the `_label_index` for an existing drawer without touching its value. Use this to fully replace a drawer's labels rather than adding to them. Takes a key an expansion holds.

### `search`
Label match via `_label_index` (pass `anchor_ids`) plus full-text scan against key, title, content, and description (pass `query`). Both filters can be combined. Search reads the real drawers behind an expanded root, and a label match finds nested (`a/b`) drawers.

### `clone`
Copies the full content of one cabinet into another. Health checks run on both source and destination before any write.

- Copies all non-system drawers from source to destination
- Mount point drawers are copied through (noted in response as `mounts_copied`)
- Blocked if source and destination are the same cabinet

**GUID transfer** (optional, requires `transfer_guid: true` + `force_action: true`):
- Moves GUID ownership from source to destination — Highlander mode
- Clears source drawers after transfer
- Marks source VolumeInfo with `needs_restamp: true` so the stamper assigns a new identity on next pass

> **Known limitation:** Large cabinets (10+ drawers) may exceed script timeout during a GUID transfer pass. If Highlander returns `{}` or times out, use a standard clone to move the data, then manually stamp the destination. Data gets there intact — you lose single-step atomicity.

### `set_mount`
Creates a VirtualDrawer or LiveDrawer at the specified key.

- Cross-cabinet redirect mount: requires `key` + `target_guid`
- Tool-call (LiveDrawer) mount: requires `key` + `fc_args`
- Blocked if `target_guid` resolves to the same volume (loop guard)
- Blocked if the key exists and is not already a mount point, unless `force_action: true`
- Refused with `split_tree_refused` when the key has data at or under it in this cabinet; `force_action` doesn't bypass it (6.43.0)

### `remove_mount`
Removes a mount point drawer. Errors if the key does not exist or is not a mount point. Refuses the pointers `expand_drawer` made; use `collapse_drawer`, `move` or `delete`.

### `mount_cabinet`
Transitions a cabinet from `online_unmounted` to `online_mounted`. Idempotent if already mounted.

### `dismount_cabinet`
Transitions a cabinet to `online_unmounted` (puts it in the stacks). Blocked if:
- The cabinet holds a `zen_default_*` label
- The cabinet is a pipeline cabinet (`zen_dojo_cabinet` or `zen_kata_cabinet`) and the summarizer pipeline is live

### `set_cabinet_ro`
Stamps `cabinet_ro: true` in the cabinet's `AI_Cabinet_VolumeInfo.flags`. Blocked on `sensor.zenos_system_cabinet`.

### `expand_drawer` / `collapse_drawer`
Moves a root drawer and its tree into an expansion slot, and back. See [Expansions](#expansions--expand_drawer-and-collapse_drawer).

### `inspect`
Returns the Lens Bus registry entry for the FileCabinet provider. Surfaces subdrawers inline when called on a CabCeption path.

### `health`
- No `volume_entity_id` → system-wide cabinet status: mounted/unmounted counts, pipeline switch states
- With `volume_entity_id` → single-volume availability check

### `register` / `unregister`
Lens Bus registration. Registers or removes the FileCabinet provider entry in the household cabinet's `lens_registry` drawer.

### `stacks_by_anchor`
Lens Bus provider: returns cabinet volumes matching the given anchor (label by default). Used by the Lens Bus to discover evidence sources.

### `audit`
Returns the FileCabinet provider's security and content policy declaration.

---

## Output Structure

All outputs follow a consistent envelope:

```json
{
  "status": "success|warning|error|info|not_found|not_supported",
  "tool": "zen_sutra_filecabinet",
  "action": "<action performed>",
  "key": "<drawer key>",
  "volume": "<entity_id>",
  "value": {},
  "title": "",
  "description": "",
  "created_at": "",
  "updated_at": "",
  "expires_after": null,
  "no_autoexpire": false,
  "no_autorecycle": false,
  "tags": [],
  "has_children": true,
  "subdrawers": ["parent/child1", "parent/child2"],
  "drawers": {"child_key": {"is_mount": false, "updated_at": "..."}},
  "mount_traversal": {},
  "write_verified": true,
  "health_snapshot": {},
  "trace": {"caller_token": ""}
}
```

Fields present depends on the action. `value` is present on `get`. `write_verified` is present on writes; an unconfirmed write answers `status: error` with `code: write_unverified`. `has_children` and `subdrawers` are present only when children exist. `children_deleted` is present on delete, and `acl_audit` only when the ACL gate would deny or ask (see below).

---

## Access Control (ACL v2)

FileCabinet enforces the ACL record Identity writes: VolumeInfo `acls` `{v: 2, owner, prime, partners, ops}`, with cabinet GUIDs as principals, plus the cabinet's `class`. `ops` holds one rule per op class, `{cert, ack, who}`. `who` may list GUIDs, `*`, `@owner`, `@prime`, `@partner`, `@self`, `@internal` (any tool calling the engine) or `@tool:<script>`; an empty `who` means admin door only. A drawer's envelope `acl` may set `ops` only.

Each op resolves on its own: a built-in lock, else the drawer's rule, else the cabinet's, else the default row for the cabinet's class. The class defaults and the built-in locks (`zen_ai_certs`, `integrations_config` and `alert_response_*` take writes only from tools; `cert_admin_console_bypass` and `fc_acl_mode` only from the admin door) are tabled in [zenos_cabinets.jinja](../custom_templates/zenos_cabinets_jinja.md#acl-v2). A caller matched by `@tool:<script>` passes on that tool's own gates, with no rule cert or ack.

| Op | Actions |
|---|---|
| `r` | get, list, search and other reads |
| `w` | create, update, upsert, relabel, set_mount, the copy destination |
| `d` | delete, move, remove_mount |
| `a` | mount_cabinet, dismount_cabinet, set_cabinet_ro, expand_drawer, collapse_drawer, and any unknown action |

**Every hop is checked.** Each pointer a mount chain passes needs `r`, and the drawer the chain ends on needs the action's op. A caller that can't read a pointer doesn't get past it. `expand_drawer` checks `a` on the source.

**A pointer answers with its cabinet's ACL,** never a drawer `acl`. **An expansion answers with its host's ACL** (one hop; the answer names it in `inherited_from`). An expansion can't have an ACL of its own: Identity's `acl_set` and `take_ownership` refuse it and name the host. A drawer keeps its own `acl` wherever it lives, so a drawer-scope `acl_set` on an expanded key writes it on the copy in the expansion.

**A fresh install enforces; an upgraded one audits.** The gate's mode is the system cabinet's `fc_acl_mode` drawer, `{mode: audit|enforce}`. Only the admin door writes it, and a missing or unreadable drawer reads as audit. When Flynn sets up the system cabinet (a fresh install, or after `reset_all`), it writes the drawer as audit with `arm_on_acl_v2: true`, and Identity's `acl_migrate` turns an armed drawer to enforce once the ACL schema is current. An upgraded install has no drawer, so it stays in audit until an admin sets it.

| Mode | A deny | A rule that asks for a live ack |
|---|---|---|
| `audit` (default) | Let through; logged | Let through; logged |
| `enforce` | Refused: `status: error`, `guarded: the ACL denies ...` | Identity's `request_live_ack` asks the household admin every time (the console override stands in). Not granted: `status: denied` |

Either way, when the gate would deny or would ask, it logs `fc_acl_audit` (with the mode) and the answer carries:

```json
"acl_audit": {
  "mode": "audit|enforce",
  "action": "upsert",
  "origin": "agent|internal",
  "checks": [{"op": "w", "target": "...", "source": "builtin|drawer|cabinet|default", "via": "...", "why": "..."}],
  "would_deny": false,
  "reasons": [],
  "would_ack": false
}
```

To turn enforcement on, run the switch from a Home Assistant console session (Developer Tools). It refuses a call no user started, so no agent, script or automation can flip it:

```yaml
action: script.zen_admintools_prompt_loader
data:
  mode: fc_acl_mode
  action_type: enforce   # status | audit | enforce
```

`status` answers the mode, whether the drawer is set, and whether a fresh install armed it. `audit` is the rollback. Setting it by hand drops the arm flag, so your choice stands. The answer carries `was` and the `console_user` that set it. The admin door's own gate is separate and still audit only.

Read the record only through the CABS macros (`acl_record`, `acl_for`, `acl_check`); see [zenos_cabinets.jinja](../custom_templates/zenos_cabinets_jinja.md). Identity's `acl_migrate`, `acl_set` and `take_ownership` write it; see [Identity](zen_dojotools_identity_readme.md).

---

## Valid Drawer Contract

FileCabinet treats a cabinet as valid only when the target cabinet passes the Cabinet Specification and the requested drawer can be represented as a wrapper with a `value` field.

```json
{
  "drawer_name": {
    "value": {},
    "timestamp": "2026-06-16T12:00:00-05:00"
  }
}
```

The nested `value` may be an object, array, string, number, boolean, or null. Higher-level tools impose stricter shapes:

| Drawer Kind | Expected Payload |
|---|---|
| `_user_profile` | Mapping with person/profile fields |
| `_family_profile` | Mapping with family display metadata |
| `_household_profile` | Mapping with household name/address/timezone fields |
| `members` | Mapping with `users`, `ai_users`, and `families` lists |
| `zenai_essence` | AI persona essence in `core / jacket / companion` shape |

For the full cabinet validity rules, see [Cabinet Specification](../cabinets/cabinet_spec.md). For identity-specific drawer shapes, see [Profile Editor](zen_dojotools_profile_readme.md) and [Identity](zen_dojotools_identity_readme.md).

---

## Visibility Model

Drawers in a cabinet have three visibility tiers:

| Tier | Description |
|------|-------------|
| Active / described | Regular drawer with `title` or `description` in the envelope; surfaced by list and inspect |
| Hidden / undescribed | Regular drawer with no title/description; surfaced by list but not featured in summaries |
| System-protected | `AI_Cabinet_VolumeInfo`, `meta`, `_label_index` and `_zen_relationships` are refused (`protected_drawer`); write them through the admin door. `sensor.zenos_system_cabinet` is hard read-only |

---

## Labeling Model

Drawer labels live in the volume's `_label_index` drawer, not on the drawer itself:

```
_label_index.value = { "profile": ["my_drawer"], "preferences": ["my_drawer", "settings"] }
```

Labels are:
- trimmed
- lowercased
- slugified
- filtered to system-wide available labels (unless `create_label: true`)
- attached at drawer creation, update, upsert, or copy

Label targets for `search` support:
- comma-separated string
- newline-separated string
- list format
- slugified comparison

Use `relabel` to fully replace labels on a drawer (the index is rebuilt from scratch for that key). Adding `tags` on create/update/upsert is additive — it appends, not replaces.

---

## GC Lifecycle

Drawers support two GC fields set on write:

| Field | Behavior |
|-------|----------|
| `expires_after` | ISO 8601 datetime after which the drawer may be GC'd |
| `no_autoexpire` | `true` suppresses auto-expiry even past `expires_after` |
| `no_autorecycle` | `true` suppresses the auto-recycle pass |

These fields are stored in the drawer's `meta` by the Sutra and reported by `get`. GC runs independently; FC does not enforce expiry at read time.

### GC Operator (`zen_dojotools_kata_gc`)

`zen_dojotools_kata_gc` is a **MCP-exposed, destructive operator**. It is the only tool that permanently deletes or recycles kata drawers. It must not be called without operator intent.

| Mode | What it does | Destructive? |
|------|-------------|--------------|
| `gc` | Evict expired drawers from the kata cabinet | **Yes — permanent delete** |
| `recycle` | Move a named drawer to `.recycle/<key>` (soft delete) | Yes — drawer is hidden |
| `hide` | Rename drawer to `.hidden/<key>` (suppress from GC) | Yes — path change |
| `unhide` | Restore a hidden drawer to its original key | No |

**Guardrails:**

- Always run with `dry_run: true` first. The response shows exactly which drawers would be evicted with their age and reason — no changes are made.
- `gc` mode only evicts drawers whose `expires_after` timestamp has passed **or** whose age exceeds `max_age_hours`. It never evicts drawers with `no_autoexpire: true`.
- `recycle` and `hide` require an explicit `key`. They do not operate on trees — only the named drawer is affected. Children are **not** cascaded.
- There is no undo for `gc`. Recycled drawers (`.recycle/<key>`) can be restored manually via FileCabinet `move`, but GC-evicted drawers are gone.
- This tool is **operator-only**. Agents should not call it autonomously. If an agent needs to clean up its own session state, it should set `expires_after` on write and let the scheduler-driven GC handle eviction.

**Scheduled GC:** The system scheduler calls `zen_dojotools_kata_gc mode=gc` daily (via `dojotools_core.yaml` automation). Manual invocation is for maintenance or emergency use only.

---

## Safety Features

### Health Blocking
Writes blocked when:
- volume health status is `error`
- GUID mismatch
- `writeable` flag is false
- storage warning (unless `force_action: true`)
- `cabinet_ro` flag set (unless volume is syscab, in which case no flag helps)
- per-drawer `meta.ro` flag

### Write Verification
Every write uses `wait_template` (30-second timeout) to confirm the updated timestamp is visible in state before returning. `write_verified: true` in the response means the post-write read confirmed the change landed. Otherwise the answer is `status: error`, `code: write_unverified`, and a warning is logged.

### Cabinet Guards
The cabinet itself refuses a write past its size cap (196,608 bytes, with a soft warning at 163,840), and a write to a cabinet whose contents are unknown at boot, leaving the cabinet as it was. FileCabinet answers `write_unverified`.

### Move Safety
For `move`, the destination write is verified before the source is deleted. If the destination write times out, the operation returns `status: partial` and leaves the source intact. No data loss on timeout.

### Child Cascade
`delete`, `move`, and `copy` cascade to children via prefix scan. For `move`, each child write is individually verified before its source is deleted.

### Concurrent-Operation Awareness
Script-level `mode: queued` (Sutra) and `mode: parallel` (DojoTool) prevent deadlock while allowing concurrent callers.

### JSON Validation
Malformed JSON always returns a structured error — never a partial write.

---

## Usage Examples

### List drawers in a volume
```yaml
mode: list
volume_entity_id: sensor.household_cabinet
stack: cabinet
```

### Read a drawer
```yaml
mode: get
volume_entity_id: sensor.household_cabinet
path: favorite_color
stack: cabinet
```

### Read a CabCeption nested drawer
```yaml
mode: get
volume_entity_id: sensor.my_cabinet
path: character_sheet/inventory
stack: cabinet
```

### Read drawers by label
```yaml
mode: search
volume_entity_id: sensor.household_cabinet
anchor_ids: "profile, preferences"
stack: cabinet
```

### Create a drawer
```yaml
mode: create
volume_entity_id: sensor.household_cabinet
path: favorite_color
value: "blue"
tags: "preferences, profile"
stack: cabinet
```

### Upsert a drawer (atomic create or update)
```yaml
mode: upsert
volume_entity_id: sensor.household_cabinet
path: settings
value:
  theme: dark
  language: en
tags: preferences
stack: cabinet
```

### Update with explicit replace mode
```yaml
mode: update
volume_entity_id: sensor.household_cabinet
path: settings
value:
  theme: light
write_mode: replace
stack: cabinet
```

### Delete a drawer (cascades to children)
```yaml
mode: delete
volume_entity_id: sensor.my_cabinet
path: character_sheet
force_action: true
stack: cabinet
```

### Move a drawer (same cabinet)
```yaml
mode: move
volume_entity_id: sensor.source_cabinet
path: settings
destination_path: settings_archive
stack: cabinet
```

### Move cross-cabinet
```yaml
mode: move
volume_entity_id: sensor.source_cabinet
path: settings
destination_path: settings
destination_volume_entity_id: sensor.dest_cabinet
stack: cabinet
```

### Copy a drawer
```yaml
mode: copy
volume_entity_id: sensor.household_cabinet
path: template_profile
destination_path: user_profile_copy
stack: cabinet
```

### Relabel a drawer
```yaml
mode: relabel
volume_entity_id: sensor.household_cabinet
path: my_drawer
tags: "profile, active"
stack: cabinet
```

### Set a VirtualDrawer (cross-cabinet mount)
```yaml
mode: set_mount
volume_entity_id: sensor.my_cabinet
path: shared_config
target_guid: "abc-123-def-456"
stack: cabinet
```

### Set a LiveDrawer (tool-call mount)
```yaml
mode: set_mount
volume_entity_id: sensor.my_cabinet
path: live_inventory
fc_args: >
  {
    "tool": "zen_dojotools_inventory",
    "params": {"mode": "summary"},
    "cache": {"ttl_seconds": 300}
  }
stack: cabinet
```

### Remove a mount point
```yaml
mode: remove_mount
volume_entity_id: sensor.my_cabinet
path: shared_config
stack: cabinet
```

### Clone a cabinet (content copy)
```yaml
mode: clone
volume_entity_id: sensor.source_cabinet
destination_cabinet: sensor.dest_cabinet
stack: cabinet
```

### Clone with GUID transfer (Highlander mode)
Moves identity ownership. Source is cleared and marked for restamping.
```yaml
mode: clone
volume_entity_id: sensor.source_cabinet
destination_cabinet: sensor.dest_cabinet
transfer_guid: true
force_action: true
stack: cabinet
```

### Mount a cabinet
```yaml
mode: mount_cabinet
volume_entity_id: sensor.expansion_cabinet_1
stack: cabinet
```

### Dismount a cabinet
```yaml
mode: dismount_cabinet
volume_entity_id: sensor.expansion_cabinet_1
stack: cabinet
```

### System-wide health check
```yaml
mode: health
stack: cabinet
```

### Single-volume health check
```yaml
mode: health
volume_entity_id: sensor.household_cabinet
stack: cabinet
```

### Full cabinet manifest
```yaml
mode: manifest
stack: cabinet
```

### Wiki read (stack=wiki)
```yaml
mode: get
path: /projects/my-page
stack: wiki
```

---

## Field Reference

| Field | Required | Description |
|-------|----------|-------------|
| `mode` | yes | Action to perform. Aliases: `read`=`get`, `write`=`upsert`, `scan`=`list`. `action_type` is the legacy name and still works |
| `write_mode` | no | `merge` (deep-merge into the existing value) or `replace`. Omit for the action's default: `update` replaces, the rest merge |
| `stack` | no | `cabinet` (default) \| `wiki` \| `all` |
| `volume_entity_id` | for cabinet | Real cabinet sensor entity_id (e.g. `sensor.zenos_expansion_cabinet_1`). Do not pass resolver sensors. A one-item list, or a JSON list string (how an MCP client sends an array), is read as its first entry. |
| `path` | varies | Drawer key (cabinet) or page path (wiki). Segments slugified individually; `/` preserved as CabCeption separator |
| `value` | for writes | Drawer content. Native dict/list/string/number — do NOT `\| tojson` before passing |
| `title` | for create/upsert | Document or drawer title |
| `description` | no | Short description |
| `merge` | no | Legacy: `true` = deep-merge, `false` = replace. Use `write_mode` |
| `tags` | no | HA label names. Comma-separated string or list. Additive on write; use `relabel` to fully replace |
| `create_label` | no | `true` = auto-create HA labels not yet in registry |
| `destination_path` | for move/copy | Target key (same-stack) |
| `destination_stack` | no | `wiki` or `cabinet` for cross-stack copy/move |
| `destination_volume_entity_id` | for cross-cab | Target cabinet entity for cross-cabinet move/copy. A list or JSON list string is read as its first entry, as for `volume_entity_id` |
| `destination_cabinet` | for clone | Target cabinet entity for clone |
| `path_prefix` | no | Filter `list` results to keys starting with prefix |
| `query` | for search | Text to match against key, title, content, description |
| `anchor_type` | no | Lens anchor type: `label` (default) \| `concept` \| `area_id` \| `zone` \| `person` |
| `anchor_ids` | for search/stacks_by_anchor | Comma-separated or JSON array of anchor IDs |
| `target_guid` | for set_mount | Cabinet GUID for cross-cabinet VirtualDrawer mounts |
| `fc_args` | for LiveDrawer | JSON object with `tool`, `params`, `cache` for tool-call mounts |
| `force_action` | no | `create`: overwrite existing key. `set_mount`: overwrite non-mount. `clone`: implied by `transfer_guid` |
| `expires_after` | no | ISO 8601 datetime after which drawer may be GC'd |
| `no_autoexpire` | no | `true` suppresses GC expiry |
| `no_autorecycle` | no | `true` suppresses GC recycle |
| `show_hidden_volumes` | no | `manifest`: include hidden/system volumes |
| `show_stacks` | no | `manifest`: include `online_unmounted` cabinets |
| `transfer_guid` | no | `clone`: Highlander mode — GUID travels to destination. Requires `force_action: true` |
| `caller_token` | no | Governance stub — echoed in response trace |

---

## Why FileCabinet Exists

The FileCabinet module is the crew's **write-controller**, the system's filesystem driver, the data gatekeeper.

It enforces:
- health
- safety
- consistency
- structure
- label intelligence
- schema boundaries
- child cascade integrity
- mount traversal and loop detection
- concurrent write protection

Without FileCabinet:
- drawers could corrupt
- labels could become inconsistent
- manifests could desync
- volumes could lose schema integrity
- agents could overwrite each other
- child trees would be left as orphans on delete
- mount chains would loop forever

This is the **authoritative, hardened interface** that lets the crew mutate state without breaking their world.

---

## Troubleshooting

### Cabinet data disappeared after restart
Data written to a cabinet is gone after an HA restart. This is most likely a recorder timing issue — new entities may not have completed a write cycle before the restart. Don't write anything critical to a cabinet in the same session it was created. Let the install settle first.

### Cabinet appears unavailable / health sensors show errors that don't match
Check for a `_2` duplicate in Settings → Entities. This happens when the canonical entity name was already in the registry from a previous install. Your package is wired to `sensor.zenos_dojo_cabinet` but HA is serving `sensor.zenos_dojo_cabinet_2`. You'll spin forever with no obvious error.

Fix: confirm you have a backup, then Settings → Entities → find the `_2` entity → delete or reset via UI. Restart HA. The cabinet re-attaches to the correct entity ID and state restores from recorder.

> Back up before touching the entity registry. No backup, no recovery path.

### Write returns `volume not healthy` but the cabinet looks fine
Check `_h.get('writeable', true)` in the health snapshot. A cabinet that is `online_mounted` but has `writeable: false` in its health attribute will block all writes without a visible error message. Inspect the cabinet entity's `health` attribute directly in Developer Tools → States.

### Mount traversal returns `loop_detected`
Two drawers are pointing at each other via `mount_point`. Use `remove_mount` to clear one of the pointers and re-wire the chain. The traversal aborts at depth 8 even without a strict loop.

### LiveDrawer returns `tool_call_blocked`
The `fc_args.action_type` or `fc_args.tool` is not in the `fc_mount_callout_whitelist` stored in `sensor.zenos_system_cabinet`. Check the whitelist value in Developer Tools, add the tool to the allowed list, or have the tool declare the mode with a cert that allows stage `l` (see above), then retry.

### dismount_cabinet blocked: pipeline is live
Turn off the summarizer pipeline switches first. The error message names the specific switches that are on. Use `zen_dojotools_systemtools` (tool=select_control, mode=toggle) or the HA helper UI to disable them, then retry the dismount.

### CabCeption children not found after move
If a `move` times out mid-cascade, the parent has moved but some children may remain at their source keys. Run `list` on the source cabinet with `path_prefix` set to the old parent key to find stranded children, then move them individually.

---

## Tapestry — `mode=weave` (v6.2.0)

Tapestry is a read-only report compiler on FileCabinet. It composes multiple cabinet drawers — from any combination of cabinets — into a single compiled nested dict. Definitions are stored as labeled drawers (`zen_tapestry` label) and executed by name.

### Three Tapestry Modes

| Mode | What It Does |
|------|-------------|
| `weave` | Execute a stored or inline definition. Pass `weave_drawer=` (name of a drawer containing a definition), `weave_label=` (find definition by label), or inline `weave_sources=` (JSON sources array). |
| `weave_preview` | Dry run: compile + size check + depth_map + `preview_token`. No side effects. Always run this before `weave_save`. |
| `weave_save` | Write a definition to a cabinet drawer. Requires `preview_token` (generated by `weave_preview`, valid for the current clock minute) + `force_action: true`. |

### Tapestry Fields

| Field | Description |
|-------|-------------|
| `weave_drawer` | Name of a stored definition drawer to execute |
| `weave_label` | Label to find a stored definition — first match wins |
| `weave_sources` | Inline JSON sources array (bypasses stored definition) |
| `weave_max_depth` | Max recursion depth: 1–3 (default 2). Depth 3 = 3 unrolled passes. |
| `preview_token` | Required by `weave_save`. Derived from `weave_preview` — no crypto, clock-minute + source fingerprint. Expires at minute rollover. |

### Definition Schema

Stored as a drawer value (JSON):

```json
{
  "sources": [
    {
      "key": "os",
      "cabinet": "sensor.zenos_system_cabinet",
      "drawer": "os_release",
      "mask": ["os_version", "build"],
      "rename": {"os_version": "version"}
    },
    {
      "key": "nested",
      "weave": "another_tapestry_drawer_name"
    }
  ],
  "description": "optional label shown in preview"
}
```

`mask` is required on any source drawer with more than 20 keys. `rename` maps old keys to new keys after masking.

### Hard Limits

- Max 10 sources per definition
- Max depth 3 (unrolled recursion — 3 passes, cycle detection across all passes)
- Output truncated at 8KB (`truncated: true` + `dropped_sources` list in response)
- Any output >2KB: response includes `virtual_drawer_hint` with a call shape to save the result as a LiveDrawer

### Access

`weave` and `weave_preview` check read (`r`) on every source drawer and every nested definition for the caller, the same check a `get` runs. Denied sources are logged to `fc_acl_audit`. With `fc_acl_mode` enforce their content is never read, and each one is listed in `errors` as `acl_denied`.

### Tapestry Implementation Notes

**CabCeption path keys must not be slugified whole.** `key | lower | slugify` converts `/` to `-` — a lookup for `scratch/zen_os_snapshot` becomes `scratch-zen-os-snapshot` and misses. Correct pattern: `key.split('/') | map('lower') | map('slugify') | join('/')`. Applies at all weave compile pass sites (definition load, passes 0/1/2 for both drawer and nested weave reads).

**`weave_label` reads `_label_index`, not HA entity labels.** FC's `tags:` on upsert updates the cabinet's `_label_index` drawer — it does NOT apply HA entity labels to the cabinet sensor. `weave_label` looks up the label key in each cabinet's `_label_index` drawer directly, then reads only the listed drawer names. `label_entities()` is not the canon here.

### What Tapestry Is For

Tapestry is how you build a composed knowledge surface from multiple live drawers without writing a custom tool call for each combination. The first real Tapestry definition (`scratch/zen_os_snapshot`) composes system cabinet + household cabinet slices into a single coherent snapshot. Because the definition is stored as a labeled drawer, Friday can discover and execute it by name — she doesn't need to know which cabinets are involved.

---

## `fleet` and `expansion_sitrep` Modes

`fleet` and `expansion_sitrep` are MCP-exposed modes for cabinet fleet management and expansion cabinet status respectively. Both modes delegate to the Sutra and appear in the MCP schema selector after a script reload.

| Mode | What It Does |
|------|-------------|
| `fleet` | Lists all known cabinet volumes with health, mount state, GUID, and capacity. System-wide view. Names the five largest drawers of any cabinet over 70% full (6.41.0), and reports a split tree as a broken mount (6.43.0). |
| `expansion_sitrep` | Returns the status of all expansion cabinet mounts: which are online_mounted, which are online_unmounted (stacks), which have pending mount activation, what each slot holds, and how full it is. |

---

## Version History

| Version | Change |
|---------|--------|
| v6.40.0 | Calls into the optional Wiki.js plugin are skipped when it isn't installed. A missing script raised an error `continue_on_error` doesn't catch, which stopped the whole call. |
| v6.39.0 | A live KFC mount honours its stored `meta.enabled`. |
| v6.2.0 | **CabCeption + Tapestry.** Nested drawer trees via `/` path separator. `get` returns `subdrawers`+`has_children` when children exist (additive). `move`/`delete`/`copy` cascade to all children via prefix scan. `move` child writes verified before source delete. `copy` cascades subtree. `inspect` surfaces subdrawers inline. **Tapestry:** `weave`/`weave_preview`/`weave_save` modes — multi-cabinet drawer composer; definitions stored as `zen_tapestry`-labeled drawers; cycle detection; depth 3 unrolled; `preview_token` gate on save. `move`/`copy` now blocked on mounted drawers (VirtualDrawer/LiveDrawer) by default — requires `force_action: true` to transfer mount config intact. `fleet` and `expansion_sitrep` added to MCP enum. |
| v6.1.2 | v5-parity repair pass (A1–A11). |
| v6.0.0 | **Major rewrite.** Two-script architecture: `zen_dojotools_filecabinet` (MCP face) + `zen_sutra_filecabinet` (internal terminus). `stack=` routing. `stack=wiki` absorbs the wiki surface — the standalone MCP-exposed wiki tool was retired in favor of this routing; the underlying `dojotools_wikijs.yaml` package (sutra layer + internal GraphQL root broker `zen_root_wikijs`) was NOT retired and remains active infrastructure beneath `stack=wiki` — see [wiki_js.md](../plugins/wiki_js.md). `upsert` action added. LiveDrawer / VirtualDrawer support via `set_mount`/`remove_mount`. `dict-in/dict-out` contract (no `tojson` before passing value). `content` key retired from GET response — callers read `.value`. `mount_cabinet`/`dismount_cabinet` actions. Lens Bus integration (`stacks_by_anchor`, `register`, `unregister`, `inspect`, `audit`). |
| v4.7.2 | `key='*'` preserved through slugify; both `'*'` and `''` route to directory listing without erroring. |
| v4.7.1 | **Write-lockout hotfix.** `mode: queued / max: 2` prevents single-slot deadlock. Event dispatch `\| tojson` on CREATE + UPDATE. Verification comparison `\| tojson` on both sides — type-safe JSON string comparison. Root cause: v4.7.0 stored raw Python repr in cabinets; wait_template type mismatch caused 30s timeout → "Already running" floods → all writes dropped. v4.7.0 must not be deployed. |
| v4.7.0 | Global normalization. `set_timestamp` defaults to `true`. All writes produce `{value, timestamp, meta}` struct. `_` prefix reads no longer silently strip the underscore when `force_action` is omitted. |

---

## Cross-References

- [Cabinet Specification](../cabinets/cabinet_spec.md) — valid cabinet, drawer, person, family, household, and AI-user shapes
- [HyperIndex Overview](../zen_hyperindex/zen_hyperindex_overview.md) — how indexed entities and drawer blurbs feed graph reasoning
- [DojoTools Index](zen_dojotools_index_readme.md) — search/correlation layer that can request drawer blurbs through Inspect
- [DojoTools Inspect](zen_dojotools_inspect_readme.md) — expansion layer that asks FileCabinet for label-targeted drawer context
