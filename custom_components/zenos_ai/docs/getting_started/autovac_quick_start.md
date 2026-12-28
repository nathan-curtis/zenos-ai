# AutoVac Quick Start

> **Version:** 2026.12.0 | **Last Updated:** Dec 2026
>
> **Requires:** Basic install complete (see [Install Guide](install.md) and [First Run](first_run.md))
> **Time:** ~15 minutes
> **What you get:** Your AI tracking your robot vacuum's cleaning schedule, consumable wear, and room-by-room history — and alerting you before things become a problem.

---

AutoVac is ZenOS-AI's vacuum management component. Once set up, your AI knows which rooms need cleaning, when the brushes are getting tired, and whether the robot is behaving or just hiding under the couch.

Five steps. Start to finish. This is the fast path — it gets scheduled runs and briefings working, nothing more. If you also want Postman policy seeding, Grocy consumables tracking, wear-sensor alerting, and the full AlertManager test suite, use **[AutoVac First Setup](autovac_first_setup.md)** instead (or come back to it later — nothing here conflicts with it).

---

## Before You Start

On a new install, turn on the `household` and `comms` tool batches: ask your AI, or use `zen_dojotools_systemtools mode=tool_setup`. See [Your First Components](first_run.md#your-first-components).

---

## Step 1 — Tag Your Vacuum Entity

AutoVac finds your vacuum through HA labels, not by entity ID. You'll tag the vacuum entity and a few optional sensors to unlock features.

**In Home Assistant:** Settings → Labels → create a label called `autovac` if it doesn't exist. Then go to your vacuum device, find its entity, and assign the `autovac` label.

**Before you can tag schedules:** You need at least one schedule entity to exist. In HA go to Settings → Helpers → + Create Helper → Schedule. Create one for each run window you want — e.g. `schedule.autovac_weekday_morning`, `schedule.autovac_weekday_evening`. Name them clearly; AutoVac finds them purely by label, so the name doesn't matter to the script — but you'll thank yourself later when you're looking at a list of helpers.

| Label | Entity to tag | Required? |
|---|---|---|
| `autovac` | Your robot vacuum entity (e.g. `vacuum.rosie`) | **Required** |
| `autovac_schedule` | Your schedule helper(s) for each run window | **Required** for scheduled runs |
| `autovac_dnd` | A Do Not Disturb binary sensor (blocks runs while it is `on`) | Optional |
| `autovac_water_low` | Low-water binary sensor (mop-capable robots) | Optional |
| `autovac_current_room` | Sensor that reports which room the robot is in | Optional |
| `autovac_battery` | Battery-level sensor, for integrations that keep the battery off the vacuum entity (the core Roborock integration does) | Optional |
| `autovac_status` | The robot's own status sensor, so a dock during a mop wash doesn't end the run | Optional |
| `autovac_duration` | The run-duration sensor (it must be on the vacuum's own device, and only one) | Optional |
| `autovac_wear` | Wear or remaining-life sensors, linked to the parts catalog in Step 4 | Optional |

If you're not sure which entity is the vacuum, go to Settings → Devices and find your robot. The primary entity is usually `vacuum.<name>`.

> Label objects are created in Step 2 if they don't exist yet. But the vacuum entity and schedule helpers must exist before you can assign them — HA can't label something that isn't there.

---

## Step 2 — Run Setup

Ask your AI:

> "Set up autovac"

Or with the explicit call:

> "Run autovac mode setup"

Your AI calls `zen_dojotools_autovac` in `mode=setup`. It scans your labels, checks what's wired, and tells you what it found and what's missing.

> **Certifications.** Setup, configure and preset need the `zenos.autovac.setup` certification, and the everyday controls (clean, run, queue, skip, pause, stop) need `zenos.autovac.operate`. Neither is part of the onboarding bundle, so the first time your AI needs one it asks you to approve it with a push notification on your phone. See the [Security & Certification manual](security_certification_manual.md).

**If labels are missing**, ask:

> "Set up autovac and create any missing labels"

This runs `mode=setup` with `config={"create_labels":true}`, which creates the core, status, duration, schedule-layer and day label objects HA doesn't have yet (create `autovac_battery` and `autovac_wear` yourself in Settings → Labels). (Creating labels also needs your AI to hold the `zenos.registry.label_lifecycle_control` certification, so it may ask you to approve that too.) You'll still need to assign entities to them (Step 1), then run setup again.

**What a healthy first-run setup response looks like** (the fields that matter):

```
result: ok
vacuum_entity: vacuum.rosie
rooms_configured: 0
schedule_entities_found: 2
missing_label_objects: []
tip: All labels wired, all rooms valid.
```

If setup reports `needs_config` (no vacuum, no schedule or no household cabinet), fix that first before moving on. A `warn` result that only lists optional labels in `missing_label_objects` is fine. Setup is your go/no-go gate. The first run also creates the AutoVac settings drawer, with the pre-run briefing push and the run notices turned off (see "What Happens Next").

---

## Step 3 — Configure Your Rooms

AutoVac tracks cleaning history and scheduling per room. You need to tell it which rooms exist and how often each should be cleaned.

Ask your AI to add each room:

> "Configure autovac room living_room with days between cleans 5"

> "Configure autovac room kitchen with days between cleans 3, requires mop"

> "Configure autovac room office with days between cleans 7, enabled false"

Room slugs should match your HA area names (lowercase, underscores for spaces). If your HA area name differs from the slug, you can specify it:

> "Configure autovac room master_bedroom with area id Master Bedroom"

**Settings you can configure per room:**

| Setting | What it does | Default |
|---|---|---|
| `days_between` | How many days before this room is considered overdue | 7 |
| `enabled` | Whether this room is included in schedule elections | true |
| `requires_mop` | Mop this room if water tank is available | false |
| `segment` | Map segment ID, only for legacy Xiaomi MiHome vacuums. Roborock and other area-capable vacuums clean by HA area and don't need it | none |
| `area_id` | HA area name if it differs from the room slug | slug |

You can always check a room's current config:

> "Show me the autovac config for the kitchen"

And see all rooms at once:

> "Autovac status"

---

## Step 4 — Provision Consumables

This step connects your robot to your Grocy inventory so your AI can track brush and filter wear.

> **Note:** This requires Grocy to be set up and the inventory tool to be working. If you skipped the Grocy setup, you can come back to this step later — AutoVac works without it, but you won't get consumable alerts.

Ask your AI:

> "Provision autovac consumables for a [your model here]"

Your AI needs to know your robot's model to pick the right parts catalog. Shipped presets: `roborock_s7_plus`, `roborock_s7_maxv_ultra`, `roborock_s8_plus`, `roborock_s8_pro_ultra`, `roborock_q7_max_plus`, `roborock_qrevo_edge_3_pro`, or `roborock_generic_dock` / `roborock_generic_dock_ultra` / `roborock_generic_dock_nomop` for unknown/generic models. There is also a staged catalog of Roborock, Dreame and Ecovacs models. A preview (`config={"preview":true}`) shows the parts and a hardware match for your vacuum, and writes nothing. If you're not sure, use the generic that matches your dock type.

The vacuum (or its device) must be assigned to a Home Assistant area, the one where the dock sits, or provisioning refuses with `vacuum_has_no_area`. Also tell your AI where spare parts are kept (`spare_storage_location` in the config, a Grocy location name); without it every part defaults to the dock location.

Your AI registers the vacuum as an inventory asset in Grocy and creates a catalog of wear parts (main brush, HEPA filter, side brushes, mop pad, etc.) linked to the robot's wear sensors.

When it's done, ask:

> "What's the autovac consumables status?"

You should see each part with its stock level and whether it is `ok`, `low` or `out`. To see wear percentages against the thresholds, ask for a wear check ("Check autovac wear"). If a part is worn, your AI will flag it and, if you're out of spares, add it to the Grocy shopping list automatically.

---

## Step 5 — Dry Run

Everything is wired. Let's confirm it's actually working.

Ask your AI:

> "Give me an autovac status report"

A healthy first report looks like this:

```
Vacuum: docked, battery 100%
Rooms: living room overdue (8 days), office ok, kitchen ok
Consumables: all healthy
Last run: yesterday — 3 rooms, 42 min
Next elected: living room
```

If the vacuum is currently cleaning, you'll see the active room and run duration. If consumables are low, you'll see which ones and by how much.

**If rooms show "overdue" immediately** — that's expected on first setup. A room with no last-cleaned date counts as due. Run a cleaning cycle and they'll update. If you just cleaned a room by hand, tell your AI (it records today's date):

> "Tell autovac the living room was just cleaned"

---

## What Happens Next

Once setup is complete, AutoVac runs automatically when a schedule turns on. The pre-run briefing and the run confirmations are opt-in: a fresh setup has both off. Turn them on by asking your AI, or with `mode=configure config={"briefing_push":true}` and `config={"run_notices":true}`. (`run_notices` gates the Starting, Finished, Run Skipped, Paused and Dry Run confirmations. Alerts such as Can't Start, Calendar Hold and worn parts are always on.)

With `briefing_push` on, about 30 minutes before each scheduled run your AI sends a briefing — a TTS announcement and a push notification with your options:

| Button | What it does |
|--------|-------------|
| **"Go now!"** | Starts the vacuum immediately using the current elected rooms; the scheduled slot won't double-fire |
| **"Skip this run"** | Skips this run only — other scheduled runs today still happen |
| **"Pause all day"** | Pauses all scheduled runs until midnight; stops the robot if it's already running |

If you don't respond, the vacuum starts automatically when the schedule fires.

After each run, your AI:
- Analyzes the cleaning map (if a map camera is labeled `autovac`)
- Updates last-cleaned dates for the rooms the robot actually cleaned. A run that ends in a vacuum error credits no room, and for a run AutoVac didn't start, a room the robot only passed through isn't credited (it must stay at least 90 seconds, `transit_dwell_seconds`)
- Checks wear sensors against thresholds
- Refreshes the home context summary

To pause scheduling for a day (guests, baby sleeping, etc.):

> "Pause the vacuum today"

To send the robot to a specific room right now:

> "Send the vacuum to clean the kitchen"

AutoVac only sends the robot into a room Room Manager reads as vacant. A room someone is in is refused unless your AI passes `force=true`, or you flag a room that is always in use with `mode=configure room=<slug> config={"allow_occupied":true}`.

---

## Troubleshooting

**"No vacuum entity found"**
The `autovac` label isn't assigned to your vacuum entity, or the entity isn't visible to HA. Go back to Step 1.

**"No rooms configured"**
You haven't added any rooms yet. Go back to Step 3.

**"Consumables not provisioned"**
Run Step 4. Until you do, consumable alerts won't fire.

**Setup passes but status shows wrong vacuum**
If you have more than one vacuum, make sure only the right one has the `autovac` label.

**Room slugs not matching**
Use `mode=configure room=<slug> config={"area_id": "<your_ha_area>"}` to tell AutoVac which HA area that room corresponds to.

**Briefing never arrives**
Confirm `briefing_push` is on (it is off on a fresh setup), then confirm Postman is seeded and your push target resolves: `zen_dojotools_postman mode=resolve target=person.yourname urgency=4 channel_hint=push`. Expected: `would_dispatch: true`.

---

## Related

- [AutoVac First Setup](autovac_first_setup.md) — full commissioning guide with Postman policies, Grocy, and controller wiring
- [AutoVac Reference](../components/autovac.md) — complete mode and field reference
- [First Alert](first_alert.md) — if you haven't set up notifications yet, consumable alerts won't reach you
