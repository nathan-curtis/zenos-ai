# ZenOS-AI Zammad (Radar) Plugin

> **2027.1.0:** (0.24.2 to 0.24.4) `ticket_search` applies `states` together with a query. `ticket_list` returns at most 100 rows a page, with `has_more` and `next_page`; `total_count` is the whole list and is null until the last page.

> **2027.1.0 :** (0.24.0) a ticket with a very long note thread opens again: an unpaged read returns the newest articles that fit and counts the rest in `older_omitted`.

> **2027.1.0:** (0.22.1) an operator waiver also accepts a ticket with no implementer on record.

**Version:** 0.24.0 (`zen_dojotools_servicedesk`; 0.11.0 to 0.24.0, 2027.1.0: bulk tag modes, paged article reads, one tag per triage dimension, honest search totals, one release tag, the work model and its gates; 0.10.3: `ticket_search` refuses a `field:` in the query that is not a Zammad search field (`status: error`, `error: unsupported_filter`, no tickets, and the accepted fields in the help) instead of answering with an empty list; use the `tags`, `states`, queue, owner and priority parameters; 0.10.1: a malformed or non-object `input_json` is refused with `guarded: input_json must be a JSON object` before any case runs; 0.9.0 and 0.10.0: scheduled decisions, `human_decision` and `duplicate_check`; 0.7.0 and 0.8.0: an Oracle decision host, see [Decisions (KF6.5)](#decisions-kf65)) / 1.0.0 (`zen_stack_radar`)
**Package:** `packages/zenos_ai/plugins/zammad/zammad.yaml`
**MCP-facing script:** `zen_dojotools_servicedesk`
**Lens Bus stack provider:** `zen_stack_radar`
**Internal REST broker:** `zen_sutra_zammad` (not MCP-exposed)

---

> **Response envelope (2026.10.0):** `zen_dojotools_servicedesk` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

Zammad is the service desk and fulfillment surface for ZenOS-AI, codename **Radar**. It handles help tickets, work requests, triage, and customer/org management via the Zammad REST API.

ZenOS exposes two layers:

* `zen_dojotools_servicedesk` — the full-featured MCP tool for explicit ticket operations (create, update, triage, search, close, etc.).
* `zen_stack_radar` — a thin Lens Bus adapter that maps generic Library verbs to servicedesk modes, for use when another tool (e.g., Library) needs to look up ticket evidence by HA anchor without calling servicedesk directly.

---

## zen_dojotools_servicedesk Modes

Use `mode=help` for the full field catalog. Key modes:

| Mode | Purpose |
|------|---------|
| `configure` | Write Zammad URL to household cabinet and test-connect. Also registers `zen_stack_radar` in the Lens registry. |
| `radar_setup` | Idempotent Radar initialization wizard. Sub-actions: `init` (find-or-create house/zenos personas, write `radar_defaults` to household cabinet), `map_queue` (assign default group/queue for house or zenos reporter), `set_org_default` (set default org for a persona), `inspect_queue` (read current queue config), `schema` (deploy the tool's own Zammad schema: creates the work-model typed Ticket fields that are missing with one migration step, adds missing select options, then reports whether the live schema matches; `dry_run` plans and writes nothing; the apply needs the service admin cert at level 2; idempotent). Input fields: `action` (default `init`), `dry_run` (schema), `house_email`, `dev_email` (persona email addresses). |
| `ticket_assign` | Assign a ticket to a Zammad agent by name, email, or HA person entity (`person.*`). Resolves the agent via the household roster. |
| `ticket_create` | Create a new ticket. Accepts `person_entity_id` for roster-based customer resolution or explicit `customer` email. Reporter shorthand: `reporter=house` (household persona) or `reporter=zenos` (dev persona) — bypasses group lookup; seeded by `radar_setup`. |
| `ticket_get` | Fetch a ticket including all articles, tags, and anchor context, and a `work` block: the work-model fields the ticket holds, each marked typed, legacy (only the old tag says it) or none, with any typed-versus-tag difference listed as divergent. |
| `ticket_find` | Search tickets by query string. |
| `ticket_list` | List tickets by state (open/closed/all). |
| `summary` | (0.6.0) One scored, read-only answer about the open work, from one search for new, open and pending-reminder tickets (up to 100): `urgency` 0 to 5, `action_required` (3 or more), `reasons[]` highest first (`escalated` 4, `servicedesk_unreachable` 3, `high_priority_new` 2 (a high-priority ticket still new), `reminder_due` 2, `new_tickets` 1, `stale_open` 1 for open and untouched 30 days), `attention[]` with ticket numbers and titles (no bodies), and `counts`. The seed of the `servicedesk` KFC. Asking needs no cert; the background summary needs `zenos.service.read`. |
| `kfc_manifest` | (0.6.0) The `servicedesk` KFC definition (ambient tier, seeded by `summary`, cert `zenos.service.read` level 1), consumed by `zen_dojotools_manifest mode=bootstrap_kfc`. |
| `ticket_search` | Structured Radar worklist search — filters by queue, state, owner, tags, and priority. Totals are honest (0.14.0): `total_known` is the exact count or null, never the page size; `total_at_least`, `coverage`, `has_more`, `next_page`, `truncated`, `pages_scanned` and `drift_suspected` say how much was read. It scans later pages up to `count_max_pages` (default 10, max 20). `expand=false` gives lean rows, and pages over 25 rows are lean unless `expand=true`. A failure returns null counts, not 0. `total_count` is the real total or null, so a caller that read it as the page size should read `count` or `page_count`. |
| `ticket_update` | Update ticket fields including group/queue move, org/customer reassignment, and pending time.. It also writes the standard work fields (work_kind, work_responsibility, rank, lane, module, milestone, release_train, responsible): each value is validated, expected_revision is required, work_revision is bumped and the write is read back. Lifecycle, resolution, acceptance, blocked, estimate and sprint fields are refused for now. |
| `batch_update` | Apply the same updates to multiple tickets in one call. |
| `ticket_close` | Set ticket state to closed. |
| `ticket_complete` | Add a completion receipt article, optionally tag/anchor, and close — all in one call. |
| `article_add` | Add an internal note or email reply to a ticket. |
| `articles_list` | List the articles on a ticket (0.12.0): `limit`, `order`, `cursor`, `preview_chars`, `snapshot` and `article_id`. Zammad has no server-side paging, so paging is local. `ticket_get` takes `articles=full\|preview\|none`. |
| `ticket_tag` | Add a tag to a ticket. Also takes `ticket_ids` (up to 40) with `tags` (up to 8), `dry_run`, and answers per ticket and per tag. A bad request is refused whole, and the call is idempotent (0.11.0). A release tag is mapped to the one canonical form; adding a different release tag to a ticket that already has one is a `conflict` and writes nothing. |
| `ticket_untag` | Remove a tag from a ticket. Needs `ticket_id` and `tag`, or `ticket_ids` and `tags` for a bulk call. The tag is read literally, so a legacy release tag can be removed. On a ticket that holds the typed field, a legacy tag can be removed only when it disagrees with that field. |
| `ticket_retag` | Replace one tag with another, for example moving a ticket between release trains. Needs `ticket_id`, `from_tag` (removed) and `tag` (added), and the two must differ. It adds `tag` first and removes `from_tag` only if the add succeeded, so a ticket never ends up with neither. The response carries `added`, `removed` and both HTTP statuses. |
| `triage_set` | Record structured Radar triage metadata (rank, lane, sequence, blocked_by, milestone, release_train) as deterministic `radar_*` tags plus a receipt note. It keeps exactly one tag per dimension: it adds and verifies the new one before removing the old, reads back, and reports success only when verified (0.13.0), so a failed write is `partial` or `error`. It checks rank, lane, milestone and release_train against the dictionary. On a ticket that already holds the matching typed work field it refuses a legacy value (`use_ticket_update`, nothing written; 0.22.0). `release_train=2027.1` is written as `radar_release_2027_1_0`. |
| `triage_get` | Read triage metadata back from ticket tags and receipt notes, plus the same `work` block. |
| `release_audit` | Read only: list tickets on each spelling of a release tag (open and closed, with page coverage) and return ready ticket_retag calls to move them to the one canonical full-version tag. |
| `tickets_by_anchor` | Find tickets tagged with an HA slug — label, area, person, zone, company, family, or household. |
| `ticket_link` / `ticket_unlink` | Create or remove parent/child/related links between tickets. |
| `customer_find` / `customer_create` | Look up or register Zammad customers. |
| `org_find` / `org_create` | Look up or create Zammad organizations. |
| `queue_get` | List Zammad groups (queues) or saved overviews. `include_counts` gives each queue a `ticket_count` (visible tickets in the state scope, counted by group) with `counts_known` and `counts_truncated`. |
| `view_get` | Run a synthetic Radar worklist view (new_unassigned, open_unassigned, my_open, pending_reminder, escalating, recent_customer_reply) or return the view catalog. |
| `workflow_context_get` | Return read-only Radar workflow metadata and permission diagnostics. |
| `object_attribute_create` | Create a custom field (select with options, text, textarea, date, datetime, integer with a range, boolean) on a Zammad object and run migrations. Validates before any call to Zammad; `dry_run` shows the payload. Requires admin token. |
| `object_attribute_list` / `object_attribute_get` | Read only: list the custom fields in Zammad, or one field in full. |
| `object_attribute_update` | Change a custom field's label, active flag, position, a select's options, default, length or range. Removing an option needs `allow_remove_options`; a name, object or data type change is refused. The write needs the service admin cert at level 2; a dry run does not. |
| `object_attribute_delete` | Delete a custom field. Needs `confirm`; without it, a preview. Same cert. A Zammad built-in and `zen_default_customer` are refused. |
| `work_fields_plan` | Read only: compare the Radar work model's typed Ticket fields with the live Zammad and return the ready create and update calls. |
| `work_check` | Read only: is a work-model move legal, and are typed field values valid? `work_kind`, `from_phase`, `to_phase`, `context` (the facts the rules read) and `fields`. Returns legal or not, a typed reason per broken rule, and the certs the move needs. Writes nothing. |
| `work_move` | The only writer of lifecycle_phase, blocked, resolution and acceptance. `ticket_id`, `to_phase`, `expected_revision`, plus `reason`, `resolution`, `blocked_reason`, `blocked_next_check`, evidence references and so on. Every rule is the one `work_check` shows; the reviewer and the acceptor are the authenticated caller, never an input, and may not be the principal that implemented the work. Needs `zenos.service.work_review` (review to uat), `zenos.service.work_accept` (accept) or `zenos.service.work_approve` level 2 (adopt a ticket that never held a phase, waive acceptance). Writes the typed fields, the native state (blocked with a date is pending reminder), a `radar_work_event.v1` receipt note, and reads it back. `dry_run` shows the decision and the exact write. |
| `work_audit` | Read only: lists tickets whose typed work values are an illegal combination (closed without a resolution, delivered without acceptance, blocked without a reason and so on). Detection only: it also catches a person editing in the Zammad UI. |
| `tool_manifest` | Return the Lens Bus provider manifest for this tool. |

**Note on ticket IDs:** `ticket_id` accepts either the display number (e.g. `10073`) or the raw Zammad DB id (e.g. `73`) — both resolve correctly.

**Note on `priority` (2026.7.1):** `ticket_create` and `ticket_update` accept `priority` as either a bare number/word (`1`/`low`, `2`/`normal`, `3`/`high`, `4`/`"very high"`, `5`/`critical`, case-insensitive) or Zammad's canonical string form (`"1 low"`, `"2 normal"`, etc.) — both are normalized to the canonical form before the API call. **This normalization is required**: Zammad's ticket API silently ignores an unrecognized priority string rather than erroring, leaving the ticket at its default priority (`"2 normal"` on create, unchanged on update) with no error surfaced. Before this fix, passing `priority: high` or `priority: 3` produced a normal-priority ticket with no indication anything was wrong.

---

## Decisions (KF6.5)

The Service Desk is a host for [Oracle](../scripts/zen_dojotools_oracle_readme.md), the decision service (KF6.5 preview, off until the operator turns decision mode on). The bind runs `mode=summary` (a parallel self-call). With no reachable Zammad every template is `insufficient_evidence`.

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `triage_needed` | Do the new tickets need someone's triage now? An unreachable desk is insufficient_evidence, an escalated ticket is always attention and nothing new is nominal, all without a model. Advice only: nothing is assigned or changed. | `attention` / `nominal` | none |
| `stalled_resurface` | Should the stalled open tickets (open with no update for 30 days or more) be surfaced again? An unreachable desk is insufficient_evidence and nothing stalled is nominal, without a model. Advice only: nothing is closed or changed. | `attention` / `nominal` | none |
| `ready_to_close` | Does one ticket (subject= its number) look ready to close? Advice only: nothing is closed. A ticket not found, or already closed or merged, is refused. | `ready` / `not_ready` | `subject=` required |
| `human_decision` | Is one ticket waiting on a person's decision? Advice only: nothing is assigned or changed. | `needed` / `not_needed` | `subject=` required |
| `duplicate_check` | Does another open ticket ask for the same thing? Open tickets sharing two or more title words are compared (returned as `observed`); none is `distinct` without a model. Nothing is merged. | `possible_duplicate` / `distinct` | `subject=` required |

Every template's model question is one `noul` at 0.6 and 0.35 unless the table says it's a choice (the chosen option wins at 0.5 or more). Anything in between, or a missing reading, is `insufficient_evidence`, never a confident answer. Each answer is advice: nothing is changed by a decision.

**Certs:** `zenos.decision.use`, `zenos.decision.component.servicedesk` (level 1, declared in the tool's `tool_manifest`) and `zenos.service.read`, plus the operator's decision switch. Decide through [Oracle](../scripts/zen_dojotools_oracle_readme.md): `zen_dojotools_oracle mode=decide host=servicedesk decision_template=<id>`.

`ready_to_close` refuses a ticket that isn't found, or is already closed or merged. It never closes anything.

---
## zen_stack_radar — Lens Bus Stack Provider

`zen_stack_radar` is the Lens Bus stack adapter for Zammad. It maps Library verbs to servicedesk modes and is the correct path when another tool (Library, Room Manager, etc.) needs ticket evidence by HA anchor.

**Do not call `zen_stack_radar` directly for ticket operations.** Use `zen_dojotools_servicedesk` for that.

`zen_stack_radar` modes: `tool_manifest`, `get`, `find`, `list`, `configure`, `by_anchor`, `register`, `unregister`, `help`. `register` and `unregister` add or remove its entry in the Lens registry, matching the other stack providers.

### Lens Contract

| Property | Value |
|----------|-------|
| Stack key | `radar` |
| Consumes | `label`, `person`, `area_id`, `ticket` |
| Returns | `ticket_evidence` |
| Security | `r-only` — redacted read evidence only; mutations stay on `zen_dojotools_servicedesk` |
| Failure policy | `soft` |
| Content policy | `redacted_by_default` |

### Using via Library `stack=radar`

```yaml
zen_dojotools_library:
  section: stacks
  stack: radar
  mode: by_anchor
  input_json: '{"anchor_ids": ["kitchen"], "anchor_type": "area_id"}'
```

**Mode map** (Library verb → servicedesk mode):

| Library mode | Servicedesk mode |
|-------------|-----------------|
| `get` | `ticket_get` |
| `find` | `ticket_find` |
| `list` | `ticket_list` |
| `by_anchor` | `tickets_by_anchor` |
| `configure` | `configure` |

### Ticket evidence shape

```json
{
  "id": "<Zammad ticket id>",
  "title": "<ticket title>",
  "state": "<ticket state>",
  "anchor_contexts": [{"type": "<anchor_type>", "id": "<slug>"}]
}
```

---

## Agent Queue Sync

An automation (`zen_agent_queue_sync`) polls Zammad on a configurable interval (default 10 minutes) for tickets tagged `agent_queue` + the active persona slug with state `new`. Results are written to the household cabinet under `_zen_agent_queue_<slug>`. The interval is tunable via `_agent_queue_interval_minutes` in the household cabinet (minimum 1 minute). A `zen_event` with `kind: agent_queue_refresh` forces an immediate sync.

---

## First-Time Setup

1. Add the Zammad API token to `secrets.yaml`. The secret stores the full Authorization header value, including the `Token ` prefix:

```yaml
zammad_token: "Token YOUR_ZAMMAD_API_TOKEN"
```

2. Run `configure` to write the Zammad URL to the household cabinet and register the Lens stack provider:

```yaml
zen_dojotools_servicedesk:
  mode: configure
  input_json: '{"url": "https://your-zammad-host"}'
```

A successful configure call connects to Zammad, writes the URL to `integrations_config.fulfillment.url` in the household cabinet, and registers `zen_stack_radar` in the Lens registry.

3. Expose `zen_dojotools_servicedesk` to the conversation agent (MCP). Do not expose `zen_sutra_zammad` or `zen_stack_radar`.

4. Tag Zammad tickets with HA entity slugs (labels, area IDs, person slugs) to make them discoverable via `tickets_by_anchor` and the Lens Bus.

---

## Troubleshooting

| Symptom | Check |
|---------|-------|
| `configure` returns connection error | Verify the URL and `zammad_token` secret. Use HTTPS. |
| Any call returns `status: not_configured` | No `integrations_config.fulfillment.url` set and no `base_url` override — the internal dispatcher short-circuits before attempting a host-less network call. Run `configure` with a real url. |
| `tickets_by_anchor` returns empty results | Confirm tickets are tagged with the correct HA slug. Use `ticket_tag` to add slugs. |
| `view_get` returns 401/403 | Check token expiry and group/ticket/search permissions in Zammad. |
| Agent queue is stale | Fire a `zen_event` with `kind: agent_queue_refresh` to force sync. |

---

## Version History

| Version | Change |
|---------|--------|
| v0.22.0 (2027.1.0) | `triage_set` and the tag modes refuse a legacy value on a ticket that already holds the matching typed work field (`use_ticket_update`). |
| v0.21.0 | `work_move` is the only writer of lifecycle_phase, blocked, resolution and acceptance; `work_audit`; `ticket_close`, `ticket_complete` and `ticket_update state=closed` refuse on a ticket under the work model (`use_work_move`). New certs `zenos.service.work_review` (1), `work_accept` (1) and `work_approve` (2), declared and in no bundle. |
| v0.20.0 | `ticket_update` writes the descriptive work fields through the validator. |
| v0.19.0 | `ticket_get` and `triage_get` return a `work` block (typed, legacy or none, with a divergent list). |
| v0.18.0 | `work_check`. The Zammad sutra answers `server_error` instead of throwing on a non-JSON reply. |
| v0.17.0 | `radar_setup action=schema` deploys the tool's own Zammad fields: idempotent, `dry_run` plans, the apply needs `zenos.service.admin` level 2. |
| v0.16.0 | Custom field management: `object_attribute_create`, `_list`, `_get`, `_update`, `_delete` and `work_fields_plan`. |
| v0.15.0 | One canonical release tag with the full version, `radar_release_2027_1_0`; every spelling is mapped to it; `release_audit`. `triage_set release_train=2027.1` now writes it. |
| v0.14.0 | `ticket_search` totals are honest (`total_known`, `coverage`); `queue_get include_counts`. |
| v0.13.0 | `triage_set` keeps one tag per dimension and reports success only when verified. |
| v0.12.0 | Paged article reads. |
| v0.11.0 | Bulk `ticket_tag`, `ticket_untag` and `ticket_retag` (`ticket_ids`, up to 40). |
| v0.6.3 (2026.12.0) | `summary` scores `not_configured` (0) when Zammad is not set up, not `servicedesk_unreachable` (3), so a house without a service desk is not nagged. |
| v0.6.2 (2026.12.0) | `zenos.service.read` is in the `zenos_agent_advanced` bundle, with the other background-summary read certs. Only an install with this plugin has it there. |
| v0.6.1 (2026.12.0) | `summary` drops the owner check (a household desk has no ticket owners, so it nagged every hour): `high_priority_new` (2) flags a high-priority ticket only while it is still new. |
| v0.6.0 (2026.12.0) | `summary`: a scored, read-only answer about the open work (KF6, #10702), and the `servicedesk` KFC through `kfc_manifest`, seeded by it. New read cert `zenos.service.read` (level 1, stages i, s, l). |
| v0.5.6 (2026.11.1) | `configure` writes are gated: saving the service desk url needs the new cert `zenos.service.admin` level 2 (stage i), declared in `tool_manifest`, on top of the live ack. `inspect` stays open. |
| v0.5.5 (2026.11.1) | `configure` no longer sends the stored API token to a URL nobody approved. A url that isn't the stored one (a change, or the first url on a fresh install) needs a fresh live ack from a person. Before, a caller could point the integration at a host it controls and receive the token. |
| v0.5.4 (2026.11.0) | Lens fixes. `tickets_by_anchor` uses the `query/page/per_page` search, reads either reply shape, and returns `evidence[]` (`ticket_evidence`). `zen_stack_radar` carries the bus's top-level anchors and answers `by_anchor` as `{status, count, evidence}`. An anchor is attributed by tag only, so Radar finds tickets tagged with an area or label slug. |
| v0.5.3 (2026.11.0) | HA naming: name outputs carry `entity_name` and `device_name` next to the legacy `friendly_name`. |
| v0.5.2 (2026.11.0) | `ticket_untag` and `ticket_retag`. A missing required field returns `reason: "guarded: input_json.<field> is required for <mode>"` next to the unchanged `message`. The help version matches the header (it said 0.4.0). |
| v0.4.0 (2026.7.1 fix) | `ticket_create`/`ticket_update` priority normalization — bare numbers/words (`high`, `3`) now map to Zammad's canonical `"3 high"` form; previously silently ignored by the Zammad API, leaving tickets at default priority with no error. `zen_stack_radar` lens manifest: `required_labels` changed `["radar"]` → `["zammad"]`, `radar` moved to optional alongside `servicedesk`/`tickets`. |
| v0.4.0 (Radar) | `radar_setup` mode: idempotent init wizard (find-or-creates house/zenos personas, writes `radar_defaults` to household cabinet). `ticket_assign` mode. `batch_update` mode. `object_attribute_create` mode. `reporter` shorthand on `ticket_create`: `house`=household persona, `zenos`=dev persona. `ticket_id` accepts display number (e.g. `10073`) or raw DB id. |
| v0.3.1 | Baseline Radar: `configure`, `ticket_create/get/find/list/search/update/close/complete`, `article_add/list`, `triage_set/get`, `tickets_by_anchor`, `ticket_link/unlink`, `customer_find/create`, `org_find/create`, `queue_get`, `view_get`, `workflow_context_get`. `zen_stack_radar` Lens Bus registration. |
