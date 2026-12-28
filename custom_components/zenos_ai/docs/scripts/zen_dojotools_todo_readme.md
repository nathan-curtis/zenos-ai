# Zen DojoTools ToDo — v5.8.0

> **2027.1.0:** `mode=move` reorders one item within its list: `items=[title]` plus `position=top|bottom` or `after=<title or uid>`. It needs Spook and `zenos.agent.todo_control` level 1. A list that cannot be reordered, including Microsoft To Do lists, is refused with nothing changed. It never moves an item between lists. No successful move has been run on a live house yet.

> **2026.12.0 (5.6.2):** the generic reads (every list under a label, and one list with a wildcard) ask Home Assistant for both open and completed items and filter afterwards, so a read for status `completed` no longer comes back empty. This fixes the wrapper only; the Microsoft To Do integration itself reports its own completion state.

> **2026.12.0 (5.7.0):** the private writer is a queue, so a list write that hangs no longer blocks every later write. The tool refuses a sixth write while five are running or waiting (`backend_busy`, which now means the writer queue is full and names the depth). Each write carries the time its caller stops waiting, at most 20 seconds inside the 30 second call limit. A queued write that reaches the front after that time is refused `expired` (nothing was written) and is never written late. If a write's receipt does not arrive in time and the writer is still running, the caller stops the writer: that ends the hung call and clears the queue behind it, and the answer carries `writer_flushed: true` and says the writes waiting behind it did not run. The caller's own write stays uncertain (`write_unconfirmed`, or `dispatch_unconfirmed` when it never started) and is not retried; a request already on its way to the list service may still land, so read the list before any retry. A healthy but slow write that outlasts its caller's wait is cut off the same way.

> **2026.12.0 (5.6.0):** list writes go through one private writer that takes one write at a time, so a list service that doesn't answer can no longer pile up stuck runs. If the writer is busy the call answers `backend_busy` at once and changes nothing. A write that never started is `dispatch_unconfirmed`, and one that started but wasn't confirmed is `write_unconfirmed`. Neither is retried. The answer names what was done, what is uncertain and what was not attempted, with a `correlation` id and a `next_step`. Read the list before repeating an uncertain write.

> **2026.12.0 (5.5.3):** with no to-do list available, the tool answers `todo_unavailable` instead of failing. Room Manager, SpaMaster and Taskmaster carry on and say they couldn't read your lists.

> **2026.12.0 (5.5.0 to 5.5.2):** a list write is confirmed within 10 seconds (30 for the whole call) or answers `write_unconfirmed` and is logged, never retried. Calls run in parallel, so one stuck list no longer blocks the rest. Microsoft To Do lists are recognized, so `delete` removes items by id, completed ones included.

**File:** `packages/zenos_ai/dojotools/dojotools_todo.yaml`
**Script:** `zen_dojotools_todo`
**MCP-exposed — HA to-do list CRUD**

Wraps HA todo services with `continue_on_error` isolation so auth failures (401s from MS365, Google, or other integrations) return clean JSON errors instead of crashing the pipeline. Resolves list names and label targets automatically.

---


> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).
> **Response envelope (2026.10.0):** `zen_dojotools_todo` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Actions

| Action | Description |
|--------|-------------|
| `read` | Read items from one or all lists. Omit `list_name` or pass `*` for wildcard discovery. |
| `create` | Create one or more items. Accepts strings or `{item, due_date, description, reminder}` objects. Requires the `zenos.comms.todo_control` certification (level 1), which is in the `zenos_agent_basic` bundle, as of 2026.10.1 (it was `zenos.comms.pii_disclosure` level 1 before) — see the [Security Certification Manual](../getting_started/security_certification_manual.md). |
| `update` | Single-item full edit (rename, due_date, description, status) or bulk status update for multiple items. Also requires `zenos.comms.todo_control` (level 1). |
| `delete` | Delete item(s) by exact name. Requires the `zenos.comms.todo_control` certification (level 2) — irreversible item removal is its own risk axis, independent of `zenos.comms.pii_disclosure`; see the [Security Certification Manual](../getting_started/security_certification_manual.md). Uses `continue_on_error` — verify the list if auth is stale. |
| `help` | Return full field docs and examples. |

**Default:** `mode: read`

---

## Field Reference

| Field | Type | Description |
|-------|------|-------------|
| `mode` | select | `read`, `create`, `update`, `delete`, `move`, `help`. Deprecated aliases: `action_type`, `action`. |
| `list_name` | text | Friendly name or `todo.*` entity ID. Omit or `*` = wildcard (all lists). Alias: `list_id`. |
| `items` | list | Strings or `{item, status, due_date, description, rename}` objects. Bulk complete: multiple strings + `status=completed`. On `update` and `delete`, `{uid: <uid>}` names one item exactly: the `uid` a read shows (an MS365 read always carries it; a multi-list read needs `+task_ids`). |
| `status` | text | `needs_action` (default) or `completed`. Complete: `mode=update items=['Name'] status=completed list_name='X'`. Bulk update: applies to all `items`. |
| `due_date` | text | ISO `YYYY-MM-DD`. Create or single-item update only. |
| `description` | text | Notes text. Create or single-item update only. |
| `rename` | text | New title. Single-item update only. |
| `label_targets` | list | HA label names — reads across all `todo.*` entities carrying those labels. Comma-separated or newline-separated string also accepted. |
| `reminder` | text | MS365 only: ISO datetime. Routes create through `ms365_todo.new_todo`. |
| `caller_token` | text | Opaque pass-through token. |

---

## Name Resolution

`list_name` accepts friendly name or `todo.*` entity ID. The script normalizes to `todo.<name_slugified>` and validates against live `states.todo`. If the entity doesn't exist, returns `{status: error, message: "list_not_found"}`.

**Label targeting:** `label_targets` fans out to all `todo.*` entities carrying those HA labels. Useful for reading across a logical group of lists (e.g. all household chores lists tagged `zen_chores`).

---

## `continue_on_error` Behavior

All write actions (`create`, `update`, `delete`) use `continue_on_error: true` on the underlying HA service calls. This means:

- Auth failures (401s from expired MS365/Google tokens) return a clean `{status: error, message: "auth_failure"}` response rather than crashing the calling script.
- If an item fails mid-batch, remaining items still attempt to execute.
- After an auth failure, verify the list manually — items may not have persisted.

**To fix auth failures:** re-authenticate via **Settings → Integrations** for the affected integration.

---

## MS365 Support

When `list_name` resolves to an entity in the `ms365` integration, `create` routes through `ms365_todo.new_todo` if a `reminder` field is provided. Standard HA `todo.add_item` is used otherwise.

---

## Examples

```yaml
# Read all lists
mode: read

# Read one list
mode: read
list_name: Household Chores

# Read across label-tagged lists
mode: read
label_targets: [zen_chores]

# Create an item with due date
mode: create
list_name: Household Chores
items:
  - Take out trash
due_date: "2026-05-25"

# Bulk complete multiple items
mode: update
list_name: Household Chores
items:
  - Task A
  - Task B
status: completed

# Single-item rename + update
mode: update
list_name: Household Chores
items:
  - item: "Old task name"
    rename: "New task name"
    due_date: "2026-06-01"

# Delete
mode: delete
list_name: Household Chores
items:
  - Old task
```

---

## Error Responses

| Error | Cause | Fix |
|-------|-------|-----|
| `list_not_found` | `list_name` doesn't match any `todo.*` entity | Check spelling; wildcard read returns all valid names |
| `auth_failure` | Integration token expired (401) | Re-authenticate via Settings → Integrations; verify list after write |
| `bulk_complex` | Bulk update with multi-field edit attempted | Send one item at a time for multi-field edits |
| `backend_busy` | The writer queue is full (the answer names how many writes are running or waiting). Nothing was changed | Try again shortly |
| `expired` | A queued write reached the front after its caller had stopped waiting. Nothing was written | Try again |
| `dispatch_unconfirmed` / `write_unconfirmed` | The write did not start, or started and was not confirmed in time. It may still land and is not retried | Read the list first; the answer carries `uncertain`, `not_attempted` and a `correlation` id |
| `write_rejected` | The writer refused the write (`reason` says why, for example `list_does_not_support_due_date` when the list cannot hold a due date, or `item_not_found` when an update or delete names an item that is not on the list, open or completed). Nothing was sent or changed for that item | Fix the request |
| `ambiguous_item` | An `update` or `delete` named an item by a name more than one item on the list carries. Nothing was changed; the error lists each matching `uid` and its due date | Send the one you mean as `{uid: <uid>}` |

---

## Version History

| Version | Change |
|---------|--------|
| v5.8.0 | 2027.1.0: `mode=move` reorders one item within its list. |
| v5.7.0 | 2026.12.0: the writer `zen_sutra_todo_writer` (1.1.0) is a queue; `backend_busy` means the queue is full, a late queued write is refused `expired`, and a write that does not confirm in time stops the writer and clears the queue (`writer_flushed`). The wait for one write is 20 seconds inside the unchanged 30 second limit. |
| v5.6.1 | 2026.12.0: an update or delete of an item that is not on the list is `write_rejected` (`item_not_found`), found before anything is sent; a Microsoft delete reads open and completed items so a completed item is deleted by its id (#10927). |
| v5.6.0 | 2026.12.0: list writes go through the private single-instance writer `zen_sutra_todo_writer`; `backend_busy`, `dispatch_unconfirmed`, `write_unconfirmed` and `write_rejected` with a `correlation` id, nothing retried (#10927). |
| v5.4.3 | 2026.11.1: `update` and `delete` take `{uid: <uid>}` to name one item exactly, and refuse a name more than one item carries (`ambiguous_item`, with the matching uids) instead of picking one. Delete still needs `todo_control` level 2. |
| v5.2.2 | 2026.10.1: `create` and `update` gated by `todo_control` level 1 instead of `pii_disclosure_control`; `label_targets` read fixed. |
| v5.2.0 | 2026.10.0: `delete` gated on the new `todo_control` certification (level 2). Response wrapped in the standard OS envelope. Header/`tool_manifest`/`help` versions aligned (previously 5.1.1 / 5.2.0 / 2.5.0). Description trimmed to point at `mode=help`. |
| v2.5.1 | `mode` is now the primary selector, matching the project-wide standard. `action_type`/`action` remain as deprecated, fully-supported aliases. |
| v2.5.0 | Discoverability: rich routing hints in script description + aliases so the LLM can route without calling `help`. Telegraphic field docs (bulk complete, complete-task shorthand). |
| v2.4.0 | Multi-entity read (`inspect_export`): `entity_ids[]` input, `include_task_ids` flag, `+task_ids` output opt-in. Used by Inspect domain context to feed `domain_context.todo`. |
| v2.3.0 | MS365 read: switched from `todo.get_items` to `all_todos` entity attribute. Fixes `due` returning `reminderDateTime` instead of `dueDateTime` on MS365 lists. |
