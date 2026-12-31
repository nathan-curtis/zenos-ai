# Zen DojoTools Inventory — v5.19.1

**File:** `packages/zenos_ai/plugins/grocy/grocy.yaml`
**Script:** `zen_dojotools_inventory`
**MCP-exposed — 70 modes**

Household inventory ERP layer. Wraps the Grocy REST API for stock, catalog, shopping, locations, chores, tasks, recipes, units, and batteries. Names resolve to IDs automatically — pass `item=coffee` instead of `product_id=42`.

---

## Quick Reference

| Intent | Mode | Key Fields |
|--------|------|-----------|
| Do we have X? | `stock_check_item` | `item` |
| Where is X? | `stock_where_is_item` | `item` |
| We bought X | `stock_buy_product` | `item`, `amount`, `location` |
| We used X | `stock_consume` | `item`, `amount` |
| Counted X, set total | `stock_inventory_adjust` | `item`, `amount` |
| Move X to another location | `stock_transfer_location` | `item`, `location`, `to_location` |
| What's in the pantry? | `stock_list_by_location` | `location` |
| What's in a HA area? | `stock_area_summary` | `homeassistant_area_id` |
| Full area room view | `stock_area_inventory` | `homeassistant_area_id` |
| Add to shopping list | `shopping_add_product` | `item` |
| Auto-fill from min stock | `shopping_add_missing` | — |
| Register new asset | `stock_register_asset` | `item`, `location` |
| Add to catalog (0 stock) | `catalog_add_product` | `item`, `location` |
| Log a chore done | `chores_execute` | `item` |
| What can I cook? | `recipes_fulfillment` | — |
| Full field reference | `help` | — |

---

## Name Resolution

All `item`, `location`, `to_location`, `store`, and `unit` fields resolve from name to Grocy ID automatically. Pass the explicit `product_id`, `location_id`, etc. to skip resolution and go direct.

`item` also accepts a numeric product ID or the word itself — the resolver handles it.

---

## Mode Groups

### Stock

| Mode | Intent |
|------|--------|
| `stock_check_item` | Stock level + where an item lives |
| `stock_where_is_item` | Locations where an item is stored |
| `stock_entries_for_item` | Detailed stock entries (amounts, BBD, entry IDs) |
| `stock_get_product_details` | Stock-context summary (amount, value, best_before) |
| `stock_overview` | All products currently in stock (paginated) |
| `stock_list_volatile` | Products due soon, overdue, or expired |
| `stock_list_by_location` | Everything stocked at a named location |
| `stock_area_summary` | Containers + item counts for a HA area; includes RM anchor + hazmat safety |
| `stock_area_inventory` | Full denormalized room view — all locations with product names and amounts; one call replaces N location + M product lookups |
| `stock_add_purchase` | Log purchase for an existing catalog product |
| `stock_buy_product` | Create product if missing, then purchase into inventory |
| `stock_consume` | Consume units from stock |
| `stock_open_item` | Mark a product as opened |
| `stock_inventory_adjust` | Reconcile inventory to a measured total. Optional `note`, `best_before_date`, `location` / `location_id`; the note and date are kept. |
| `stock_transfer_location` | Move item between locations |
| `stock_entry_update` | Edit a specific stock entry (BBD, location, price, note) |
| `stock_undo_booking` | Undo a stock booking by `booking_id` |
| `stock_register_asset` | 1-call asset registration: create product + stock 1 unit BBD=never + set meta. `hazmat_class` triggers lean RM safety log. |
| `stock_add_by_barcode` | Purchase into stock using a barcode |
| `stock_consume_by_barcode` | Consume from stock using a barcode |
| `receipt_intake` | Book a whole receipt, balanced to the cent and safe to rerun. A line in a different unit than the product stocks is converted with the product's own Grocy factor (never invented; a missing factor holds the line); the price is the net line total over the stock amount; after each booking the booked price times amount must match the receipt line within half a cent or the run stops; products Grocy weighs with the container are booked by delta plus stock now plus tare. Preview by default. See [receipt_intake](../../../../custom_components/zenos_ai/docs/plugins/grocy.md#receipt_intake). |

### Catalog

| Mode | Intent |
|------|--------|
| `catalog_list_products` | List all products (paginated) |
| `catalog_find_product` | Find a product by name |
| `catalog_find_by_barcode` | Find a product by barcode |
| `catalog_add_product` | Create a 0-stock catalog entry for a product not yet owned |
| `catalog_delete_product` | Delete a product; stock guard — offer `product_id_keep` for merge or `confirm_action: true` to discard |
| `get_product_meta` | Retrieve canonical product metadata |
| `update_product_meta` | Update declarative product metadata (note, unit, min stock, shopping location, product group) |
| `rename_product` | Rename a product; ID and history unaffected |
| `set_default_location_for_product` | Set the default storage location for new purchases |
| `products_merge` | Merge two products; moves all stock + history; irreversible |

### Locations

| Mode | Intent |
|------|--------|
| `locations_list` | List all locations |
| `locations_find` | Find locations by name and/or parent anchor |
| `locations_get_by_area` | Reverse lookup — find the Grocy location anchored to a HA area_id |
| `locations_add` | Create a new location; dupe-guards similar names; `confirm_action: true` bypasses |
| `locations_rename` | Rename a location |
| `locations_update_description` | Update the description field of a location |
| `locations_metadata_set` | Set semantic metadata (subclass, area_id, parent, placement_priority) |
| `locations_delete` | Permanently delete a location (no stock guard) |
| `locations_delete_safe` | Delete after transferring stock to `orphan_to` location |
| `locations_reparent_bulk` | Bulk-set a new parent on multiple child locations |
| `locations_audit` | Scan all locations; report HA area mismatches and parent/child integrity issues |
| `locations_hierarchy_rebuild` | Rebuild `grocy_child_location_ids` for all parents from ground truth; `dry_run: true` to preview |

### Shopping

| Mode | Intent |
|------|--------|
| `shopping_add_product` | Add a specific product to the shopping list |
| `shopping_remove_product` | Remove a product from the shopping list |
| `shopping_add_missing` | Auto-add all items below min stock threshold |
| `shopping_add_overdue` | Add overdue products to the list |
| `shopping_add_expired` | Add expired products to the list |
| `shopping_clear_list` | Clear a shopping list; `done_only: true` to clear only ticked items |

### Chores

| Mode | Intent |
|------|--------|
| `chores_list` | List all chores |
| `chores_find` | Find chores by name |
| `chores_by_area` | Chores for a HA area — discovers via products stocked in area OR `homeassistant_area` userfield on the chore |
| `chores_add` | Create a chore; optionally link a product consumed on execution |
| `chores_edit` | Edit an existing chore (patch — unspecified fields preserved) |
| `chores_execute` | Log a chore as done |
| `chores_undo` | Undo a chore execution by `execution_id` |
| `chores_delete` | Delete a chore by name or `chore_id` |

### Tasks

| Mode | Intent |
|------|--------|
| `tasks_list` | List all tasks |
| `tasks_find` | Find tasks by name |
| `tasks_complete` | Complete a task |
| `tasks_undo` | Undo a completed task |

### Recipes

| Mode | Intent |
|------|--------|
| `recipes_list` | List all recipes (paginated) |
| `recipes_fulfillment` | What can be cooked with current stock |
| `recipe_check_fulfillment` | Can I make a specific recipe with current stock |
| `recipes_add_to_shopping` | Add missing recipe ingredients to the shopping list |
| `recipes_consume` | Mark a recipe as made — consumes ingredients from stock |
| `recipes_copy` | Duplicate a recipe |

### Units

| Mode | Intent |
|------|--------|
| `units_list` | List all quantity units |
| `units_find` | Find a unit by exact name |
| `units_add` | Create a unit; idempotent — returns existing if found |
| `units_update` | Update a unit (rename, note) |
| `unit_conversions_add` | Add a QU conversion (required before changing `qu_id_stock` on a product with stock) |
| `unit_conversions_list` | List conversions; filter by `unit_id` or `product_id` |
| `unit_conversions_delete` | Delete a conversion by `entry_id` |

### Product Groups

| Mode | Intent |
|------|--------|
| `product_groups_list` | List all product groups |
| `product_groups_find` | Find a product group by name (partial, case-insensitive) |

### Batteries

| Mode | Intent |
|------|--------|
| `batteries_list` | List all tracked rechargeable batteries |
| `batteries_get` | Get details for a specific battery |
| `batteries_charge` | Record a charge cycle |

---

### Shelf-life profiles (5.19.0)

A shelf-life profile is a short, named rule for how long a kind of product keeps: days from purchase, days after opening, and whether the date is a quality date (best before) or a safety date (use by). Profiles live in Grocy itself (the `shelf_life_profile` user entity). A product points at one profile; the effective values are written into the product's own default best-before fields, so every way of buying the product (the Grocy screen, the barcode scanner, Inventory) gets the right date. **Stock entries are never touched** by profiles.

**You do not set this up.** The tool creates the schema and the profiles itself: on HA start and daily, and on the first shelf-life call that finds something missing (a missing profile is created inside that call, which then carries on; missing schema runs the schema repair and answers with what it created, then call again). A release that ships a new profile reaches an existing install on its next call. A profile you edit is never overwritten; a profile you delete comes back, so to retire one, edit it.

**Values.** A day value is empty (unknown), `-1` (never expires) or `1` or more. Grocy cannot hold a real zero, so `0` and anything below `-1` is refused. Empty writes Grocy's own `0`, which `bulk_stock_add` and the Grocy screens read as "no default", never as a guess.

**The shipped profiles** (household fallback review windows, not a safety assurance; a package or manufacturer date beats them; an opening never extends a safety date):

| Profile | Purchase / after open | Due type | For |
|---|---|---|---|
| `canned_shelf_stable` | 365 / 3 | best before | commercially canned goods |
| `fridge_1_day` | 1 / 1 | expiration | raw poultry, ground meat, raw seafood |
| `fridge_3_day` | 3 / 2 | expiration | cut meat, prepared food, leafy greens |
| `fridge_eggs` | 21 / empty | best before | eggs in the shell |
| `pantry_dry` | 365 / empty | best before | pasta, rice, dry staples |
| `pantry_cooking_oil` | 180 / 90 | best before | cooking oil |
| `never_expires` | -1 / -1 | best before | plain spirits, durables with no manufacturer date |
| `review_needed` | empty / empty | none | unknown dates, medications, supplements, specialty alcohol (a person must read the label) |

Dairy, frozen products, bread and non-leafy produce have no profile yet; they stay unclassified and are held for review.

**Exceptions ("not these").** A product can override any single value without leaving its profile: `bulk_product_meta_update` with `shelf_ovr_days_purchase`, `shelf_ovr_days_after_open`, `shelf_ovr_days_after_freeze`, `shelf_ovr_days_after_thaw`, `shelf_ovr_due_type` and `shelf_ovr_note` (who, when, why). An override wins over the profile and survives a profile revision. Send the value empty to clear it.

| Mode | What it does |
|---|---|
| `shelf_profile_list`, `shelf_profile_get` | Read the profiles. |
| `shelf_profile_set` | Create or change one profile from `values_json`. Every change bumps its revision; products on an older revision show as stale in `shelf_audit`. Needs `confirm_action` and `zenos.knowledge.inventory_schema_edit`. |
| `shelf_profile_seed` | Creates the shipped profiles that are missing; fills a classification hint an existing profile has none of; never overwrites. Runs by itself; calling it only previews. |
| `shelf_classify` | Preview which profile fits each product, from the product name (whole words), its product group and its storage location together. A location alone never suggests a profile; a tie, a specialty word (cream, liqueur, wine, sake, vermouth, sherry, home canned) or no match is **held** with the reason. `scope=catalog` counts every unassigned product and lists the product groups no profile covers. |
| `shelf_apply` | Applies one profile to a LIST of products (`product_ids`, `profile_key`) or re-applies each product's assigned profile. On a first assignment a default that is already set is kept and reported (`kept_existing`) unless `overwrite_existing=true`. |
| `shelf_audit` | Read-only check of the whole catalog: unassigned, pointing at a profile that does not exist, invalid values, drifted (the product's defaults differ from what its profile and overrides say), stale revision. Run it before any mass change. |
| `bulk_product_meta_update` | Change default best-before days, due type, product group, minimum stock and the overrides for a list of products. |
| `bulk_stock_entry_update` | Correct the best-before date, amount or location on a list of stock entries, with a preview and a stale-data guard. |

**How the bulk modes behave.** Every write is a preview unless you pass `dry_run=false` and `confirm_action=true`. Each row is checked before anything is written (`hold_invalid=true` writes the valid rows and holds the rest). Each call handles up to `per_page` rows (default 25, at most 100) inside about 40 seconds and returns `remaining_product_ids` / `remaining_entry_ids` to send next. Every row is written, then read back from Grocy, and reported `applied`, `already_applied`, `skipped` (with the reason), `failed` or `unverified`. A row already at its target is `already_applied`, so a retry or a resumed call never writes twice.

**Correcting stock entries.** `bulk_stock_entry_update` takes rows of `{entry_id, best_before_date, amount, location_id, estimated, expected}` (at least one of date, amount or location). An amount or location change must send back the `expected` object from the preview, and a row that changed in between is refused stale. Only what you give changes (and, when `estimated` is true, a marker is appended to the entry note: an estimate, not a verified date). Price, purchase date and anything you did not give are carried over and verified unchanged, and the person's own note text is kept. By default an entry is changed only if its best-before equals its purchase date (the stocktake placeholder `stock_bbd_audit` finds); `allow_non_suspect=true` overrides. An estimate is refused on a use-by product, so is 2999-12-31, and no date may precede the purchase date. The caller supplies every date; nothing is invented.

**Migration and recovery.** Nothing is migrated automatically except the schema and the shipped profiles. To bring existing products in: `shelf_audit`, then `shelf_classify` (scope=catalog to size it), then `shelf_apply` in chunks per profile. To undo a product: `shelf_apply` it to another profile, or `bulk_product_meta_update` its defaults back (the receipt of every write lists the before-values). To remove a profile nobody uses, delete its user object (needs `inventory_asset_edit` level 2).

### Catalog, Lists and Bulk Changes

Every write here needs `confirm_action: true`. `bom` is a JSON list of products, resolved by name (exact,
then close match).

| Mode | Intent |
|------|--------|
| `catalog_search` | One search over product names and tags. Start here when you don't know which you have |
| `catalog_import_bom` | Adds many products (books, tools) and fills their fields. A product that already exists is reused; no stock or chores |
| `bulk_tag` | Sets fields (`ha_labels`, `asset_type`, area, book details) on a list of products |
| `bulk_label_add`, `bulk_label_remove` | Adds or removes label slugs without touching the others |
| `recipes_from_bom` | Makes a recipe from a parts list (a print job, a kit, a dish). Parts must already be products; up to 50. Without `confirm_action` it previews. Spoolman spools are not drawn down |
| `shopping_locations_list` | Stores, with their ids and linked CRM company |
| `managed_snapshot` | One page of managed machines with their products, chores and stock. Plant uses it |

---

## Field Reference

| Field | Type | Description |
|-------|------|-------------|
| `mode` | select | Operation mode. Default: `help`. |
| `item` | text | Name resolved to Grocy ID. Also accepts numeric product ID. |
| `product_id` | number | Explicit product ID — skips name resolution. |
| `barcode` | text | EAN/UPC barcode for barcode-based operations. |
| `amount` | number | Quantity for stock math (buy, consume, transfer, adjust). Default: 1. |
| `unit` | text | Quantity unit name (exact Grocy match, e.g. `each`, `kg`, `l`). |
| `unit_id` | number | Explicit quantity unit ID. |
| `purchase_unit_id` | number | Separate purchase unit for `update_product_meta`. Requires a global QU conversion to stock unit. |
| `to_unit_id` | number | Destination unit ID for `unit_conversions_add`. |
| `price` | number | Optional unit price for purchase transactions. |
| `best_before_date` | date | BBD for stock entries. |
| `location` | text | Source or primary location name. |
| `location_id` | number | Explicit location ID. |
| `to_location` | text | Destination location name for transfers. |
| `to_location_id` | number | Explicit destination location ID. |
| `store` | text | Shopping location name (purchase operations). |
| `shopping_location_id` | number | Explicit shopping location ID. |
| `homeassistant_area_id` | text | HA area ID for area-scoped operations. |
| `location_subclass` | select | Semantic type: `suite`, `room`, `closet`, `workspace`, `container`, `furniture`, `shelf`, `drawer`, `cubby`, `storage`. |
| `parent_location` | text | Parent location name for hierarchy operations. |
| `parent_location_id` | number | Explicit parent location ID. |
| `child_location_ids` | text | JSON array of child IDs for `locations_reparent_bulk`. |
| `orphan_to` | number | Location ID to receive stock before `locations_delete_safe`. |
| `placement_priority` | number | Semantic priority for location resolution. Higher wins. |
| `new_name` | text | New name for rename operations. |
| `note` | text | Note, description, or `locations_update_description` text. |
| `brand` | text | Product brand (stored in Grocy description). |
| `sku` | text | Product SKU (stored in Grocy description). |
| `product_id_keep` | number | Canonical product ID to keep in `products_merge`. |
| `product_id_remove` | number | Duplicate product ID to merge and delete. |
| `product_group_id` | number | Product group ID for `update_product_meta`. |
| `recipe_id` | number | Explicit recipe ID. |
| `chore_id` | number | Explicit chore ID. |
| `task_id` | number | Explicit task ID. |
| `entry_id` | number | Stock entry ID for `stock_entry_update`; conversion row ID for `unit_conversions_delete`. |
| `execution_id` | number | Chore execution ID for `chores_undo`. |
| `booking_id` | number | Booking ID for `stock_undo_booking`. |
| `battery_id` | number | Grocy battery ID. |
| `period_days` | number | Chore recurrence in days. |
| `list_id` | number | Shopping list ID override. |
| `page` | number | Page number (1-based). Default: 1. |
| `per_page` | number | Items per page (1–250). Default: 25. |
| `done_only` | boolean | `shopping_clear_list` — clear only ticked items. Default: false. |
| `report_inventory` | boolean | Return post-purchase inventory summary after buying. Default: true. |
| `confirm_action` | boolean | Bypass dupe guard on `locations_add`; confirm protected delete operations. |
| `hazmat_class` | text | Hazmat major class (e.g. `flammable`, `corrosive`). Triggers RM safety log on `stock_register_asset`. |
| `dry_run` | boolean | Preview without writing (`locations_hierarchy_rebuild`). |
| `show_trace` | boolean | Include resolution details, IDs, and endpoint info in response. |

---

## Common Patterns

```yaml
# Check if we have something
mode: stock_check_item
item: coffee

# Log a purchase
mode: stock_buy_product
item: coffee
amount: 2
location: Pantry

# Consume what was used
mode: stock_consume
item: coffee
amount: 1

# Correct a count after a physical audit
mode: stock_inventory_adjust
item: paper towels
amount: 6

# See everything in a room
mode: stock_area_summary
homeassistant_area_id: kitchen

# Queue up the shopping run
mode: shopping_add_missing

# Register a new permanent asset
mode: stock_register_asset
item: Power Drill
location: Garage
brand: DeWalt
note: 18V cordless, model XR20V

# Log a maintenance chore done
mode: chores_execute
item: Clean litter box
```

---

## Dependencies

| Dependency | Purpose |
|-----------|---------|
| `script.zen_dojotools_filecabinet` | Cabinet reads for RM spatial data (area summary) |
| `script.zen_dojotools_room_manager` | RM anchor + hazmat safety in area operations |
| Grocy REST API | All stock, catalog, and ERP operations |
| Grocy `secrets.yaml` entries | API URL + token (read by `zen_dojotools_grocy`) |

---

## Notes

- **Name resolution:** Grocy product, location, unit, and chore names are matched case-insensitively. Ambiguous matches return an error listing candidates — pass `product_id` / `location_id` to disambiguate.
- **Paging:** `catalog_list_products` and `recipes_list` are paginated. Default `per_page: 25`. Increment `page` to walk the full set.
- **`update_product_meta` constraints:** Cannot change `unit_id` if `qu_id_stock` is null — delete and recreate instead. Setting `purchase_unit_id` requires a global QU conversion to the stock unit to exist first (`unit_conversions_add`).
- **`products_merge` is irreversible** — moves all stock, history, and references from `product_id_remove` into `product_id_keep`, then deletes the source.
- **`show_trace: true`** adds resolution detail, resolved IDs, and the final Grocy endpoint to every response. Useful for debugging name resolution failures.
