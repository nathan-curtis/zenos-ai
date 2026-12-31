# ZenOS Finance Tool

**File:** `packages/zenos_ai/plugins/firefly_iii/firefly_iii.yaml`  
**Scripts:** `zen_dojotools_finance` (MCP-exposed), `zen_stack_firefly`, `zen_root_firefly`  
**Codex files:** `zen_codex_finance_depreciation.yaml`, `zen_codex_finance_cogs.yaml` (same folder)  
**Version:** 2.12.0  

---

> **Response envelope (2026.10.0):** `zen_dojotools_finance` and `zen_codex_finance_cogs` return the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

Authoritative household ledger tool. All money questions, all Firefly III operations, asset depreciation and COGS routes through `zen_dojotools_finance`. The LLM never calls `zen_root_firefly` or `zen_stack_firefly` directly.

```
zen_dojotools_finance    MCP surface (mode=run case=...)
    ├── zen_root_firefly         wire protocol — Firefly III REST
    ├── zen_codex_finance_depreciation   domain logic — asset depreciation
    └── zen_codex_finance_cogs           domain logic — cost of goods sold from Grocy stock consumes
```

The codices read Grocy only through `zen_dojotools_inventory`, never the Grocy REST layer directly.

---

## Certificates (2026.12.0)

`zen_dojotools_finance` declares these certs in its `tool_manifest` (see the [Security Certification Manual](../getting_started/security_certification_manual.md)):

| Cert | Max level | Gates |
|------|-----------|-------|
| `zenos.finance.transaction_write` | 1 | `transaction_add`, `transaction_update` and `transfer` with `confirm=true`. Previews (no `confirm`, or `dry_run`) stay open. A call no user started (boot, schedules) passes. Never part of a default grant. |
| `zenos.finance.account_control` | 2 | `account_delete` (level 2, plus `confirm=true`) |
| `zenos.finance.transaction_delete` | 2 | `transaction_delete`: permanently removes any transaction the user asks to delete (every split), after a preview and `confirm=true`. Needs a call a user started. No undo in Firefly; use `compensate` to correct history and keep the record |
| `zenos.finance.cogs_control` | 1 | `cogs_configure` with an account (listing the accounts stays open). Automatic COGS posting from a stock consume is not gated. Never part of a default grant. |
| `zenos.finance.read` | 1 | Every Finance read (2027.1). Grant stages `is`: `i` to answer when asked, `s` for the background summary (`budget_summary`, `bills_list`, `net_worth_snapshot`, `finance_rollup`). `health` stays open. In guest mode all reads are closed, certificate or not. A call no user started, such as from your own automation, is not checked. |

Finance also sits behind the onboarding gate: an agent without `zenos.agent.basic` gets `help`, `tool_manifest` and `kfc_manifest`, and anything else answers `onboarding_required`.

---

## Scripts

### zen_dojotools_finance
MCP-exposed. All modes accessed via `mode=run case={case_name}`.

**Read cases:**
`health`, `catalog`, `summary`, `accounts_list`, `account_get`, `account_balance`, `transactions_list`, `transactions_search`, `transaction_get`, `budget_overview`, `budget_summary`, `bills_list`, `bill_status`, `piggy_banks_list`, `piggybank_status`, `category_spend`, `net_worth_snapshot`, `liability_summary`, `finance_rollup`, `folio_report`

**Write cases** (require `confirm=true`; `transaction_add`, `transaction_update` and `transfer` also need cert `zenos.finance.transaction_write` level 1 to really write):
`account_create`, `account_update`, `account_delete` (irreversible, cert `zenos.finance.account_control` level 2), `transaction_delete` (irreversible, cert `zenos.finance.transaction_delete` level 2), `transaction_add`, `transaction_update`, `transfer`, `transaction_link`, `budget_create`, `budget_limit_set`, `piggybank_create`, `piggybank_update`, `bill_create`, `category_create`

**Compound cases:**
`spend_summary`, `reconcile_prepare`, `transaction_normalize`, `project_account_status`

**Depreciation cases** (routed to `zen_codex_finance_depreciation`; the full mode list is on [Asset Depreciation](depreciation.md)):
`depreciable_asset_create`, `depreciable_asset_get`, `depreciable_asset_update`, `depreciable_asset_list`, `depreciable_asset_calculate_schedule`, `depreciable_asset_book_value`, `depreciable_asset_post_depreciation_period`, `depreciable_asset_replacement_plan`, `depreciable_asset_dispose`, `depreciable_asset_report`, `depreciable_asset_firefly_setup`, plus the posting, allocation, warranty, attachment and reconcile modes and `cpa_summary`

**COGS cases** (routed to `zen_codex_finance_cogs`): `cogs_configure`, `cogs_post`, `cogs_summary`, `cogs_reconcile`, `cogs_report`

**Special modes:** `mode=help` (case reference), `mode=report` (composable CFO dashboard from every registered codex), `mode=tool_manifest`, `mode=kfc_manifest`. `index` (live capability map), `inspect` (feature health) and `bootstrap_codices` (re-register all codices) are cases: `mode=run case=index`, `case=inspect`, `case=bootstrap_codices`.

### zen_root_firefly
Internal only. Raw REST dispatcher (GET, POST, PUT, DELETE). Never call directly.

### zen_stack_firefly
Lens Bus provider. Not MCP-exposed. Handles `label`, `person`, and `transaction` anchors. See [lens_bus.md](../library/lens_bus.md).

---

## Codex Architecture

`zen_dojotools_finance` includes a **catch-all codex dispatch slot** — the last choose block in the dispatch sequence. When no known case matches, it reads `codex_registry` from the household cabinet and routes to the registered codex that owns that case.

Adding a new codex:
1. Create the codex script implementing `tool_manifest`, `register`, `help`, and all feature modes
2. Run `bootstrap_codices` — auto-discovered and registered in `codex_registry`
3. Add the script to the `_bc2_known` list in the `bootstrap_codices` case and one branch to the catch-all choose block in `firefly_iii.yaml`

A codex must not list a case another codex owns: the router answers `codex_case_ambiguous` (the case and the scripts) and runs nothing, and `codex_registry` refuses to register such a codex (`mode_claimed:<case>:<key>`). The shared housekeeping modes every codex answers (`tool_manifest`, `health`, `help`, `register`, `unregister`) are exempt.

Currently registered codices: `zen_codex_finance_depreciation` (feature_key: `depreciation`) and `zen_codex_finance_cogs`

COGS (cost of goods sold) posts Grocy stock consumption as a Firefly expense. A Grocy product tagged `ha_labels=cogs_tracked` posts automatically when `zen_dojotools_inventory mode=stock_consume` consumes it. `cogs_post` needs a real stock entry id and posts nothing when its duplicate lookup cannot answer. `cogs_reconcile` reads Grocy only through `zen_dojotools_inventory`. The single cabinet drawer is the household key `cogs_accounting`.

---

## Key Fields

| Field | Notes |
|-------|-------|
| `mode` | `run` \| `help` \| `report` \| `tool_manifest` \| `kfc_manifest` |
| `case` | Case name within `mode=run` |
| `item_id` | Entity ID for get/update operations (transaction ID, account ID, etc.) |
| `item` | Search string for search operations |
| `confirm` | Required `true` for all write operations |
| `dry_run` | Preview without writing (depreciation modes) |
| `include_evidence` | `book_value` only — resolves `evidence_refs` inline via Lens Bus |
| `posting_mode` | `report_only` (default) \| `summary_post` — for depreciation posting |
| `audit_note` | Stored permanently in Grocy notes + Firefly transaction notes |
| `idempotency_key` | Caller-supplied or auto-derived for depreciation write modes |

---

## Firefly III Connection

- URL: set with `integration_configure`, `integration: firefly` (see [Connecting a service](connecting_services.md)); use HTTPS
- Auth: `!secret firefly_iii_bearer` (the value includes the `Bearer ` prefix)
- `zen_dojotools_finance mode=run case=health` checks reachability

---

## zen_stack_firefly — Transaction Anchor

`zen_stack_firefly` was extended to handle `transaction` anchor type. Given a Firefly transaction ID, returns a `transaction_evidence` item with date, amount, description, category, tags, source, destination.

Used by `book_value include_evidence=true` to resolve `transaction:*` entries in `evidence_refs`.

The `transaction` anchor type is also registered in `lens_registry` and supported by `zen_dojotools_lens_dispatch` — consumers can pass `{"type":"transaction","id":"1447"}` in `anchors_json`.
