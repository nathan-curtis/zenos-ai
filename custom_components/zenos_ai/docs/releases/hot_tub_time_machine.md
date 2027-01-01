# Release Notes — 2027.1.0 'Hot Tub Time Machine'

**Status:** Beta 1
**Branch:** `feat/2027.1.0`
**Base:** 2026.12.1 'Home Alone'. Coming from 2026.12.0? Read the [2026.12.1 patch notes](home_alone.md#2026121--patch) too.

---

## Summary

Great Scott. Wrong franchise. Right problem.

Spinal Tap established the boundaries of an agent's authority. Home Alone explored what it could responsibly do on its own. Hot Tub Time Machine asks whether the house can understand where it is in an ongoing activity, remember how it got there, and anticipate what comes next.

Apparently, building an intelligent house eventually requires messing with the space-time continuum.

All for a simple reason. Let the things that do the work get on with it, so the rest of us can have a party.

### It started in the tub.

Stubborn chemistry, a perfectly sensible-looking reading, and no good answer to the questions that actually mattered: when was that sampled, and what has happened since?

What followed was a rather disproportionate amount of engineering for a soak in the hot tub.

The spa now knows when it last sampled, what it was doing at the time, and whether a fresh reading has arrived since you treated the water. After three days at a consistent salt output, it can tell you whether chlorine is holding, rising or falling.

Somewhere between adjusting the alkalinity and waiting for the chlorine, we accidentally gave the house a better understanding of time.

### What year is it, anyway?

Before a house can make a sensible decision, it needs to know whether the information it has belongs to the present or is a souvenir from the past.

A quiet spa controller gives no dose. A person's position that has stopped updating is no longer trusted. An expired grant no longer appears as held. A failed save admits that it failed.

Yesterday's truth comes with an expiration date.

### Previously, on ZenOS...

The past is now somewhere the house can actually visit. A timeline tells it what changed. A cook's temperature curve survives the removal of the probe. AutoVac and the Oracle leave behind identifiable runs that can be revisited and examined.

The house is developing a sense of its own history, and the ability to consult that history when it needs to understand the present.

No questionable energy drinks required.

### Greetings from the future.

Time works in the other direction, too.

Dinner can be planned backward from when it needs to reach the table. A bedroom can prepare for a future wake-up. Forecasts can be evaluated against what eventually happens, and expiring certificates can prompt warnings while there is still time to do something about them.

The house is also beginning to keep score. Through Meditation, a summarizer can make a short forecast and be scored once the window closes. The future eventually becomes history, giving the house a chance to see how well it understood the present.

Some of these journeys into the future are still awaiting their first live validation. Temporal mechanics is a notoriously unforgiving branch of quality assurance.

### Mind the butterfly effect.

Anyone who has seen the film knows that a seemingly insignificant decision in the past can have spectacularly inconvenient consequences in the present.

Naturally, we supplied our own example.

Careful security hardening managed to lock the cabinet repair tool behind the very cabinet it was supposed to repair.

Administrative tools now stay plain, with security gates placed on the resources the agent actually touches. Recovery should remain possible when the thing being recovered is broken.

So naturally, we had to travel back to the previous release and fix it there too. That's 2026.12.1.

### Please don't erase anyone from existence.

Finding a person requires their consent. Disarming the house and reading its logs have their own certificates. Closing up at night remains opt-in, and when guests are present, private household notices stay out of the conversation.

A better understanding of time does nothing to diminish the importance of permission, privacy or human agency.

The rules established in Spinal Tap and Home Alone still apply, regardless of which year we find ourselves in.

### The space-time continuum.

The larger ambition of this release is continuity.

An ongoing piece of work should have an identity, a reason for existing, a history and a future. The house should be able to follow it across conversations, decisions, observations and interruptions.

A spa treatment continues after you put the chemicals away. A cooking session has a life beyond the thermometer. A Service Desk ticket carries the context of the problem through to its resolution.

The Service Desk is getting a formal understanding of work itself. Tickets carry typed context, follow an auditable lifecycle and have a place for the evidence of how a problem was resolved. Work can outlive the conversation that started it.

The house is learning to recognize these as persistent activities unfolding over time.

That is the real Time Machine.

### And the machines.

It would have been irresponsible to ship something called a Time Machine without any machines.

Ours wash, dry and do the dishes. None of them travel through time. What they can do now is tell the house when they started, when they actually finished (not merely stopped for a nice long think), that there's a load waiting, and what it cost in detergent.

No flux capacitor required. A power sensor and a threshold helper will do.

Look closely, though, and that's a work order. Something ran, it used something up, and somebody owes it a follow-up. The spa, the pantry, the print shop and the Service Desk are learning to keep the same kind of books. Without anyone having to say it at the dinner table, the house is growing an ERP, and the next machine can plug into it.

### One question, more than one timeline.

Say hello to the federated hybrid index.

Index has always known your house: entities, areas, labels and how they connect. Add the optional OpenSearch
provider and it can also take plain words, search wiki pages, and, if your server has an embedding model, rank
by meaning as well as by spelling. That's the hybrid.

The federated part: your server can offer collections of its own, such as your documents or your tickets, and an
admin decides which ones to mount. A mounted collection can answer for its system first, with the system's own
search as the backup where there is one. Each source stays where it lives, and what she knows no longer has to
live on the box she runs on. See
[OpenSearch](../plugins/opensearch.md) and [mounting a corpus](../plugins/opensearch_corpus_security.md#mounting-a-corpus).

### The house got a face.

Display now ships with an actual dashboard: a prototype, on your wall or in a browser.

Yes, we know it can look better. We'll get to that.

It's plain Home Assistant cards, with [UIX](../scripts/zen_dojotools_display_readme.md#theme-it) for the
styling. Why bother with UIX? Because, oh hai, look: you can
[theme it](../scripts/zen_dojotools_display_readme.md#theme-it). 😎

### Traveling light.

Time machines apparently have a luggage allowance, so our tool descriptions went on a rather aggressive diet.

Shared conventions live in Cortex, detailed instructions are there when asked for, long lists are read in pages, and the household overview is about a seventh of its old size. The house can spend more of its attention on the work at hand, with the detail still there when it needs it.

### Meanwhile, back at the lodge...

We also picked up a House Phone, gained Z-Wave mesh repair and added lighting snapshots.

Apparently nobody packed light for this trip.

Hot Tub Time Machine remains a work in progress. Some capabilities described here are implemented but awaiting live operational validation, and the notes below say which.

The goal was never a smarter house. It was a free evening.

*The water is warm. The timeline is mostly intact. Please enjoy your stay.*

---

## Added

### Setup and tools

- **Turn tools on in batches.** `zen_dojotools_systemtools mode=tool_setup` lists, exposes and unexposes ZenOS tools. Exposing needs `zenos.registry.lifecycle_control` level 2. Index says whether a tool is exposed and set up.
- **Friendlier setup.** Flynn keeps you up to date at every step, with time estimates. His notices say in plain words what is happening and what you need to do, and a new install gets a step card. A new install also starts with only its first tools turned on; more come in batches. See [What to Expose](../getting_started/entity_exposure.md).
- **Fewer things to set.** With one conversation agent, Flynn picks it, along with a data AI Task and the only decision evaluator.
- **The summarizer switches are yours.** The assistant cannot turn them, the decision switch or automatic Cortex upgrades on or off without `zenos.system.pipeline_switch` at level 4, which no bundle grants.
- **Setup offers your summaries.** For each thing you opt in to, your AI offers the tools and the summary together. Every summary except system health starts off.
- **A reminder about your AI's instructions.** Flynn asks you to paste the ZenOS prompt into your conversation agent and label it `zenos_conversation_agent`; the label clears the notice. Existing installs see it once too, until the label is added.
- **One way to connect your services.** Each takes the same `inspect`, `set` and `reset` setup call, now including Portainer from the IT console. See [Connecting services](../plugins/connecting_services.md).
- **`resolve` says whether a tool can be used, and why not**, including which of its certs you hold. ToolMap is now a lens with filters and paging. See [Manifest](../scripts/zen_dojotools_manifest_readme.md).

### Summaries

- **The summarizer can check its own forecasts.** Off by default. A listed component makes a short forecast and is scored once the window closes, from recorded History where a claim can be checked. It can also forecast the whole home after SuperSummary. The newest scoring has had little live use. See [Summarizers](../scripts/zen_dojotools_summarizers_readme.md).

### History and run receipts

- **A timeline of what changed**, across a selection or for what another tool declares (`subject=`). Inspect and Room Manager can attach it with `+timeline`; both are off unless asked. See [History](../scripts/zen_dojotools_history_readme.md).
- **A default timeline.** With nothing named, `timeline` gives a compact view: motion as one row per room, a busy entity as one row per burst, and where consenting people moved. `view=events` gives every change. Label an entity `timeline_ignore` to leave it out.
- **History answers more of the question.** With Spook 6.2, `history` adds how long and how often, and `read` adds high, low, average, usage and the change from the same hours yesterday. See [History](../scripts/zen_dojotools_history_readme.md#summaries-from-spook).
- **The timeline can name what it read and left out** (`list_coverage=true`).
- **AutoVac and Oracle runs can be looked up by run ID.** MCP clients need a reconnect to see the field. See [AutoVac](../components/autovac.md) and [Oracle](../scripts/zen_dojotools_oracle_readme.md).

### Weather

- **Severe weather alerts.** Label an official alert sensor `zen_severe_weather`. A tornado warning breaks through quiet hours and is announced. The higher tiers, the announcement and a phone push are not yet tested, so do not make it your only warning. See [Weather](../scripts/zen_dojotools_weather_readme.md#weather-watches).
- **A forecast watch.** When rain, snow or thunder starts to be forecast, the weather summary is refreshed; snow or thunder also alerts. Needs Spook 6.2. No trigger has fired live yet.
- **A forecast can find a dry window**, the first stretch that stays dry. Needs Spook 6.2.

### Decisions

- **More tools can answer a question before a model is asked to summarize.** Advice-only Oracle decisions for [Climate](../scripts/zen_dojotools_climate_readme.md#decisions-kf65), [Camera](../scripts/zen_dojotools_camera_readme.md#decisions-kf65), [Security Manager](../components/security_manager.md#decisions-kf65), [Print Shop](../scripts/zen_dojotools_print_readme.md#decisions-kf65) and [SystemTools](../components/systemtools.md#decisions-kf65). Each needs its own component cert. Live model judgments on the newest ones have not been run.

### Activities and planning

- **Pause a component** until a date or until something changes; it turns itself back on. See [Scribe](../scripts/zen_dojotools_scribe_readme.md#pause-a-component).
- **A finished machine waits to be unloaded.** Any machine with an on/off or status entity: `mode=machine_setup` makes the flag and labels, and the flag sets itself. Needs Spook 6.2. No real cycle seen yet. See [Plant](../components/plant_manager.md#machine-watcher).
- **Machine supplies.** Inventory records how much one cycle uses and takes it from stock when the load finishes, and a checkup lists what is wrong with each machine's supplies. See [Inventory](../plugins/grocy.md#machine-supplies).
- **See everything that is paused or off** with Scribe `mode=list_paused`.
- **The spa says when it last sampled.** Status and chemistry show the last chemistry sample and the next expected one, history adds a 24 hour timeline beside salt output, boost, jets and cover, and after a treatment it says whether a sample has landed since. The timeline shows what the spa was doing beside each sample, and after three days at one salt output says whether chlorine is holding, rising or falling. Needs Home Assistant 2026.12. See [SpaMaster](../components/spamaster.md).
- **Cooking probes and sessions.** Read a probe, set its target, follow a cook against a recipe's stages, and get spoken alerts with satellite timers. A session can carry a serve time and timed dishes, and keeps history only if you ask. Combustion probes are proven; MEATER is untested on real hardware. Alerts need Home Assistant 2026.12. Each dish is timed back from the serve time on its own steps; dishes are not fitted around an oven or burners. A session's temperature history can still be read after the probe disconnects, and can include an appliance you name; sessions started on an earlier build list the probe under `no_sensor`. Per-dish timing and history after a probe disconnects have not been tried live with a real probe.
- **Timers:** dismiss a ringing satellite timer, copy or move one between lists, and set a preferred household list.
- **A bedroom can wake you with its own light.** The room is armed by an alarm on a device in it; a phone alarm counts only if a wake light setting is turned on. No live wake has run yet. See [Room Manager](../components/room_manager.md).

### Service Desk (Radar)

- **A work model.** Typed ticket fields, a validator (`work_check`), a single writer for the lifecycle (`work_move`) and an audit (`work_audit`), with the fields deployed by `radar_setup action=schema`. Bulk tagging, paged article reads, honest search totals, one canonical release tag and custom field management come with it. The new certs `zenos.service.work_review`, `work_accept` and `work_approve` are declared and in no bundle. Missing sign-off does not block a close: missing acceptance, evidence, resolution, reason or implementer, and the same agent implementing and accepting, are recorded as notes. See [Service Desk](../plugins/zammad.md).

### Communications and media

- **House Phone**, a new tool. It finds the house phone, reports its state, calls approved people, answers, speaks and can hold a voice conversation. It does nothing until you set up a line, and inbound is off by default. Needs the SIP integration. A desk extension call is proven; outside-line calls and answering are not yet. See [House Phone](../scripts/zen_dojotools_telephony_readme.md).
- **A person's room:** Media Manager takes `room=person.<name>`. A person with a presence sensor is placed by it. See [Media Manager](../components/media_manager.md).
- **Media Manager** `ump_check` checks a room's Universal Media Player.
- **Screens work like speakers.** Display can cast to several rooms or screens, or follow the person home; alerts that find no screen go to the phone. Label a fallback screen `zen_display_default`. The announcement and display labels are guarded: you tag them as usual, and the agent needs your approval to change one. See [which screen](../scripts/zen_dojotools_display_readme.md#which-screen-modeshow).
- **A Display dashboard.** One address, `/zenos-ai-display/panel`, for wall screens and browsers. With nothing to show it stands by with counts, not names: weather, home mode, who is home, active rooms, locks and alerts. A question sent to a screen can be answered there with a tap. Approvals are answered on your phone only, because anyone in the room can tap a screen. You add it once in `configuration.yaml`. See [set up the dashboard](../scripts/zen_dojotools_display_readme.md#set-up-the-dashboard-once).

### Rooms, lighting and infrastructure

- **Z-Wave mesh management.** Rebuild a device's routes, ask it to be interviewed again, or rebuild a whole network. Needs Spook 6.0.0 or later. A device is level 2 of `zenos.infra.zwave_control`, a whole network level 3. Infra offers the same by device name. See [Ectoplasm](../scripts/zen_dojotools_ectoplasm_readme.md#z-wave-mesh-management-v690-requires-spook-600) and [Infra](../components/infra.md#mesh-management-modes).
- **Lighting snapshots.** The house can record how lights look and put them back, under the new cert `zenos.lighting.scene_snapshot_control`. Needs Spook 6.0.0 or later. See [Ectoplasm](../scripts/zen_dojotools_ectoplasm_readme.md#lighting-snapshots-v6100-requires-spook-600).
- **A nightlight ends cleanly.** When the nightlight timer ends, ZenLux turns off the lights the nightlight set, even a light in another room. A room can use a lighting snapshot as its nightlight instead of a hand-saved scene. See [ZenLux](../components/zenlux.md) and [the nightlight](../components/room_manager_v3_reflex.md#wiring-reflex-scenes).
- **Room Manager sets up a room's timers on request.** `timer_commission` reports what a room lacks and creates the one timer you name. See [Timer commissioning](../components/room_manager.md#timer-commissioning).

### Search

- **Optional OpenSearch provider.** Index accepts optional `text` and adds matching records. Upload is off until you add the writer secret `opensearch_sync_authorization`; then it runs at midnight, after registry changes, or on `sync_now`. It sends names, ids, types, maker, model and label descriptions, never states or locations, and leaves out people and trackers without location consent. Results are ranked and paged, can include wiki pages, and can also rank by meaning when your server has an embedding model. A limited answer says it was redacted. See [OpenSearch](../plugins/opensearch.md#live-sync).
- **Search your own collections.** With OpenSearch, the assistant can offer collections your server publishes, and an admin approves each mount. A collection that indexes one of your systems, such as your documents or tickets, can answer that search first, with the system's own search as the backup where it has one (Paperless, Radar, Firefly and the CRM today). You can turn the order round. The fallback itself has not been tested yet. See [mounting a corpus](../plugins/opensearch_corpus_security.md#mounting-a-corpus). A collection can also require a certificate, and then returns nothing without it or in guest mode.
- **Index names the decisions a tool offers**, so they can be found without knowing the host. See [Index](../scripts/zen_dojotools_index_readme.md#tool-decisions).

### Household

- **SpaMaster consumables** can list, without writing, the rows that need fixing (`action=reconcile`), and `add_to_shopping` says what it added.
- **Inventory:** mark an asset in or out of service, link vendors, and set up a durable asset in one call.
- **Inventory:** correct a stock entry's amount and location, with a preview and a stale-data guard.
- **Inventory:** turn a parts list into a recipe with `recipes_from_bom`.
- **To Do:** move an item up or down within its list. Needs Spook. See [ToDo](../scripts/zen_dojotools_todo_readme.md).
- **Finance:** a guarded transaction delete.
- **Filament spools, with Spoolman (optional).** Print Shop can add spools from their labels, record what is used and left, and find loaded trays with no spool on file. It can also take a print's grams off the right spools and set a tray to match, though confirming a print's charge, setting a tray and the RFID fill have not been run live. On a printer Home Assistant can only read, it gives you the values to enter instead. See [Spoolman](../plugins/spoolman.md).
- **Printed parts go into Inventory.** A finished plate becomes one item on the printer's Print Bed, with material, weight and the cover picture, and waits for you to keep or recycle it. `printer_setup` builds the printer's locations and parts. Off by default, and the automatic steps need your own job-end automation. See [Print Shop](../scripts/zen_dojotools_print_readme.md#printed-parts).
- **Shopping rows can be edited in place**, and a batch of rows can be given departments after a preview. See [Mealie](../plugins/mealie.md#shopping-lists).
- **Print Shop** says whether filament tracking is ready, and reads the eufyMake E1 UV printer.
- **Shelf-life profiles.** Give a kind of food one rule for how long it keeps, and every way of buying it gets the right date. The tool sets itself up. See [Inventory](../plugins/grocy.md).
- **Stock dates say where they came from** (verified, recorded, estimated, default or unknown). A waste run throws out an unverified date only when you also list it in `verified_ids`.

---

## Changed

### Security and privacy

- **Every Finance read needs `zenos.finance.read`,** not only the background summary, and guest mode closes all of them. `health` stays open. See [Finance](../plugins/finance.md).
- **Allow your containers again after upgrading.** The agent may control a container only when its certificate names it. The old `controllable_containers` list is no longer read, so nothing is controllable until you approve it. Run `zen_dojotools_infra mode=configure` with `input_json` `{"action": "containers"}` to see every container your Portainer key can see, then allow the ones you want by exact name; you approve each request. Allowing gives start and restart, and stop or remove asks every time and needs level 3 of `zenos.infra.container_control`. See [Portainer](../plugins/connecting_services.md#portainer).
- **Connecting a service needs `zenos.system.home_config_write`**, on every setup path, and you approve a new address. Library `stacks_configure` and the service desk `configure` used other certificates before.
- **CabinetAdmin has no certificate or approval gates.** It is the repair tool; do not expose it to an agent. Its own flags (`hammer_ok`, `confirm`, `confirm_action`) stay.

  > ⚠️ **Destructive:** `mode: reset` with no `target_cabinet` wipes **every Ring-0 cabinet**. Take a backup first, and name the target unless you mean all of them.

- **Guest mode keeps household notices out of replies and the prompt.** Critical alerts still show. Calendar, mail, contacts and tasks are not hidden yet, so this is not full guest privacy.
- **Where a person is takes consent.** A pathfind from or to a person needs them at home and sharing their location. A person with a presence sensor is placed by it; anyone else by positioning that has reported in the last 2 minutes. See [Room Manager](../components/room_manager.md).
- **Disarm has its own cert.** `zenos.actuation.security_control` no longer disarms. See [Security Manager](../components/security_manager.md).
- **Unattended garage and gate closes are held** when someone just got home, the room by the door is in use or not reporting, who is home is unknown, or the last close failed. Every close is read back.
- **Reading the Home Assistant log needs `zenos.system.log_read`.**
- **Reading mail and Teams chats needs its own cert**, `zenos.comms.mail_read` or `zenos.comms.teams_read`.
- **Lock reads need `zenos.security.read`.** Without it you get lock names only.
- **A cert grant must hold the interactive stage** to authorize a person-started call.
- **Cert stage `e` can also be written `a`, `act` or `emit`.** Grants and declarations are still stored as `e`.
- **Certificates warn before they expire**, at 30, 7 and 1 days, and an expired grant no longer shows as held. Nothing renews itself. No real warning has been raised yet.
- **Cert lists answer a page of 20.** A script that needs them all passes `full: true`.
- **Unpublished wiki pages are shown only to someone who may edit the wiki.** Others see published pages and a count of the rest. FileCabinet can also `publish` and `unpublish` a page or a whole path. See [Wiki.js](../plugins/wiki_js.md#published-and-unpublished-pages).

### Agent runtime and tools

- **Tool and field descriptions are much shorter.** Tools are at most 512 characters and carry no version numbers, fields at most 150; the detail is in `mode=help`. Agent tool choice with the shorter text has had little use so far.
- **Cortex 51** is Cortex 50 plus shared tool conventions.
- **A summary asked while another runs answers `queued`** to an agent, and tool help no longer waits behind summaries.
- **Summary components are off until you turn them on.** A newly added component starts disabled; turn it on with Scribe (`mode=enable`). Components you already have keep their on or off setting. One that has nothing set up answers `not_configured` and no model is called.
- **The summary time limit now times one model call.** On 2026.12.1, `run_timeout_seconds` and `super_run_timeout_seconds` limit the whole run. Here they limit one model call, treated as hung after **twice** the setting, so a value you raised now allows twice as long. See [SystemTools](../components/systemtools.md#pipeline_tuning).
- **Cabinets hold more.** The cap is 196,608 bytes, with a soft warning at 163,840.
- **Long lists are paged.** Library browse, find and search answer 100 at a time, and so do the battery, unit audit and area volatile reads (250 at most). Inventory `chores_list` and large `ticket_search` pages answer short rows. A caller that relied on getting everything must page.
- **Index refuses a command it does not understand**: an unknown `index_command` key or a negative limit.
- **AdminTools is one file per script.** The combined `dojotools_admintools.yaml` is gone; scripts, entity ids and modes are unchanged.

### Rooms, lighting and media

- **A labeled room sensor works without wiring.** An entity with a room label and a sensing label (motion, occupied, hold and so on) updates the room on every change, including when it clears.
- **A new room timer goes on the room's timer list.** The assistant is told not to create a timer entity for it.
- **Rooms pick their scene once, with one rule.** The dispatch, ZenLux and Room Manager's `reflex_wire` all use it, so the scene that fires is the scene the readout shows. The nightlight is one scene per room, and its timer runs as long as the room's occupied timer. One setting now moves the occupied, engaged and nightlight timers together. See [the REFLEX doc](../components/room_manager_v3_reflex.md#wiring-reflex-scenes).
- **`home_overview` is compact by default.** About a seventh of the size. Pass `extended=true` for the full answer. `summary` is unchanged. See [Room Manager](../components/room_manager.md).
- **`now_playing` with no room** lists what is playing across the whole home.
- **An announcement speaks on one station**, not every speaker in turn: the one you name, else the one person home, else your default. Urgency 9 and up still goes everywhere. See [Announcements](../scripts/zen_dojotools_postman_readme.md#announce).
- **Media Manager asks which player listens.** A listen request that lands on an announce-only player is refused `listen_not_commissioned`; label the player that should play music `listen`. `discover` and `resolve_debug` now share one read of the room. See [Media Manager](../components/media_manager.md#role-diagnostics).
- **The Universal Media Player spec is 1.3.0, with a build-and-verify guide.** It adds the rules learned commissioning four rooms: configure a `source_list` attribute (not only the command), list only entities that can do the action in `turn_on` and `turn_off`, keep the fallback child reachable, and a ten-step build, a troubleshooting table and the known gaps. An audio-only room defines no power commands. See the [spec](../components/zen_mm_universal_spec.md#build-and-verify-a-ump-step-by-step).

### Service Desk

- **Service Desk answers are stricter.** `ticket_search` `total_count` is the real total or null, not the page size. `triage_set` writes `radar_release_2027_1_0` for `release_train=2027.1`, reports `partial` or `error` when a write is not verified, and refuses a legacy value on a ticket that holds the typed field.

### Household, spa and infrastructure

- **The spa distrusts a quiet controller** and gives no dose estimate from its readings.
- **Z-Wave tickets** are filed for dead nodes only, by an hourly automation that is off unless you turn it on. See [Infra](../components/infra.md).
- **Plant converts electrical values from each sensor's stated unit** and ranks breaker circuits only. Label circuits and meters as the [Emporia](../plugins/emporia_vue_codex.md) and [SPAN](../plugins/span_panel_codex.md) guides say.
- **Plant's managed chores are claimed by explicit link.** Run `userfields_deploy` once for the chore `ha_labels` field.
- **Camera snapshots older than 7 days are deleted** at midnight.
- **Print Shop checks the printer you name.** A `printer_entity` that is not a usable printer is refused with a reason, never swapped for the default printer. See [Print Shop](../scripts/zen_dojotools_print_readme.md#target-guard).

---

## Fixed

### Setup, cabinets and certificates

- **Index and Inspect recognize your cabinets.** They looked for a signature that a normal build never writes, so the cabinet's ID, name and flags were left out. Expect longer results when you expand cabinets.
- **Inspect finds a drawer whatever its letter case.** A mixed-case name answered "Drawer not found."
- **A new install no longer logs errors for integrations it has not set up**, such as Twenty, and the cert index is no longer refused at startup.
- **The FileCabinet tool icon** was not a Material Design icon and raised an unknown-icon repair.

### Summaries and agent runtime

- **A slow or busy summary pipeline is no longer reset.** The watchdog times the model call that is running, not the queue behind it.
- **The household summary is sent less.** Bookkeeping fields and empty values are left out of what the model reads.
- **An unchanged forecast no longer makes the weather summary refresh.**
- **The summary backlog warning** says how many summaries are running and waiting.
- **Tool directory summaries are no longer cut off.**
- **A missing or disabled optional tool is skipped or refused cleanly**, instead of ending the run.
- **Summary run records** no longer take up space in the Kata cabinet.
- **A camera `look` with no usable model answer says so** instead of failing, and leaves the last description alone. See [Camera](../scripts/zen_dojotools_camera_readme.md).

### Rooms, lighting and media

- **A sleeping room stays asleep.** The night-to-wake window used to end sleep while a sleep sensor still read on, and motion could cancel the asleep timer with the bed occupied. Now only a sleep sensor reading off ends sleep, and motion goes to the nightlight.
- **The TV sleep timer no longer aborts** when one of its power-off targets cannot turn off. It logs that one and carries on. Its length is the room's `tv_sleep_minutes`, else the timer's own length, else 20 minutes.
- **A room timer's countdown is right.** Timers in `get +timers` and `home_overview` read `finishes_at`; Home Assistant leaves `remaining` at the full length while a timer runs.
- **A child room releasing no longer holds a dispatcher slot for 9 seconds.**
- **Music search works again.** It crashed on any result with no favorite value.
- **A refused play says so** instead of answering `ok`.
- **Album, artist and playlist lookups return data.** An artist now returns its albums and a few tracks; a podcast answers not available.
- **Clearing the upcoming tracks from the music queue works.** It never ran, and answered that it had. It now reports what is left in the queue.
- **`lights` toggle takes only lights and switches.** It used to switch any entity it was given.

### Service Desk

- **Service Desk tickets with very long note threads open again.**
- **An outdated legacy tag can be removed** from a Service Desk ticket when it disagrees with the typed field.

### Household, spa and infrastructure

- **A paused summary is no longer reported as stopped.** The health report said a component you had turned off had stopped running.
- **One very long log line no longer fills the log viewer's reply.** It is cut, and you can page the rest.
- **No more Grocy errors in the log on a house without Grocy.** A default install is now quiet; an HTTPS-only install, or one not on port 8123, still logs the error.
- **Deleting a location safely now deletes it.** `locations_delete_safe` never deleted anything and always said it had.
- **Large houses and catalogs:** Inventory's by-area location lookup and Plant's managed view no longer overflow.
- **Promoting shopping notes matches food names whatever the capitals**, and says `partial` when rows are left. Bulk resolve takes a list, and a failed item no longer answers success.
- **`provision_bom` no longer answers `partial`** when no part had a unit error.
- **A future guest stay with a UTC offset is reserved**, not active. A stay with no checkout no longer breaks the stay lists and checks.
- **Paperless says more when it holds back:** how to ask for redacted text, and when a correspondent is hidden from Home Assistant or gone. The document lens fills its `stack` block.
- **A tool whose add-on is off says so.** Room Manager `get` no longer fails without Inventory, and consumables and Library searches name what is missing instead of failing or answering an empty success.
- **Compound Index commands with a true or false filter work**, and an empty result stays empty.
- **A `filter_json` on its own searches with it.** It answered with the label roots instead.
- **Library wiki `get`, `find`, `list` and `by_anchor` receive their arguments.**
- **Wiki `set_published` with `is_published: false` unpublishes.** It toggled instead.
- **`ticket_search` applies states together with a query**, and long ticket lists page instead of failing.
- **Taskmaster `catch_up` goes on past an item that will not move.** Recurring Microsoft 365 items still advance one day a run.
- **Whole-house announcements lower playing speakers.**
- **The Library reads every catalog item**, not only the first 500.
- **Alert Manager checks every labeled entity**, not only the first 25. It may report alerts it was missing.
- **Rolodex saves phone numbers again.**
- **Chores report due again.**
- **Product merges work.** Grocy was refusing the empty request. A source that still holds stock is now refused.
- **Due-soon and expired stock lists fill in**, counted by entry with locations. They were likely always empty.
- **Intake skips stock already at the intake location.**
- **CRM tasks** are completed and listed on the right list.
- **Hot tub chores no longer repeat** when a reading moves, and sensor pH and chlorine are rounded to two places.
- **SpaMaster consumables** no longer reorders a maintenance action, or a stock it cannot read or compare.
- **Z-Wave tickets can close on recovery**, and expired Display sessions are reported cleared only when the write worked.

---

## Deprecated

- **`input_text.grocy_url`, `mealie_url`, `firefly_url` and `twenty_url`** are removed in 2027.2. Connect services with `integration_configure` instead (see [Connecting a service](../plugins/connecting_services.md)). A few minutes after a start ZenOS stores a working helper address for you and writes a warning to the log, not to your dashboard.

---

## Read this before upgrading

### Breaking and behavior changes

- **`child_rooms` takes full entity ids** (`sensor.powder_room_state`). A bare name now fails the template config at load and disables that one room sensor, and `ha_config_check` still passes. Read the log after a template reload; `home_overview` lists bad entries under `roomstate_wiring.child_rooms_invalid`.
- **Breaking: the spa monitoring sensor keys are renamed.** `monitor_sensor` answers `remaining_hours`, `remaining_days` and `warn_remaining_hours` in place of `hours`, `days` and `warn_hours`, the raw reading is `monitor_remaining_hours`, and the household fact is `iq_monitor_sensor_remaining_hours`. Update any automation of yours that reads the old names.
- **Long lists are paged.** A caller that relied on getting everything must page.
- **Grant what moved, and what you use.** Disarm needs `zenos.actuation.security_disarm`, and log reads need `zenos.system.log_read`; neither is in a bundle. Add `zenos.comms.mail_read`, `zenos.comms.teams_read` and `zenos.security.read` for lock reads if you want them. None of this happens by itself.
- **Night close is now opt-in.** With `cover_night_close_enabled` off, turning to Night closes nothing.
- **Grant `zenos.finance.read` to the agent that handles money,** with stages `is`: `persona_editor mode=cert_req_grant cert_component=zenos.finance.read cert_stages=is`. Without it that agent is refused, and without stage `s` the background finance summary stops.
- **Allow your containers again.** The old `controllable_containers` list is no longer read, so the agent can control none until you approve them. See [Connecting a service](../plugins/connecting_services.md#portainer).
- **Connecting or changing a service address needs `zenos.system.home_config_write`** for an agent, and you approve a new address.
- **Reading a Paperless document's text now needs `zenos.library.read`.** `include_content: true` had no check before. It also needs any certificate the mounted Paperless search declares, and is refused in guest mode. An agent without the cert loses text reads until you grant it. This gates the full text only: search results can still carry matching snippets.
- **`provision_bom` needs `best_before_days`** on every part, or once at the top of the parts list: the days it keeps, or `-1` for never. Without it nothing is written. Spa chemicals default to 730 days.

### Files and configuration

- **Remove `packages/zenos_ai/dojotools/dojotools_admintools.yaml`.** Six `dojotools_admintools_<tool>.yaml` files replace it. Leaving it beside them defines every script twice. Check that your way of updating actually deletes it.
- **The documentation folder moved** from `zenos_ai/` to `custom_components/zenos_ai/`. Delete the old `/config/zenos_ai`. `packages/` and `custom_templates/` stay where they are. It is not an integration yet, so there is nothing to add in Home Assistant.
- **For screens, copy `lovelace/zenos-display.yaml` to `/config/lovelace/`** and [add the dashboard](../scripts/zen_dojotools_display_readme.md#set-up-the-dashboard-once). The new `zen_display_*.jinja` templates it imports come with `custom_templates/`. The files under `lovelace/zenos/` are an optional UIX Foundry.
- **Spools are a new optional plugin.** Copy `packages/zenos_ai/plugins/spoolman/` (two files) if you run Spoolman, and restart.

### Restart and initialize

In this order:

1. **Restart Home Assistant once.** Reloads are not enough: Supervisor calls and the product picture upload use `shell_command`, which only loads at startup, and the snapshot cleanup, the new cabinet cap, the new summarizer script and `input_boolean.zen_meditate` need it too. This clears the "Deprecated use of the Supervisor API token" warning. Do not reload the scheduler without the new script.
2. **Create the labels `timeline_ignore` and `zen_exposed`.**
3. **Run Manifest `mode=cert_audit` once.** It saves the default timeline hints and builds the list `component_certs` reads.
4. **Load Cortex.** It loads itself on a reload if `input_boolean.zen_cortex_auto_upgrade` is on. Otherwise run the Prompt Loader with `mode=load`.

For any later reload, go templates, template entities, automations, then scripts. The shared scene and timer rules, the Media Manager read and the Radar rules are Jinja macro files, so templates come first. Reloading template entities re-renders every room-state sensor in the house.

### If you use these

- **Spook 6.2** is needed for the forecast watch, dry windows, the History summaries and the machine watcher. Without it, Home Assistant disables the automations that use its triggers: Forecast Watch (logging `Invalid trigger 'spook.rain_expected'`) and Plant Machine Watch. The health report now spots that log line and says to update Spook.
- **For severe weather alerts**, create the label `zen_severe_weather` and put it on an official alert sensor.
- **Spook 6.0.0 or later** is needed for Z-Wave mesh management and lighting snapshots. On older Spook each answers `spook_version_required`. Without it, make the nightlight scene in the Home Assistant UI and tag it `scene_nightlight` plus the room.
- **Certs:** `zenos.infra.zwave_control` is now max level 3, and `zenos.lighting.scene_snapshot_control` is new (max level 2). See the [certification manual](../getting_started/security_certification_manual.md).
- **Service Desk:** run `radar_setup action=schema dry_run=true`, then without `dry_run`, on a new install to deploy the typed fields. A saved view or automation in Zammad that filters on a legacy release tag is not readable from the API; check them there.
- **Announcements:** to choose the default speaker, label one satellite `zen_announce_default`. Label one `zen_announce_never` to keep it silent.
- **Close old hot tub chores.** Chores made under a title that carried a reading stay open until you close them.
