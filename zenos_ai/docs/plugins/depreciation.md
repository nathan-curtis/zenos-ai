# ZenOS Asset Depreciation

**Files:** `packages/zenos_ai/plugins/firefly_iii/zen_codex_finance_depreciation.yaml`  
**Scripts:** `zen_codex_finance_depreciation`, `zen_stack_depreciation`  
**Entry point:** `zen_dojotools_finance` (MCP-exposed) — all depreciation modes route through here  
**Version:** 1.0.5  

---

## Overview

Tracks depreciable household assets in Grocy, calculates straight-line depreciation schedules, posts transactions to Firefly III with full idempotency and audit trail. Friday calculates; Firefly records. No tax advice.

**Tier ladder:**
```
zen_dojotools_finance     MCP surface — dispatches to codex via catch-all
zen_codex_finance_depreciation   domain logic — asset schema, schedule, posting
zen_root_firefly          wire protocol — Firefly III REST calls
```

---

## Architecture

### Storage
- **Asset records:** Grocy `userentity-depreciable_asset` — one userobject per asset
- **Userobject ID** = `asset_id` in all modes
- **No cabinet footprint** — no Friday cabinet drawers used for asset data
- **Schedule:** calculated on-demand from asset fields + Firefly transaction history

### Idempotency
- Every write produces an `idempotency_key` (caller-supplied or derived: `depr:{mode}:{asset_id}:{date}`)
- Keys stored in Grocy `notes` field and Firefly transaction tags
- Posting the same period twice returns `already_posted` — safe to retry

### Reversal (not deletion)
- Never delete asset records or Firefly transactions
- `compensate` mode posts a Firefly reversing transaction tagged `reverses:{original_key}`

---

## Modes

### Setup (run once)
| Mode | Purpose |
|------|---------|
| `depreciable_asset_firefly_setup` | Create Grocy userentity schema + Firefly categories. Pass `asset_id` after create to add piggy bank. Idempotent. |

### Asset CRUD
| Mode | Required fields | Notes |
|------|----------------|-------|
| `depreciable_asset_create` | `name`, `cost_basis`, `useful_life_months`, `placed_in_service_date`, `depreciation_method` | Returns `asset_id` (Grocy userobject ID) |
| `depreciable_asset_get` | `asset_id` (int or name) | |
| `depreciable_asset_update` | `asset_id`, `asset_data` (JSON dict of changed fields) | Patches only changed fields. `evidence_refs` in `asset_data` takes precedence over stored value. |
| `depreciable_asset_list` | — | All assets, summary fields |
| `depreciable_asset_attach` | `asset_id`, attachment type and id | Stores a reference (not the file) in the `attachment_refs` field. Types: `paperless`, `grocy`. |
| `depreciable_asset_attachments_get` | `asset_id` | Reads the stored attachment references back |

### Calculation
| Mode | Notes |
|------|-------|
| `depreciable_asset_calculate_schedule` | Pure calculation, no Firefly write. Returns full period-by-period schedule. |
| `depreciable_asset_book_value` | Current paper value. Reads Firefly transaction history to compute accumulated depreciation. Pass `include_evidence=true` to resolve `evidence_refs` inline. |
| `depreciable_asset_replacement_plan` | Monthly reserve calculation + risk flag (high/medium/low). |
| `depreciable_asset_report` | Portfolio summary — all assets, aggregate cost basis, book value, replacement exposure. |
| `depreciable_asset_report_by_project` | Cost basis, book value and exposure for one `project_id` (required) |
| `depreciable_asset_report_by_room` | Cost basis, book value and exposure grouped by room |
| `depreciable_asset_warranty_check` | Classifies active assets as `expired`, `expiring_soon` (within `days_threshold`, default 90) or `ok` from `warranty_expiration` (YYYY-MM-DD) |
| `depreciable_asset_warranty_report` | The same warranty data formatted for review |
| `cpa_summary` | Year-end read-only summary for a `year`: per-asset scheduled depreciation, business-use splits, disposals with gain/loss, Firefly category spend totals, and variance (scheduled minus posted) |
| `depreciable_asset_suggest_business_use` | Suggests a business-use percent for an asset from the household cabinet `room_topology` (`home_office_claimed` rooms against total home area). `confirm=true` writes it to the asset's `business_use_percent`. |
| `depreciable_asset_reconcile_firefly` | Diffs the local schedule against what Firefly has posted for an asset |

### Business-use allocation
| Mode | Notes |
|------|-------|
| `asset_allocation_create` | Records a business-use percent with an `effective_date`. `depreciable_asset_post_depreciation_period` then splits the period into a household and a business Firefly transaction. |
| `asset_allocation_get` | Reads the allocation in force for a date |
| `asset_allocation_list` | Lists allocation rows |
| `asset_allocation_update` | Changes an allocation row |

### Posting
| Mode | Key fields |
|------|-----------|
| `depreciable_asset_post_depreciation_period` | `asset_id`, `period` (YYYY-MM), `posting_mode` (`report_only`\|`summary_post`), `confirm=true` to write |
| `depreciable_asset_post_due_depreciation` | Posts every due period for all active assets. `posting_mode`, `confirm=true` to write. Also fired by a monthly automation (see [Monthly Scheduler](#monthly-scheduler)). |
| `depreciable_asset_sync_piggy_reserves` | Updates the Firefly piggy bank targets from the replacement plan calculations |
| `depreciable_asset_dispose` | `asset_id`, `disposal_type`, `disposal_date`, `disposal_proceeds` — marks asset, stops future depreciation, calculates gain/loss. No Firefly posting. |
| `depreciable_asset_dispose_with_post` | Same as `dispose`, and also posts the final depreciation and the proceeds to Firefly. Idempotent: an already disposed asset still attempts the Firefly posts. |
| `compensate` | `idempotency_key` — reverses a prior write |

---

## evidence_refs

JSON list of typed cross-references stored on the asset. Format: `["type:id", ...]`.

**Common types:**
- `product:389` — linked Grocy product (grocy_product_id)
- `transaction:1447` — Firefly purchase or depreciation transaction

**Setting refs:**
```
depreciable_asset_update asset_id=21 asset_data={"evidence_refs":"[\"product:389\",\"transaction:1447\"]"} confirm=true
```

**Resolving refs inline** (on `book_value`):
```
depreciable_asset_book_value asset_id=21 include_evidence=true
```
Returns `resolved_evidence` array:
- `transaction:*` → full `transaction_evidence` item from `zen_stack_firefly`
- other types → `{ref, type, resolved: false, reason: unsupported_ref_type}` (graceful)

Auto-populate: `grocy_product_id` on the asset automatically adds `product:{id}` to `evidence_refs` on create/update.

---

## Lens Bus

`zen_stack_depreciation` is the Lens Bus provider for this codex.

| Anchor type | Matches on | Returns |
|-------------|-----------|---------|
| `label` | `room_anchor` field contains the label slug | `asset_depreciation_evidence` |
| `area_id` | `room_anchor` == anchor_id | `asset_depreciation_evidence` |
| `product` | `grocy_product_id` == anchor_id | `asset_depreciation_evidence` |

Consumers call `zen_dojotools_lens_dispatch`, not `zen_stack_depreciation` directly. Registered in `lens_registry` household cabinet drawer as `depreciation_assets`.

**Evidence shape:**
```yaml
id: asset:{userobject_id}
type: asset_depreciation_evidence
asset_name, asset_id, room_anchor
cost_basis, current_book_value, accumulated_depreciation
replacement_estimate, depreciation_method, status
placed_in_service_date, anchor_type, anchor_id
confidence: explicit
```

---

## Write Contract

All write modes:

| Field | Behavior |
|-------|---------|
| `dry_run=true` | Validates + previews, writes nothing. Overrides `confirm`. |
| `confirm=true` | Required to execute writes (except `dry_run`). |
| `idempotency_key` | Caller-supplied or auto-derived. Check `evidence.idempotency_key` in response. |
| `audit_note` | Appended to Grocy notes + Firefly transaction notes permanently. |
| `caller` | Capability-checked against `allowed_callers`. Unknown caller → `unauthorized`. |

---

## Depreciation Methods

| Method | Behavior |
|--------|---------|
| `straight_line` | `(cost_basis - salvage_value) / useful_life_months` per period |
| `declining_balance` | Book value × (1 / `useful_life_months`) per period. The final period takes the remaining depreciable balance. |
| `double_declining_balance` | Book value × (2 / `useful_life_months`) per period, switching to straight-line when that is larger for the remaining periods. |
| `manual_no_post` | Calculates schedule, all periods default `post_status: skipped`. Never posts to Firefly. |

---

## Common Field Reference

| Field | Type | Notes |
|-------|------|-------|
| `cost_basis` | decimal | Total cost to put in service: price + delivery + install + tax |
| `salvage_value` | decimal | Estimated value at end of life. Default 0. |
| `useful_life_months` | integer | Service life. Appliances: 60-120, HVAC: 180, roof: 240-360 |
| `placed_in_service_date` | YYYY-MM-DD | When depreciation starts |
| `replacement_cost_estimate` | decimal | Future replacement cost. Used for reserve calculation, not depreciation. |
| `room_anchor` | string | Used by Lens Bus for area_id/label matching |
| `grocy_product_id` | string | Grocy product numeric ID. Auto-populates `product:*` evidence ref. |
| `business_use_percent` | decimal | 0-100 |
| `household_use_percent` | decimal | 0-100 |
| `status` | enum | `active` \| `disposed` \| `sold` \| `donated` \| `scrapped` \| `lost` \| `retired` |

---

## Troubleshooting

| Code | Cause | Fix |
|------|-------|-----|
| `setup_required` | Grocy userentity schema not created | Run `depreciable_asset_firefly_setup` first |
| `already_posted` | Idempotency working correctly | Use `compensate` + re-post if original was wrong |
| `already_done` | Write succeeded in a prior call | Check `evidence` envelope for original result |
| `unauthorized` | `caller` not in `allowed_callers` | Call `tool_manifest` to inspect whitelist |
| `method_does_not_post` | Asset uses `manual_no_post` | Use `book_value` instead of posting |
| `book_value == cost_basis` | No periods posted yet | Correct for new asset |
| Schedule row count wrong | Bad date format | `placed_in_service_date` must be YYYY-MM-DD |

---

## Monthly Scheduler

The package ships an automation (`zen_depreciation_monthly_post_due`) that runs at 02:00 on the 1st of each month and calls `zen_dojotools_finance` with `case=depreciable_asset_post_due_depreciation`, `confirm=true` and `posting_mode=summary_post`. The batch post, piggy bank reserve sync, project and room reports, disposal with Firefly post, and the schedule-versus-Firefly reconcile (formerly the Phase 2 backlog) are all built.
