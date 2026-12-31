# ZenOS-AI Grocy Inventory Component

> **2027.1.0:** `batteries_due`, `battery_overdue`, `product_unit_audit` and `stock_area_volatile` are paged (100 by default, 250 at most), and `catalog_find_by_tag` always answers a page and takes `name_contains`. `products_merge` refuses a source that still holds stock. Intake skips stock already at the intake location. Chores derive "due" from the next estimated run again. Plant's managed machines claim chores by explicit link: run `userfields_deploy` once for the chore `ha_labels` field.

**Version:** 5.30.2  

> **2027.1.0 (5.19.0 to 5.19.1):** shelf-life profiles. A product points at one named rule for how long its kind keeps, and the effective best-before values are written into the product's own defaults, so every purchase path gets them. Eight profiles ship and the tool sets them (and the schema) up itself. New modes `shelf_profile_list`, `shelf_profile_get`, `shelf_profile_set`, `shelf_profile_seed`, `shelf_audit`, `shelf_classify`, `shelf_apply`, `bulk_product_meta_update` and `bulk_stock_entry_update`. See [Shelf-life profiles](../../../../packages/zenos_ai/plugins/grocy/dojotools_inventory_readme.md#shelf-life-profiles-5190).
>
> **2026.12.0 (5.17.0 to 5.18.9):** `stock_inventory_adjust` keeps the `note` and `best_before_date` it is given (sent only when given, as purchases do) instead of silently dropping them, and with no date Grocy keeps its own default; repeating the same total is refused by Grocy, so a retry cannot double-book. `help` no longer quotes operation counts and reports `operations` (`count`, `internal`, `always_available`) counted from its own entries. `bulk_location_move` sends only the location, reads the Grocy HTTP status as an integer (a missing or malformed reply is a failure), reads the product back and reports each item as `moved`, `failed` or `unverified`, with a `success`, `partial` or `error` status. `locations_add` with a note writes it to the location description, and a failed write is an error. The plain read takes `read_page` and `read_per_page` (one chosen page, with `has_more` and `next_page`) and `read_all` (every page, 500 rows at a time, up to 40 pages); a read that gets no answer at all is a structured error. `catalog_audit`, `stock_bbd_audit` and `stock_waste_expired` read the fields they need, so a product is no longer a false `no_unit` finding and a best-before equal to the purchase date is no longer a false date; the two stock audits page their answers. `provision_bom` books no stock unless the bill sets `seed_stock: true` (new products only) or `reseed: true`. `catalog_find_product` answers typed results: no match is `[]` (not `[""]`), several matches answer the candidate list instead of an error (every other mode still refuses an ambiguous name), and a `resolution` key gives `state` (`resolved`, `ambiguous`, `not_found`, `invalid`), `count` and up to ten `candidates` with an `active` flag. An explicit `product_id` wins over the name and answers exactly that product, or `[]` with `not_found`. A failed or malformed Grocy read is a refusal, never treated as no match. Inventory declares the tools it calls as dependencies (Grocy sutra, Identity and FileCabinet required; Kitchen, Room Manager, Spa Manager, Rolodex, Finance and the Prompt Loader optional), so the toolmap shows them.

**Package:** `packages/zenos_ai/plugins/grocy/grocy.yaml`  
**Primary script:** `zen_dojotools_inventory`  
**Internal REST dispatcher:** `zen_sutra_grocy`  
**KFC provider (sibling file):** `zen_sutra_logistics` — `packages/zenos_ai/plugins/grocy/sutra_logistics.yaml`, see [Logistics KFC Components](#logistics-kfc-components)

---

> **2026.12.0 (5.10.0 to 5.13.5):** stock booking that books what it's told.
> - [`bulk_stock_add`](#bulk_stock_add-preflight) checks every line before it writes anything.
> - [`receipt_intake`](#receipt_intake) books a whole receipt, balanced to the cent and safe to rerun.
> - A product can no longer be saved without a real unit. [`product_unit_audit` and `product_unit_repair`](#product-unit-repair) fix the ones that were.
> - `stock_bbd_audit` and `stock_waste_expired` find and waste expired stock, never a false date.
> - The Grocy Sutra reports a POST or DELETE that fails as an error; it used to report success.
> - The userfield schema is 1.6.0 (shelf-life profiles). The tool repairs its own schema on Home Assistant start, daily and when a shelf-life call finds it behind; `userfields_deploy` does the same on demand. New fields reach an MCP client after a restart.

> **2026.12.0 (5.16.0):** the last tools that wrote to Grocy directly now go through Inventory.
> - `link_field_set` stores one integration link id on a Grocy record and reads it back: the robot entity on a product (`ha_entity_id`, needs `zenos.autovac.setup`), the Mealie food on a product (`mealie_ingredient_id`, needs `zenos.knowledge.kitchen_catalog_edit`) and the CRM company on a shopping list or shopping location (`crm_company_id`, needs `zenos.knowledge.inventory_asset_edit` until Rolodex has its own write cert). Any other pair is refused. AutoVac, the Mealie sync and Twenty `vendor_link` call it, so nothing outside this plugin calls the Grocy Sutra.

> **2026.12.0 (5.15.0):** asset records are protected, and Inventory is the only door to Grocy.
> - `userobjects_create`, `userentity_values_set` and a confirmed `userobjects_delete` check the cert that owns the record's entity: Library catalog items need `catalog_edit`, depreciable assets and their allocations need `transaction_write`, everything else needs the new `inventory_asset_edit` (level 1 to create and set, level 2 to delete). Deleting always needs level 2 of `inventory_asset_edit`, and without `confirm_action` it only previews. Library and Finance callers need no extra Inventory grant.
> - Setting values checks that the object belongs to the named entity before writing, and the response carries the values read back.
> - New reads: `userobjects_list` pages by entity (it used to drop rows past 200), `userentities_list` takes `userentity_name`, `locations_find` takes `location_id`, and `stock_log_list` reads one product's stock log. Library, Finance COGS, Plant, Room Manager and AutoVac read Grocy through these instead of the Grocy Sutra.

## Overview

**5.30.0 to 5.30.2:** stock entries are labelled `verified`, `recorded`, `estimated`, `default_derived` or `unknown`. `stock_waste_expired` wastes anything but `recorded` or `verified` only when its id is also in `verified_ids`. `stock_list_volatile` and `stock_area_volatile` scan stock entries, page, and treat 5 days as due soon; buckets carry `entries[]` and `review_required`. `stock_audit_perishable` lists undated perishable stock in perishable locations.

Inventory 5.14.4 aligns the help, tool manifest, and response version. If the MCP description still shows an older version after a script reload, refresh the connector schema.

Since 5.7: `register` repairs the schema on start and daily, list reads report `result.truncation` (total, returned, truncated), and the health check warns when Grocy is configured but its schema is not deployed.

Grocy is the governed inventory, location, shopping, and chore surface for ZenOS-AI. The plugin does not treat Grocy as a loose pantry lookup. It treats Grocy as a durable ERP-style system with explicit IDs, strict ambiguity checks, and controlled write paths.

In practical terms:

* Products, stock entries, locations, units, shopping lists, chores, recipes, tasks, and batteries live in Grocy.
* ZenOS-AI tools call `zen_dojotools_inventory` for normal work.
* `zen_sutra_grocy` is the lower-level REST dispatcher and should stay internal unless the inventory tool explicitly points there.
* AutoVac and SpaMaster use Grocy for consumable parts and supplies, but each stores its own local catalog pointer in its cabinet config.

---

## Why This Component Is Different

Most ZenOS tools own their domain state directly in cabinets. Grocy is different: it is both an external application and a shared physical inventory graph. ZenOS stores local intent and catalog bindings, while Grocy remains the authority for stock, locations, chores, shopping, and product IDs.

That split is intentional:

| Layer | Authority | Example |
|-------|-----------|---------|
| Component cabinet | Tool-specific catalog bindings | AutoVac part key `hepa_filter` maps to Grocy product ID + wear sensor |
| Grocy | Physical inventory truth | Current spare filters in stock, storage location, shopping list entry |
| Room Manager | Spatial context | Area anchor, safety notes, room context slices |
| Postman | Human acknowledgement | "Spare on hand, replace this part?" |

---

## Inventory Flow

```mermaid
flowchart LR
  subgraph Components["Domain Components"]
    AutoVac["AutoVac"]
    SpaMaster["SpaMaster"]
    RoomManager["Room Manager"]
  end

  subgraph LocalState["ZenOS Local State"]
    AVDrawer["household.autovac.grocy_catalog"]
    SpaConfig["household.spa_config.grocy_catalog"]
    Spatial["room_topology spatial data"]
  end

  subgraph GrocyLayer["Grocy Inventory Layer"]
    Inventory["zen_dojotools_inventory"]
    Advanced["zen_sutra_grocy"]
    Grocy["Grocy API"]
  end

  subgraph HumanLoop["Human Loop"]
    Shopping["Shopping list"]
    Chores["Maintenance chores"]
    Postman["Postman notification"]
  end

  AutoVac --> AVDrawer
  SpaMaster --> SpaConfig
  RoomManager --> Spatial
  AVDrawer --> Inventory
  SpaConfig --> Inventory
  Spatial --> Inventory
  Inventory --> Advanced --> Grocy
  Inventory --> Shopping
  Inventory --> Chores
  AutoVac --> Postman
  SpaMaster --> Postman
  Postman --> AutoVac
  Postman --> SpaMaster
```

Read this as two truths meeting in the middle: the component knows what a part means inside its domain, and Grocy knows whether the part exists, where it is, and whether it needs to be purchased or logged as used.

---

## Core Inventory Modes

| Mode | Use |
|------|-----|
| `stock_check_item` | Current stock level + storage location for a product |
| `stock_where_is_item` | Find where a product is stored — returns identical data to `stock_check_item`; prefer `stock_check_item` to avoid a redundant call |
| `stock_entries_for_item` | Raw stock entries for a product |
| `stock_buy_product` | Create or resolve a product, then add stock |
| `stock_add_purchase` | Add purchased stock for an existing product |
| `stock_consume` | Remove stock after use or replacement. Optional `spoiled: true` marks the consumption as waste/spoilage in Grocy's native stock log instead of a normal consume (default `false`). |
| `waste_history` | Read-only: Grocy's own `spoiled=true` consume bookings (native waste log), optionally scoped to one `product_id`. `GET /objects/stock_log?query[]=spoiled=1` |
| `bulk_stock_add` | Add stock (purchase) for a BOM list of products. Every line is resolved and checked before anything is written (see [preflight](#bulk_stock_add-preflight)); each booking is verified against Grocy's own record. Per-line overrides: `amount`, `price`, `unit`, `purchase_date`, `store`, `shopping_location_id`, `best_before_date`, `location_id`, `nonperishable`, `note`. `hold_invalid: true` books the clean lines and holds the rest. Requires `confirm_action: true` unless `dry_run: true`. |
| `receipt_intake` | Book a whole receipt: header, lines, discounts, coupons and tax, checked in cents first and safe to rerun. See [receipt_intake](#receipt_intake). |
| `stock_bbd_audit` | Read only. Stock entries whose best-before equals the purchase date on a product with a 0-day default: dates that were never real. |
| `stock_waste_expired` | Expired stock by entry. The preview (default) lists each one and excludes false-date suspects. `dry_run: false` with `confirm_action: true` wastes only the `entry_ids` a person approved, each from its own entry and read back. |
| `product_unit_audit` | Read only. Every product whose stock or purchase unit isn't a real unit, with its stock on hand. See [Product unit repair](#product-unit-repair). |
| `product_unit_repair` | Reconcile one such product onto a new product with a real unit, and move every reference to it. Preview by default; `confirm_action: true` writes. Inventory Schema Edit level 1. |
| `bulk_stock_reconcile_recent` | Reverse a duplicate/erroneous `bulk_stock_add` booking. For each product in `bom`, sums stock entries created at/after `since_timestamp` and subtracts that from the product's current total via `stock_inventory_adjust` — deliberately not `stock_undo_booking` or `stock_consume` (see code comments for why). `dry_run` defaults `true`; requires `confirm_action: true` to actually write. |
| `shopping_add_product` | Add a specific product to the shopping list. Returns `{product_id, product_name, amount, list_id, action}` |
| `shopping_remove_product` | Remove a product from the shopping list. Returns `{product_id, product_name, amount, list_id, action}` |
| `stock_area_summary` | Area-level container and stock count rollup |
| `stock_area_volatile` | Volatile items (overdue/due_soon/expiring) scoped to a HA area |
| `stock_area_inventory` | Full denormalized room inventory: locations, products, amounts |
| `room_brief` | Chores + stock summary for a HA area in one call (`homeassistant_area_id`; refused without one). Chore discovery uses three paths: (1) chore area-tagged via `homeassistant_area` userfield, (2) chore product stocked at area location, (3) product `ha_labels` contains area slug. Each chore entry includes its `product_id` (none for unlinked chores). |
| `chores_by_area` | Maintenance chores connected to an HA area. Takes `homeassistant_area_id`; a call with no area is refused with `guarded: ... needs homeassistant_area_id` |
| `chores_execute` | Mark a chore complete |
| `chores_tag` | Set `homeassistant_area` and/or `entity_id` userfields on an existing chore — required for `chores_by_area` and `room_brief` area discovery |
| `tasks_add` | Create a new Grocy task |
| `tasks_tag` | Set `homeassistant_area` userfield on an existing task |
| `stock_entry_update` | Edit a stock entry (best_before_date, location, price). Writes to the numeric entry id with only the fields Grocy edits (the rest carried forward), then reads the entry back. Returns `{product_id, product_name, entry_id, verified: true, persisted}`, where `persisted` is the entry as Grocy now holds it; a write Grocy refuses or that doesn't show the new values answers `STOCK_ENTRY_WRITE_FAILED`, `STOCK_ENTRY_UNVERIFIED` or `STOCK_ENTRY_NOT_PERSISTED` (v5.9.7). **Fixed (v5.3.1):** calling this with only `entry_id` (no product context to resolve first) previously left the pre-fetch `current_entry_base` as `none`, silently sending an empty PUT payload. It now fetches the entry directly via `objects/stock?query[]=id=<entry_id>` when only `entry_id` is given, and derives the true `stock_id` from that fetched record rather than trusting the caller-supplied `entry_id` directly. |
| `stock_register_asset` | Register a permanent physical asset and stock one unit |
| `locations_metadata_set` | Bind Grocy locations to HA area and parent/container metadata |
| `provision_bom` | Native BOM provisioner — unit resolution, product create/find, meta update, HA label tagging, chore create/find, chore tag, installed stock seed — all in one call. Requires `bom` (JSON string) and `confirm_action: true`. Returns `catalog` dict keyed by part key with `product_id`, `unit_id`, `chore_id`, `storage_location_id`, `consume_location_id`, `is_new`. Each part gets its own product: the fallback lookup skips a product an earlier part of the same run created (5.9.8). Every part needs `best_before_days` (on the part or once at the BOM root): the days it keeps, or `-1` for never. A BOM without it is refused before anything is written. |
| `userfields_list` | List all Grocy userfield schema definitions. Optional `entity=` filter |
| `userfields_create` | Create a new userfield on a Grocy entity. Idempotent — returns `already_exists` if `entity.field_name` exists. Required: `entity`, `field_name`, `field_caption` |
| `userfields_deploy` | Idempotent deploy of canonical ZenOS userfield schema — creates missing fields, skips existing, stamps `schema_version` to household cabinet |
| `userfields_repair` | Diff live Grocy schema vs canonical. Reports `ok/missing/type_drift/caption_drift/unknown` + version delta. Unless `dry_run=true`, creates missing fields, patches captions, and widens type drift to a text type; other type changes are reported only |
| `userfields_delete` | Delete a userfield schema definition by ID. Warns if canonical. Requires `confirm_action=true` |
| `userentities_list` | List all custom Grocy userentity types |
| `userentities_create` | Create a new custom userentity type. Required: `item` (snake_case slug), `field_caption`. Returns `entity_qualifier` — the string used in `userfields_*` and `userentity_values_*` calls |
| `userentities_delete` | Delete a custom userentity and all its userobjects. IRREVERSIBLE. Requires `confirm_action=true`. Preview without it. |
| `userobjects_list` | List userobjects. Optional `userentity_id` filter. |
| `userobjects_create` | Create a userobject under a userentity. Required: `userentity_id`. Returns `created_id` — use immediately with `userentity_values_set` to attach field values |
| `userobjects_delete` | Delete a userobject. Requires `userobject_id`, `confirm_action=true` |
| `userentity_values_get` | Read all userfield values for a userobject. Required: `entity` (the `userentity-{name}` form), `userobject_id` |
| `userentity_values_set` | Write userfield values for a userobject. Required: `entity`, `userobject_id`, `values_json` (JSON dict string) |

Use `mode=help` on `zen_dojotools_inventory` for the complete 96-operation catalog.

**`slim_objects` field:** Pass `slim_objects: true` on any large object list fetch (products, locations, chores) to return only `{id, name}` per item — prevents template overflow on big catalogs.

---

## Machine supplies

For a machine set up in [Plant](../components/plant_manager.md#machine-watcher), label its supply products with
the machine's name (`dishwasher`). Modes that change something preview unless `confirm_action=true`.

| Mode | What it does |
|---|---|
| `machine_checkup` | read only: what is wrong with a machine's supplies, each with the call that fixes it |
| `checkup_dismiss` / `checkup_restore` | remember, or forget, a "no" to a checkup question (per product and machine) |
| `supply_per_run` | how much one cycle uses, on the product (`0` clears it) |
| `machine_run` | takes one cycle's supplies from stock; the machine watcher calls it |
| `swap_supply` | the product now in use replaces another, carrying the per-run amount |
| `retire_product` | retires a product |

These add the product fields `zen_not_for` and `zen_per_run` (schema 1.11.0). `userfields_deploy` creates them,
or the daily self-repair does. `chores_find` takes `chore_id` or `item`, `chores_list` answers short rows a page
at a time, and `mode=help item=<operation>` gives the detail for one operation.

---

## Area And Location Model

Grocy locations can be bound into Home Assistant topology with userfield metadata:

| Field | Purpose |
|-------|---------|
| `homeassistant_area` | HA area slug associated with the Grocy location |
| `grocy_parent_location_id` | Parent container ID for nested storage |
| `grocy_location_subclass` | Semantic role such as `anchor`, `container`, `zone`, or `virtual` |
| `placement_priority` | Sort order inside the area |

This is what lets Room Manager ask "what inventory belongs to this room?" without hand-maintained entity lists. The important room-facing modes are:

* `stock_area_summary`: compact count and anchor view for a room or area.
* `stock_area_volatile`: volatile items (overdue, due soon, expiring) scoped to a HA area.
* `stock_area_inventory`: denormalized detailed view with product names and amounts.
* `chores_by_area`: maintenance chores discovered through stocked products or direct `homeassistant_area` tags. A chore's own explicit `homeassistant_area` tag always wins over the product/location fallback — a chore tagged to a different area is never included just because its product happens to be bulk-stocked in this area's location.

---

## stock_area_volatile

Returns all volatile (overdue, due-soon, or expiring) items whose `location_id` falls inside the given HA area.

**Input:** `homeassistant_area_id` (required) — HA area slug (e.g., `kitchen`).

**How it works:**

1. GET `/objects/locations` — collect all Grocy locations tagged with `userfields.homeassistant_area` matching the requested area. Build the area location ID set.
2. GET `stock/volatile` — fetch the whole-house overdue/due_soon/expiring lists.
3. For each item in all three lists: include it if `item.location_id` is a member of the area location ID set.

Area membership is determined by the stock entry's storage location (`item.location_id`), not the product's default location. Items without a `location_id` are excluded.

**Response shape:**

```json
{
  "status": "success",
  "mode": "stock_area_volatile",
  "area_id": "<area_slug>",
  "location_ids": [<int>, ...],
  "overdue": [...],
  "due_soon": [...],
  "expiring": [...],
  "counts": {
    "overdue": <int>,
    "due_soon": <int>,
    "expiring": <int>
  }
}
```

Items in `overdue`, `due_soon`, and `expiring` are the full Grocy volatile entry objects — the same shape returned by `GET stock/volatile`.

**If the area has no tagged locations:** `location_ids` is `[]` and all three item lists are empty (no error).

**Example:**

```yaml
zen_dojotools_inventory:
  mode: stock_area_volatile
  homeassistant_area_id: kitchen
```

---

## AutoVac Integration

AutoVac uses Grocy for robot consumables: bags, filters, brushes, pads, and other model preset parts.

```mermaid
flowchart TD
  Provision["AutoVac consumables provision"]
  Robot["Resolve vacuum entity and serial number"]
  Locations["Create or resolve robot, dock, bin, and spare locations"]
  Products["Create or resolve part products from model preset"]
  Catalog["Write household.autovac.grocy_catalog"]
  Wear["autovac_wear sensors"]
  Check["check_wear"]
  Stock["Grocy stock check"]
  Decision{"Spare on hand?"}
  Replace["Postman: replace part"]
  Shop["Add product to shopping list"]
  Chore["Execute linked maintenance chore"]

  Provision --> Robot --> Locations --> Products --> Catalog
  Catalog --> Check
  Wear --> Check
  Check --> Stock --> Decision
  Decision -->|yes| Replace --> Chore
  Decision -->|no| Shop --> Replace
```

AutoVac stores its Grocy bindings in the `autovac` drawer under `grocy_catalog`. Each part entry can include:

* `product_id`
* `name`
* `sku`
* `storage_location_id`
* `installed_location_id`
* `min_stock`
* `chore_id`
* `category`
* `wear_sensor_key`
* `wear_threshold`
* `wear_entity`

The operational loop is:

1. `mode=consumables action=provision` builds the catalog and writes the cabinet binding.
2. `mode=check_wear` reads wear sensors from `autovac_wear` labels and compares them to catalog thresholds.
3. If a part is worn, AutoVac checks stock through Grocy.
4. If stock exists, Postman tells the human a spare is available.
5. If stock is missing, AutoVac adds the item to the Grocy shopping list.
6. `action=log_replaced` consumes one spare and executes the linked chore when `chore_id` exists.
7. `action=log_purchased` adds new spares to the configured storage location.

See also: [AutoVac](../components/autovac.md).

---

## SpaMaster Integration

SpaMaster uses Grocy for spa parts and chemistry supplies. It combines preset-driven catalog creation with stock, shopping, and maintenance chores.

```mermaid
flowchart TD
  Setup["SpaMaster setup"]
  Preset["Model and chemistry presets"]
  Location["Create or resolve spa area location"]
  Parts["Create part products"]
  Chems["Create chemistry supply products"]
  Chores["Find or create maintenance chores"]
  Catalog["Write spa_config.grocy_catalog"]
  Status["consumables status"]
  Shopping{"Low or out?"}
  AddShop["add_to_shopping"]
  Replace["log_replaced"]
  Purchase["log_purchased"]
  Consume["Grocy stock_consume"]
  AddStock["Grocy stock_add_purchase"]

  Setup --> Preset --> Location
  Location --> Parts --> Catalog
  Location --> Chems --> Catalog
  Parts --> Chores --> Catalog
  Catalog --> Status --> Shopping
  Shopping -->|yes| AddShop
  Replace --> Consume --> Chores
  Purchase --> AddStock
```

SpaMaster stores its Grocy bindings in `spa_config.grocy_catalog`. The catalog is split into `parts` and `chem_supplies`, then combined at runtime for consumable actions.

The operational loop is:

1. `mode=consumables action=provision` loads a spa preset, creates or reuses products, creates or reuses chores, and writes the catalog.
2. `action=status` reports current stock and reorder flags.
3. `action=add_to_shopping` queues all low or out items to the Grocy shopping list.
4. `action=log_replaced part=<key>` consumes stock and executes the linked maintenance chore when present.
5. `action=log_purchased part=<key> amount=<n>` adds purchased stock to the part's configured storage location.

See also: [SpaMaster](../components/spamaster.md).

---

## First-Time Setup

1. Add the Grocy API key to `secrets.yaml`:

```yaml
grocy_api_key: <your_api_key>
```

2. Set the address (restart first, so the secret is loaded). It is tested and stored, and a new address asks a
   person to approve it. See [Connecting a service](connecting_services.md).

   ```yaml
   action: script.zen_dojotools_systemtools
   data:
     mode: integration_configure
     integration: grocy
     input_json:
       action: set
       url: https://<your-grocy-host>
     confirm_action: true
   ```

Do not add a trailing slash. Use HTTPS, not HTTP. If a reverse proxy redirects HTTP to HTTPS, Home Assistant may follow the redirect in a way that changes POST requests into GET requests, which breaks writes.

3. Expose `zen_dojotools_inventory` to the conversation agent if the agent should help with household inventory. Keep `zen_sutra_grocy` internal — it is the low-level REST dispatcher and is not MCP-exposed.

4. Provision domain catalogs from the owning tools:

```yaml
zen_dojotools_autovac:
  mode: consumables
  action: provision
  model_preset: roborock_s8_pro_ultra
```

```yaml
zen_dojotools_spamaster:
  mode: consumables
  action: provision
  model_preset: caldera_utopia_florence_2024
```

---

## Getting Started — Area Inventory

This walkthrough assumes Grocy is reachable (API key and URL configured) and at least one HA area exists. The goal: one room's inventory visible to Room Manager and queryable by area.

### Step 1 — Tag a Grocy location with an HA area

Create the Grocy location in the Grocy UI if it does not exist. Then bind it to an HA area slug:

```yaml
zen_dojotools_inventory:
  mode: locations_metadata_set
  location_id: 12              # Grocy location ID (integer)
  homeassistant_area: kitchen  # HA area slug
  grocy_location_subclass: anchor
```

Use `anchor` for the primary location of the area. Use `container` for nested shelves or bins inside the anchor. A room can have multiple tagged locations — all of them contribute to area queries.

Audit the binding after tagging:

```yaml
zen_dojotools_inventory:
  mode: locations_audit
```

Returns all Grocy locations with their `homeassistant_area` userfield. Confirm the slug matches an active HA area.

### Step 2 — Add products and stock them

In the Grocy UI, set each product's default location to the tagged location. Purchased stock defaults to that location. Alternatively, use `stock_buy_product` to create a product and stock it in one call:

```yaml
zen_dojotools_inventory:
  mode: stock_buy_product
  item: "Dish Soap"
  amount: 2
  location_id: 12    # anchor location for kitchen
```

### Step 3 — Verify the area summary

```yaml
zen_dojotools_inventory:
  mode: stock_area_summary
  homeassistant_area_id: kitchen
```

Returns container count, product count, and stock totals for the area. Correct counts confirm the area binding is working.

### Step 4 — Check volatile items

```yaml
zen_dojotools_inventory:
  mode: stock_area_volatile
  homeassistant_area_id: kitchen
```

Returns overdue, due-soon, and expiring items whose stock entries are located inside the area. Empty results are normal if no items have open or best-by dates set.

### Room Manager reads this automatically

Once locations are tagged, Room Manager's `+inventory` slice calls `stock_area_volatile` for the room on every expand. No additional configuration is needed:

```yaml
zen_dojotools_room_manager:
  mode: room
  area_id: kitchen
  output_fields: "+inventory"
```

The `inventory` slice in the response carries the kitchen's volatile items from this point forward.

---

## Null Unit Safety

`stock_buy_product` and `stock_add_purchase` both guard against products with `qu_id_stock = null`. A null unit product cannot receive stock — Grocy rejects the transaction. Instead of silently failing, both modes now return immediately:

```json
{
  "status": "error",
  "message": "Product {id} has no stock unit. Set a unit via update_product_meta before adding stock.",
  "fix": "mode=update_product_meta product_id=<id> unit_id=<id>"
}
```

**Root cause:** a product created or updated with a unit that didn't resolve was stored with no unit. Grocy permanently blocks unit changes via API once stock history exists.

**The guard (5.12.2):** the Grocy Sutra now refuses, for every caller, a product create whose stock or purchase unit isn't a real unit, and an update that carries one (`invalid_product_unit`). `update_product_meta`, `products_tag` and `provision_bom` no longer copy an empty unit back on their full-record writes. A product that already has no unit is fixed with [`product_unit_repair`](#product-unit-repair).

**Prevention:** `catalog_add_product` now resolves the instance default unit ("each" → "Piece" fallback) when `unit_id` is omitted, before creating the product. `provision_bom` always passes `unit_id` — use it for any multi-part provisioning scenario.

**`unit_conversions_add` global guard:** Calling `unit_conversions_add` without a `product_id` (global scope) now requires `confirm_action: true`. Global unit conversions affect all products in the instance and are a common source of accidental side effects. Scoped (per-product) conversions do not require confirmation.

**`units_add` reactivation (v5.3.1):** if a unit name matches an existing but inactive unit, `units_add` now reactivates it instead of erroring on the duplicate name.

---

## bulk_stock_add preflight

Every line is resolved and checked before anything is written:

| Check | Rule |
|---|---|
| Product | `product_id`, or an exact name. Several matches is ambiguous: refused, never guessed. |
| Units | A product with no purchase or stock unit is refused. A line whose `unit` isn't the product's purchase unit is refused. |
| Parent | A product with no stock of its own (`no_own_stock`) is refused. |
| Purchase date | A real date, not in the future. None means today, with a warning. |
| Store | An exact name, else one partial match (with a warning), else refused. Or `shopping_location_id`. |
| Best-before | An explicit date wins. `nonperishable` or a product default of -1 means never. A default of N days is the purchase date plus N. **A default of 0 means unknown and is refused**, not booked as expiring the day it was bought. |

A line with errors stops the whole call, and nothing is written, unless `hold_invalid: true`. Then the valid lines are booked and the rest are held. Each booking is checked against Grocy's own booking record (purchase date, best-before, store, amount) and returns its booking and stock ids; a booking that failed, couldn't be verified or doesn't match says so. `purchased_date` is also sent by `stock_add_purchase`, `stock_buy_product` and `stock_add_by_barcode`.

A call-level `note` isn't applied yet; give each line its own `note`.

---

## receipt_intake

A receipt is booked as a receipt, not as a list of purchases.

```yaml
mode: receipt_intake
dry_run: true          # the default: returns the plan
receipt:
  receipt_id: GROCER-2026-01-15-0001
  store: Corner Grocer   # or shopping_location_id
  purchase_date: "2026-01-15"
  subtotal: 9.96
  tax: 0
  total: 9.96
  lines:
    - {line: 1, product_id: 101, description: MILK 2% GAL, amount: 2, unit: Gallon, unit_price: 5.48, line_total: 10.96}
    - {line: 2, name: Cake Mix, type: free, line_total: 0}
    - {line: 3, description: DIGITAL COUPON, type: coupon, line_total: -1.00}
```

- **Header:** `receipt_id`, `store` or `shopping_location_id`, `purchase_date`, `subtotal`, `tax`, `discounts`, `total`, `source_ref`, `notes`.
- **Lines:** `line`, `product_id` or `name`, `description`, `amount`, `unit`, `unit_price` and/or `line_total`, `type` (`item`, `free`, `discount`, `coupon`), plus the bulk line keys (`best_before_date`, `nonperishable`, `location_id`, `note`).
- **The money is checked in cents before anything is written:** `amount × unit_price = line_total` per line (within 1¢, and only when the receipt gives both), items − discounts = subtotal and subtotal + tax = total (within 2¢). A receipt that doesn't balance is refused unless `allow_unbalanced: true`.
- **Discounts and coupons** are recorded, never stocked. **Free lines** book at price 0. **Tax** is recorded, never spread into item prices.
- **Item lines** go through the [bulk preflight](#bulk_stock_add-preflight). A line with no count or weight is held, never guessed.
- **Units convert with Grocy's own factor.** When the printed unit differs from the product's stock unit (a pound of coffee into a gram product), the line is converted with the product's own conversion (`qu_conversion_factor_purchase_to_stock`), and the preview shows the printed amount and unit, the factor and where it came from, and the stock amount. A factor is never invented and a catalog unit is never edited: a missing or zero factor, or a factor of 1 between different units with no conversion row, holds the line. Unit labels compare trimmed, case-folded and without trailing dots or plurals, on both sides.
- **Priced per stock unit, exactly.** The price is the net line total divided by the stock amount (eight decimals), not a rounded unit price, and Grocy keeps the sub-cent price. After each booking, the price times the amount from Grocy's own booking record must equal the receipt line within half a cent; if not, the run **stops** and later lines are not booked.
- **Products Grocy weighs with the container (tare weight).** Grocy reads an add amount for these as total weight including the container, minus the stock held, minus the tare. The tool sends the delta plus the stock now plus the tare, reads the stock right before the write, and verifies the booked delta.
- **Safe to rerun.** Each booking's note is `rcpt:<receipt_id>/L<line>/R<receipt object>`. A rerun reads Grocy's stock log (notes survive consumption) and books only the lines that are missing.
- **Kept in Grocy** as user objects: the `receipt` and `receipt_line` user entities (schema 1.4.0; `userfields_deploy` creates them).

---

## Product unit repair

A product saved with no stock unit and then stocked can never get one through Grocy's API: Grocy changes a stocked product's unit only through a conversion from the old unit, and there is no old unit. The product id has to change, and everything that points at it has to follow.

1. **`product_unit_audit`** (read only, a one-time check) lists every product whose stock or purchase unit is stored as empty, `None`, `null` or 0, or as a unit that no longer exists, with its stock on hand.
2. **`product_unit_repair product_id=<id> unit_id=<id>`** previews by default; `confirm_action: true` writes. It:
   - maps every reference first: in Grocy (stock, barcodes, chores, recipe ingredients, shopping list, meal plan, child products, user objects), in every cabinet (any `product_id` / `grocy_product_id` / `machine_product_id` key; kata and history cabinets are skipped), and in Mealie foods. A reference with no handler stops the product before anything is written;
   - renames the old product `<name> (retired #<id>)`, creates the new one with the unit from the start (fields, userfields, barcodes and parent copied), and rebooks each stock entry with its own dates, price, location, store and note;
   - zeroes the old stock by an inventory correction, not a consume, and repoints every reference through its owner (Room Manager, Mealie, Spa Manager's `consumables action=repoint`). A retired robot's Autovac catalog and receipt lines keep pointing at the old product as history;
   - sets the old product inactive, and verifies: no live reference to the old id, and stock totals equal.

Each step is journaled in the scratch cabinet, and a rerun continues from the journal. A finished repair deletes its journal. If the journal write can't be confirmed, the repair stops before any Grocy write.

---

## update_product_meta

Update fields on an existing product. Notable fields (v5.3.1):

| Field | Purpose |
|-------|---------|
| `best_before_days` | Default shelf-life-after-purchase for this product, in days. `-1` disables. Feeds Perishable Storage Coaching's recommendation flow. |
| `due_days_after_open` | Days until due once opened (distinct from `best_before_days`, which is unopened shelf life). |
| `no_own_stock` | Grocy's "does not have its own stock" flag — for parent/grouping products that track child products' stock instead of their own. |
| `quick_consume_amount` | Sets the product's quick-consume amount. Grocy auto-scales this on any unit switch in the same request — if you're also changing `unit`/`unit_id`, set the corrected `quick_consume_amount` in a separate follow-up call with no unit change. |
| `quick_open_amount` | Sets the product's quick-open amount. Same Grocy auto-scaling-on-unit-switch caveat as `quick_consume_amount`. |

`update_product_meta` now distinguishes "the caller explicitly asked to change the unit" from the tool's own internal unit auto-resolution (which runs for every stock-math mode regardless of caller intent). This gates the unit-write branches so a call that only touches, e.g., `quick_consume_amount` or `min_stock_amount` never silently resets `qu_id_stock` back to an auto-resolved default as a side effect.

---

## Perishable Storage Coaching

New in v5.3.1. Locations and products can be tagged `catalog_class: perishable_storage` or `catalog_class: non_perishable`. Classification is inherited by walking up the location's parent chain (`grocy_child_location_ids`) if not set directly, so tagging one shelf tags its whole sub-tree.

- **`stock_audit_perishable`** — paginated cross-reference of all locations/stock against never-expire products stored in a `perishable_storage`-classed location. Surfaces products that likely should have a `best_before_days` set but don't.
- **Perishable Storage Coach hook** — fires on `stock_buy_product`/purchase/transfer into a perishable-classed location. If the product has no `best_before_days` set, the response includes a soft recommendation to set one — never blocks the write.

---

## COGS Coaching

New in v5.3.1, works alongside [`zen_codex_finance_cogs`](firefly_iii.md#codex-tier). Products tagged with the HA label `cogs_tracked` get cost-of-goods-sold treatment:

- **COGS Zone Coach** — buy/purchase/transfer/adjust actions into a `cogs_zone`-tagged location warn (non-blocking) if the product isn't `cogs_tracked` yet.
- **COGS Read Coach** — `stock_check_item`/`stock_where_is_item`/`stock_entries_for_item` warn on cost-basis gaps for tracked products.
- **COGS Undo Coach** — `stock_undo_booking` warns that Firefly is not automatically reversed; a matching reversal must be posted separately via the finance codex.
- **Auto-post hook** — consuming a `cogs_tracked` product automatically calls `zen_dojotools_finance mode=run case=cogs_post`, posting the COGS transaction to Firefly.

---

## Battery Management

New in v5.3.1. Grocy-side tracking of rechargeable batteries as stock, cross-referenced against the HA "Battery Notes" integration for non-rechargeable device batteries. This is distinct from the Lens Bus `zen_stack_battery` provider ([Battery Notes Plugin](battery_notes.md)) — that provider answers "what needs a battery, by area" for the Lens Bus; these Grocy modes answer "manage rechargeable battery stock and charge cycles" and "cross-reference Battery Notes sensors against Grocy stock for replacement/shopping decisions." They read the same underlying HA sensors but serve different callers.

| Mode | Purpose |
|------|---------|
| `batteries_due` | Rechargeable batteries bucketed by charge status: `overdue`, `due_today`, `due_soon`, `ok` |
| `batteries_journal` | Charge-cycle history, optionally filtered to one battery |
| `batteries_charge_undo` | Undo a specific charge cycle by its journal entry ID |
| `battery_status` | Low-battery triage across the house — groups HA Battery Notes devices by area with a Grocy stock cross-reference |
| `battery_overdue` | Devices not replaced in `days_threshold` days (template-only, reads Battery Notes sensors) |
| `battery_replace` | Atomic: logs the replacement in Battery Notes (`battery_notes.set_battery_replaced`) AND consumes one unit from Grocy stock |

---

## Logistics KFC Components

`zen_sutra_logistics` (`packages/zenos_ai/plugins/grocy/sutra_logistics.yaml`) is a sibling KFC-manifest-only file — no FileCabinet calls, no REST calls, pure `zen_dojotools_manifest mode=bootstrap_kfc` registration. It declares two components:

| Component | Seeds | Trigger |
|---|---|---|
| `logistics_intake` | `zen_dojotools_inventory mode=stock_list_by_location` (Kitchen Island catalog intake) | Daily midnight + noon |
| `logistics_volatile` | `zen_dojotools_inventory mode=stock_list_volatile` (overdue/expiring stock) | Daily midnight + noon |

Battery KFC was deliberately moved out of this file to `zen_stack_battery` (see [Battery Notes Plugin](battery_notes.md)) — it is not duplicated here.

---

## Userfields Schema Management

ZenOS uses Grocy userfields to bind inventory objects to HA topology. The canonical schema is version **1.6.0**, **163 userfields** in all. 1.3.0 defined **108**, 1.4.0 added the `receipt` and `receipt_line` user entities and their fields for [receipt_intake](#receipt_intake), 1.5.0 added the `shelf_life_profile` user entity and nine product fields for shelf-life profiles, and 1.6.0 adds three profile fields (`match_groups`, `match_locations`, `exclude_terms`) for the classifier. The 1.3.0 layout:

- **33 on Grocy's own objects:** products (20), locations (8), chores (2), tasks (1), shopping lists (1), shopping locations (1).
- **75 on three ZenOS user entities** that `userfields_deploy` also creates: `depreciable_asset` (42, the finance depreciation codex), `catalog_item` (21, Library's physical items) and `asset_allocation` (12).

The exact list for your installed version is what `userfields_repair dry_run: true` reports (see below); treat that as the source of truth if this page falls behind.

### Deploying the Schema

On a fresh Grocy install, run:

```yaml
zen_dojotools_inventory:
  mode: userfields_deploy
```

Idempotent — safe to re-run. Creates any missing fields, skips existing ones, stamps `schema_version: "1.6.0"` to the household cabinet under `grocy_schema`. **Run it before using any area-scoped inventory mode** (`chores_by_area`, `locations_get_by_area`, `room_brief`); without the schema, locations carry no `homeassistant_area` and those modes return nothing.

### Auditing the Schema

```yaml
zen_dojotools_inventory:
  mode: userfields_repair
  dry_run: true
```

Returns `deployed_version`, `healthy: true/false`, and counts for `ok / missing / type_drift / unknown`. Use `dry_run: false` (or omit) to fix in place. After a real run, `healthy` reflects the result of that run, and any patch that failed is listed in `failed`. You rarely need to run it yourself: the schema heals itself. On HA start and daily, `zen_dojotools_manifest bootstrap_stacks` calls inventory `register`, which queues a real `userfields_repair`; that run creates any missing user entities and fields, fixes captions and text-type drift, and stamps the schema version. `userfields_deploy` and `userfields_repair` need no certification because they only converge to the canonical schema.

`unknown` fields are ones Grocy has that are not in the ZenOS canonical schema — `products.mealie_ingredient_id` is a common example (Mealie-owned, expected). Not a bug.

### Listing All Fields

```yaml
zen_dojotools_inventory:
  mode: userfields_list
  entity: locations   # optional filter: locations|products|chores|tasks
```

### Canonical Field Reference

| Entity | Field | Purpose |
|--------|-------|---------|
| `locations` | `homeassistant_area` | HA area slug bound to this Grocy location |
| `locations` | `grocy_parent_location_id` | Parent container ID for nested storage |
| `locations` | `homeassistant_entity_id` | HA entity_id representing this location |
| `locations` | `homeassistant_labels` | JSON array of HA labels |
| `locations` | `placement_priority` | Sort order for conflict resolution |
| `locations` | `grocy_location_subclass` | `suite\|room\|container\|furniture\|shelf\|drawer\|...` |
| `locations` | `grocy_child_location_ids` | JSON array of child location IDs |
| `products` | `homeassistant_area` | Direct product-to-area link |
| `products` | `hazmat_class` | `flammable\|corrosive\|toxic\|oxidizer\|other` |
| `products` | `zen_asset_type` | `consumable\|asset\|equipment` |
| `products` | `catalog_class` | `perishable_storage\|non_perishable` (also used on `locations` — see [Perishable Storage Coaching](#perishable-storage-coaching)) |
| `products` | `cogs_tracked` (`ha_labels`) | Not a userfield — an HA label. Presence triggers COGS auto-posting on consume; see [COGS Coaching](#cogs-coaching) |
| `userentity-depreciable_asset` | `tax_context`, `owner_entity`, `paid_by_entity`, `reimbursement_status`, `allocation_method`, `business_area_anchor`, `evidence_refs`, `tax_review_status` | Tax/allocation fields feeding `zen_codex_finance_depreciation` — see [Firefly III](firefly_iii.md#codex-tier) |
| `chores` | `homeassistant_area` | HA area ID — required for `chores_by_area` and `room_brief` discovery |
| `chores` | `homeassistant_entity_id` | HA schedule or todo entity linked to this chore |
| `tasks` | `homeassistant_area` | HA area ID for area-based task queries |

---

## ERP Object Substrate — Userentities and Userobjects

### Built-in entities vs. custom userentities

Grocy ships with a fixed set of built-in entity types: **products**, **locations**, **chores**, **tasks**, **recipes**, **shopping lists**, **batteries**. Their schemas are set — you can extend them with userfields, but you can't change their core structure.

**Userentities** are custom object types you define entirely. Each userentity is a named type (`room`, `vehicle`, `appliance`), and each instance of that type is a **userobject**. You define the schema yourself via userfields, create objects of that type, and read/write values per object.

The distinction:

| | Built-in (e.g. `location`) | Userentity (e.g. `room`) |
|---|---|---|
| Schema | Fixed by Grocy | Fully custom — you define every field |
| Instances | Locations created via Grocy UI or `locations_add` | Userobjects created via `userobjects_create` |
| Field values | Stored as userfields on built-in object | Stored via `userentity_values_set` per userobject |
| Queried by | `mode=locations_list` etc. | `mode=userobjects_list userentity_id=<id>` |
| Use case | Grocy storage bins, pantry zones | HA-aware rooms, vehicles, appliances, assets |

### The `room` userentity pattern

Grocy `locations` model *where things are stored* — a pantry shelf, a garage bin. They're fine for that. But a **room** in the ZenOS sense is something richer: it has an HA area slug, a floor, sensors, topology links, and chores/tasks attached to it.

A `room` userentity stores that extended room model inside Grocy's XRM layer:

```yaml
# Step 1: Create the userentity type (once)
zen_dojotools_inventory:
  mode: userentities_create
  item: room
  field_caption: "Home Room"
# → returns entity_qualifier: "userentity-room"

# Step 2: Define fields for this type
zen_dojotools_inventory:
  mode: userfields_create
  entity: userentity-room
  field_name: ha_area_id
  field_caption: "HA Area ID"

zen_dojotools_inventory:
  mode: userfields_create
  entity: userentity-room
  field_name: floor_id
  field_caption: "Floor"

# Step 3: Create a room object (one per room)
zen_dojotools_inventory:
  mode: userobjects_create
  userentity_id: <id from step 1>
# → returns created_id: 7

# Step 4: Write values
zen_dojotools_inventory:
  mode: userentity_values_set
  entity: userentity-room
  userobject_id: 7
  values_json: '{"ha_area_id": "kitchen", "floor_id": "ground_floor"}'

# Read back
zen_dojotools_inventory:
  mode: userentity_values_get
  entity: userentity-room
  userobject_id: 7
# → {values: {ha_area_id: "kitchen", floor_id: "ground_floor"}}
```

Once rooms exist as userobjects, you can attach chores and inventory stock to them directly in Grocy — the same graph that already tracks your consumables now tracks the spaces they live in. Room Manager remains the canonical topology source; the Grocy userentity is the inventory anchor.

---

## Troubleshooting

| Symptom | Likely cause | Check |
|---------|--------------|-------|
| Grocy reads work but writes fail | `grocy_url` is HTTP or proxy redirects POST | Set the address to HTTPS directly (`integration_configure`) |
| AutoVac says consumables are not provisioned | `autovac.grocy_catalog` missing | Run AutoVac `mode=consumables action=provision` |
| SpaMaster says consumables are not provisioned | `spa_config.grocy_catalog.parts` missing | Run SpaMaster `mode=consumables action=provision` |
| Room inventory is empty | Grocy locations are not tagged with `homeassistant_area` | Use `locations_metadata_set` or `locations_audit` |
| Maintenance chores do not appear by area | Chores are not linked to products or area userfield is missing | Check `chores_by_area` setup |
| Product update is blocked by unit error | Existing product has a null or incompatible quantity unit | Follow the tool's delete/recreate or conversion guidance |

---

## Source Notes

This page is derived from:

* `packages/zenos_ai/plugins/grocy/readme.md`
* `packages/zenos_ai/plugins/grocy/grocy.yaml`
* `packages/zenos_ai/plugins/grocy/sutra_logistics.yaml`
* [AutoVac](../components/autovac.md)
* [SpaMaster](../components/spamaster.md)
* [Firefly III — Codex Tier](firefly_iii.md#codex-tier)
* [Battery Notes Plugin](battery_notes.md)

## Asset service status

`asset_status_set` records `in_service` or `out_of_service` on a product, with a note and the last 10 changes. Returning an out-of-service asset asks for approval on the phone. `asset_status_get` reads one asset or pages through those with a status. `room_brief` and Plant `managed` list what is out of service. Nothing is switched. Needs schema 1.8.0 (`userfields_deploy`).

## Vendor links

`product_ref_add` with `ref_type=vendor` links a CRM company to a product, with a role and a preferred flag. `product_ref_remove` unlinks it. `product_refs_get` reads a product's vendors, or with only the company id lists its products. The company is checked when Rolodex is installed; nothing is created in the CRM. Needs schema 1.9.0 (`userfields_deploy`).

## Setting up an asset

`asset_provision` sets up one durable asset: product, location, area, asset type, Home Assistant labels and one unit of stock, and a Room Manager landmark when distance and bearing are given. It previews unless `confirm_action` is true, reuses what exists, never overwrites an area or type already set, and asks when the location is unclear. Labels must already exist.
