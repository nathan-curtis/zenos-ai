# Release Notes — 2026.12.0 'Home Alone'

**Status:** Released 2026-12-19
**Branch:** `feat/2026.12.0`
**Base:** 2026.11.2 (patch on 2026.11.0 'This Is Spinal Tap')

---

## Summary

Spinal Tap put locks on the cabinets and a pass in every agent's hand. It was the unglamorous release: certs, stages, who may read what. Home Alone is where that pays off. For the first time, the house does useful things while nobody's home, and every one of them runs on grants you approved, through gates you can read.

**The house looks after itself.** Security Manager grows from a panel reader into the house's security. It tells you whether the house is ready to arm and what's in the way, lists every opening it reads, keeps a record of what it did on its own, and locks the doors before it arms. Once you turn them on, it also lights the house at dusk, lights the way in when you get home after dark, watches the garage doors, steps the alarm aside for the vacuum, and tells you when the range is on with nobody home. Climate learns which rooms each air handler serves and offers to pause the HVAC when a window's left open. A new Weather tool gives every other tool the forecast, and Autovac learns to advise on which room is worth cleaning, and when.

**A home has to be quick.** It's Home Alone, so the house can't dawdle when nobody's there to wait for it. Room Manager does less work and does it sooner. A room's summary no longer gathers what only the home overview reports, so it comes back much faster. Occupancy questions your sensors already answer are answered from the sensors, with no model involved. Lights come on the moment you open a door instead of after a short wait, with a two-second lockout so a burst of requests can't pile up. Room timers expire on their own labels, not on Home Assistant's event for every timer in the house. And a room that stays occupied through a change of time of day switches to the new lighting by itself.

**The gates get a lifecycle.** Spinal Tap's certificates now expire. Grants are renewed on purpose, inside their last 90 days and with your approval; the bundles come from one policy; and a nightly pass tidies old names without ever extending a grant. Location is shared only with its owner's consent, and a sensor derived from a person's location answers only when every source has agreed.

**The tools come up to a baseline.** Each gets a scored summary, a read cert of its own, and a background summary the agent can rely on. Underneath, the house's background thinking gets a calmer head: the Abbot only decides what runs, maintenance and life-safety have their own lanes, and a routine refresh is a request, never a force.

**Oracle lets the house think before it spends.** It can ask whether a change is worth a fresh summary before paying for one, and you can author a decision, or a whole plan of them, for a component of your own.

**Judgment is not action.** A decision says what it thinks and what it looked at. Doing something about it is a separate step, through the act emitter, behind a kill switch, an emit cert and an approval you gave, and a preview until you say it's live. Nothing here bypasses a cert, and nothing operates a device because a model had a feeling about it.

---

## The Twelve Days of Home Alone

The Boss is away for Christmas, and Harry and Marv are back in business. They've found a rather nice house, watched the owner leave and figured nobody's home.

Well, nobody human.

Friday's been busy, and she's got a few Christmas presents for our favorite felons.

*(Ahem. To the tune of The Twelve Days of Christmas...)*

On the first day of Christmas,\
Friday gave to me:\
An Oracle in a pear tree!

On the second day of Christmas,\
Friday gave to me:\
Two cunning plans,\
And an Oracle in a pear tree!

On the third day of Christmas,\
Friday gave to me:\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the fourth day of Christmas,\
Friday gave to me:\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the fifth day of Christmas,\
Friday gave to me:

**FIIIIIVE PHONE ALERTS!**

Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the sixth day of Christmas,\
Friday gave to me:\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the seventh day of Christmas,\
Friday gave to me:\
Seven sensors snitching,\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the eighth day of Christmas,\
Friday gave to me:\
Eight spotlights shining,\
Seven sensors snitching,\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the ninth day of Christmas,\
Friday gave to me:\
Nine drafts a-blowing,\
Eight spotlights shining,\
Seven sensors snitching,\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the tenth day of Christmas,\
Friday gave to me:\
Ten toes a-freezing,\
Nine drafts a-blowing,\
Eight spotlights shining,\
Seven sensors snitching,\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the eleventh day of Christmas,\
Friday gave to me:\
Eleven bots a-sweeping,\
Ten toes a-freezing,\
Nine drafts a-blowing,\
Eight spotlights shining,\
Seven sensors snitching,\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
And an Oracle in a pear tree!

On the twelfth day of Christmas,\
Friday gave to me:\
Twelve deadbolts locking,\
Eleven bots a-sweeping,\
Ten toes a-freezing,\
Nine drafts a-blowing,\
Eight spotlights shining,\
Seven sensors snitching,\
Six sinks a-leaking,\
**FIIIIIVE PHONE ALERTS!**\
Four spa reports,\
Three new chores,\
Two cunning plans,\
**And an Oracle in a pear tree!**

### Meanwhile, at the McCallister residence...

**Twelve deadbolts locking.** Harry's having a bit of trouble with the front door. Security Manager now checks the perimeter, locks the exterior doors before arming and verifies that they've actually locked. It'll even tell you what's keeping the house from arming at bedtime. Merry Christmas, Harry.

**Eleven bots a-sweeping.** Marv's leaving muddy footprints everywhere. Autovac would like a word. It can now work out which rooms are worth cleaning, when it can clean them without disturbing anyone and whether there's enough time before its next scheduled run. With your approval, it can even pick its own cleaning opportunities. Security Manager coordinates the alarm while it works. Somebody's got to clean up after these idiots.

**Ten toes a-freezing.** Remember those icy front steps? Friday saw the freeze coming. Weather joins the DojoTools as a specialist in its own right, giving the rest of the house access to forecasts, hazards and weather-aware decisions. A special Christmas thank-you to TheFes, whose Weather Forecast tool helped get us here.

**Nine drafts a-blowing.** Harry's trying the windows now. Climate knows which rooms belong to which air handler and can offer to pause the HVAC when somebody leaves a window open. It'll offer to restore it when everything's closed again. We're heating the house, Harry. The neighborhood is your problem.

**Eight spotlights shining.** So much for sneaking around after dark. Security Manager can manage dusk and dawn lighting and light your way home when you arrive. The Wet Bandits really should have invested in sunglasses.

**Seven sensors snitching.** Marv thinks he's found an empty room. Room Manager has other opinions. The house can now recognize occupancy where nobody is expected to be and notify you while the alarm is armed Away.

**Six sinks a-leaking.** Ah, the Wet Bandits' calling card. Unfortunately for them, the Plant now has a dedicated Water codex, giving Friday a picture of the house's plumbing, flow and leak conditions. Between that and the existing leak protection, the boys may need a new gimmick.

**FIIIIIVE PHONE ALERTS!** Marv left the stove on. Harry left the garage open. Somebody's wandering around the living room. The wind is picking up, and the alarm isn't ready to arm. Security Manager has had quite the Christmas Eve, and there's an activity ledger to prove it.

**Four spa reports.** Apparently burglary is stressful work. Harry would like a soak. Spa Master now considers chemistry trends rather than panicking over individual readings, can warn about falling chlorine and can help determine whether the tub is ready. It judges the water against the manufacturer's own numbers, stops mistaking conductivity for salt and shows its math when it works out a dose. Sorry, Harry. You're going to have to wait.

**Three new chores.** Taskmaster has been promoted. The house can now recognize when a routine chore is due and put it on your actual To Do list without generating a service desk incident. Friday can also help decide which tasks fit together and when they're worth doing. Marv, the dishwasher isn't going to unload itself.

**Two cunning plans.** Kevin drew his battle plans in crayon. Friday has Scribe. You can now author your own decisions and compose multiple specialist judgments into approved plans that run while you're away. Change the plan and it needs approval again. Even Kevin could have benefited from a little change management.

**And an Oracle in a pear tree.** Underneath all this Christmas nonsense is something I've been working toward for quite a while. Friday can ask a question, evaluate the evidence and make a bounded judgment without having to generate an entire summary of the house. She can combine those judgments into plans and, through separately authorized capabilities, put approved plans to work.

Spinal Tap gave Friday the permissions infrastructure. Home Alone gives her something rather interesting to do with it.

For the first time, we're starting to explore what happens when we give the house permission to think about its own responsibilities while we're away.

Everything new that acts unattended is opt-in. The certificates still apply, the operator still decides what gets enabled, and Oracle itself provides judgment rather than operating equipment.

Harry and Marv picked the wrong house.

*The numbers in the song are lyrical embellishments, not device counts or capability limits. The sections below carry the precise behavior and configuration.*

---

## Upgraded User Experiences

What the house does while the Boss is out. Each one is off until you turn it on, unless it says otherwise.

### Leaving and arming

- **Leaving:** ask whether the house is ready to arm, and hear what's in the way: an open window, a jammed lock, a zone the panel says isn't ready. *(A read; always available.)*
- **Bedtime, with something open:** the night arm checks the house first. If a zone is open, a lock is jammed or a garage door is up, it doesn't arm, tells you what's in the way, and tries again every ten minutes for an hour. A garage door the cover watch is about to close waits quietly. *(Needs `night_arm_enabled`.)*
- **Arming, with the doors unlocked:** arming locks the exterior doors first, reads each one back, and refuses, naming the lock, if one won't lock. *(On by default when the house arms; `lock_before_arm: false` turns it off.)*
- **A garage door left open:** the house asks on your phone; Yes closes it. While the house is armed, Away or at Night, it closes unless you say No. An answer closes only the doors it asked about, within 15 minutes, and works once.
- **High wind with a door open:** the house asks, and closes it if nobody answers.
- **Someone in the house while you're out:** a room reads occupied while the panel is armed Away, and you get one notice.
- **The range left on:** an appliance you've marked stays on ten minutes with nobody home, and you're told. It's never switched off for you.
- **"What did the house do while I was out?":** security keeps a record of what it did on its own, and why. *(Always on.)*

### The vacuum

- **Leaving, with the vacuum:** five minutes after everyone's gone, the vacuum cleans the rooms that are due.
- **Armed Away, vacuum running:** the alarm steps down to Home while the vacuum cleans, and goes back to Away at the dock. Tap Cancel and the run stops; Away comes back when the vacuum is home.
- **Alarm during a vacuum run:** the run stops, you're told, and the panel is left alone.
- **The vacuum picks its moment:** after the hourly re-election, a room you opted in is cleaned when the candidate, the route and the window all agree. *(Off by default; `preview` shows what it would do.)*

### Lights and climate

- **Dusk and dawn:** the lights you've labeled come on at dusk and go off at dawn.
- **Home after dark:** the landing lights come on as you arrive and go off ten minutes later. A light that was already on stays on.
- **A window open with the heat on:** five minutes in, the house asks whether to turn the HVAC off. Once everything's closed it offers to turn it back on. At night it asks nothing and restores quietly.

### Ask the house

- **The morning briefing:** the almanac leads with the weather that matters, such as "hard freeze from Tue 18:00". *(Always on, with the Weather tool.)*
- **"How's the house?":** the agent has security, climate, weather, vacuum, hot tub, service desk, guest, paperwork, water and electrical summaries to answer from, and knows when security is temporarily stepped aside. A summary that has gone stale is given with its age, never as happening now. *(Each summary needs its read cert.)*
- **Guests:** the agent knows who arrives or leaves in the next day, and flags a stay still not released two days after checkout. *(Twenty plugin; needs its read cert.)*
- **Paperwork:** an import Paperless couldn't file is flagged for a week, then listed quietly. *(Paperless; needs its read cert.)*
- **The hot tub:** chemistry is judged against its last 24 hours, so one odd reading is a blip, not an alarm, and falling chlorine gets a warning before it's low.
- **Nobody could be asked:** a question that reached no phone answers that straight away, instead of waiting out a tap that can't come. *(Always on.)*
- **A leak, an alarm or smoke:** the agent's summary of it starts at once, ahead of routine work. *(With the background summaries on.)*
- **A plan of its own:** a component you author can carry an approved plan of decisions, run unattended under the agent that approved it. It starts parked, and any edit parks it again. *(Preview; needs decision mode and a level 3 grant.)*
- **Judgment calls:** ask whether the forecast has changed enough to matter, when's the best time to mow, whether the hot tub is ready for a soak, whether two tickets are duplicates, whether tasks can be grouped or clash, whether an outdoor job should move, whether a room is ready for a guest, whether an event is worth interrupting you, or whether now is a good time to clean a room. Each answer is advice and says what it looked at. *(Preview; off until you turn on decision mode.)*

### Groceries

- **A grocery receipt:** hand the agent the receipt and it books every line, checked to the cent, with real purchase and best-before dates. A line it can't place is held for you, never guessed, and booking it twice does nothing. *(Grocy plugin.)*
- **Expired stock:** the agent lists what has really expired, leaves out dates that were never real, and wastes only what you approve. *(Grocy plugin.)*

---

## Added

### Security Manager

- **Security Manager 5.10.0 to 5.35.0:** `coverage` (every opening the house reads and where it comes from), a night arm that asks readiness first and tries again, arming that locks the doors, readiness, temporary overrides, the activity ledger, `lens`, the Zen Security Sentry, vacuum sync, the occupied-while-away notice, dusk and dawn lighting, arrival lights, exterior covers, the appliance sentry, a camera look when a watched cover opens, the weather close on any `cover_close_signal`, and `summary` behind `zenos.security.read`. See [Security Manager](../components/security_manager.md#coverage).

### Autovac

- **Autovac 5.8.0 to 5.38.0:**
  - its own scored component, behind `zenos.autovac.status`;
  - `swap_robot`: replace your robot vacuum, and Autovac moves to the new one and keeps the old one's maintenance records. A swap locks dispatch while it runs, and one that stopped half way can be resumed;
  - the Roborock Qrevo Edge 3 Pro parts catalog; a part not confirmed for the exact model is tracked but never reordered;
  - a cleaning run you started that never actually began is reported;
  - schedules added, edited and removed from the tool;
  - `stop` and `run_state`;
  - `run_on_away`;
  - the vacuum's security settings;
  - [decisions](../components/autovac.md#decisions): which room is worth cleaning now, whether the route would disturb anyone, whether a room fits before the next scheduled run, hourly re-election and groups of rooms that fit one run, all advice;
  - area cleaning for any vacuum that reports it can clean by area, not only Roborock;
  - a [hardware match](../components/autovac.md#hardware-match-and-the-model-catalog) that suggests the model from the code your vacuum reports, and a catalog of 99 more Roborock, Dreame and Ecovacs models that provision like the shipped presets, with the installed parts seeded and nothing bought;
  - purchases by the pack, wear units, one alert per crossing and a late dock-fault look;
  - [opportunistic dispatch](../components/autovac.md#opportunistic-dispatch), off by default and per room: after a re-election, a room you opted in is cleaned when the candidate, the route and the window all agree. It goes through the act emitter, and `preview` shows what it would do;
  - `allow_occupied`, for a room you are happy to clean while it is in use;
  - a receipt for every finished run (`status.last_run`): what was asked, what the robot was seen in, and what was credited. A run that ends in a vacuum error credits no room, and neither does a room the robot only crossed (under `transit_dwell_seconds`, 90 by default) unless Autovac sent it there;
  - the run-duration sensor is found by the `autovac_duration` label, and the learner only uses a reading from the current run;
  - [Display readouts](../scripts/zen_dojotools_display_readme.md) for the next run, one room's readiness, and read-only setup and configuration screens.

  See [Autovac](../components/autovac.md#replacing-the-robot).

### Spa Master

- **Spa Master 5.7.0 to 5.15.0:** a scored summary and the `spamaster` component, behind `zenos.spa.read`, and an Oracle host. Chemistry is judged against its 24-hour trend, and your open hot tub notes show in the summary, with readings you've flagged not treated as confirmed. One manufacturer reference, with its sources named, now judges every reading, and your own setpoint is shown beside it, never in place of it. The IQ sensor's conductivity is judged as conductivity, salt comes only from a strip, and the monitoring sensor's life is no longer confused with the salt cartridge. Doses are a computed plan that shows its assumptions and is never a label dose. Cross-signal diagnostics (chlorine against ORP, pH, MPS and the trend), the salt generator's own readings, and Display readouts are new. It can remember when MPS was last added (or that it never was), so the sensor-trust answer no longer reads unknown on every call; a house on the MPS profile records once with `mode=log mps_record=never` or `mps_record=added`. A model with no preset can be commissioned from JSON: `setup` validates, previews and reads back, and `provision` books no stock you didn't ask for. No re-setup is needed. See [Spa Master](../components/spamaster.md).

### Climate

- **Climate 2.3.0 to 2.5.1:** a scored summary and the `climate` component, and the envelope offer. Room Manager's `hvac_coverage` says which rooms each air handler serves. See [Climate](../scripts/zen_dojotools_climate_readme.md).

### Weather

- **Weather 1.0 to 1.4 (new):** current conditions, the forecast by day part, and scored hazards for freeze, heat, storm, wind, rain and snow, behind `zenos.weather.read`. The source is the entity labeled `main_weather`. It's also an Oracle host, five templates behind `zenos.decision.component.weather`. See [Weather](../scripts/zen_dojotools_weather_readme.md).

### Room Manager

- **Room Manager `state_sensor_areas`:** fills the area of each room-state sensor so area questions find the room. Run it after adding a room.
- **Room Manager 5.19.2 to 5.35.9:**
  - `home_overview` and `summary` carry a temporary security override;
  - `summary` reports a room occupied while armed Away;
  - `hvac_coverage`;
  - household-safe [Display readouts](../scripts/zen_dojotools_display_readme.md): a room, up to eight rooms, a room's setup coverage, and a house overview led by room states;
  - an Oracle host: `resummary_warranted`, `event_disposition`, and per room `room_occupancy`, `room_status`, `hold_review`, `disturbance` and `guest_ready`, behind `zenos.decision.component.room_manager`;
  - a room can show presence a sensor reports but hasn't confirmed (`presence_reported`), with the finer position in the room (`sub_zone`);
  - lights come on at once when you open a door instead of after a short wait, with a two-second lockout so a burst of requests can't pile up, and a room that stays occupied through a time-of-day change switches to the new time-of-day lighting by itself.
  - a paused room stays paused until you change it yourself;
  - you can mark areas Room Manager should ignore, such as virtual areas, so they stop showing as incomplete setup.

  See [Room Manager](../components/room_manager.md).

### Plant

- **Plant 5.14.0 to 5.17.3:** water and electrical summaries, the `water` and `electrical` components, behind `zenos.water.read` and `zenos.electrical.read`, from two new Plant codexes. Both are Oracle hosts; a decision never touches a valve or a breaker. See [The Plant codexes](../components/plant_manager.md#the-plant-codexes).

### Taskmaster and ToDo

- **Taskmaster 0.10.0 to 1.3.3:** briefing and almanac read the Weather tool: the next 24 hours' high and low, and hazards with when they start. It's also an Oracle host (never medications). See [Taskmaster](../kung_fu/taskmaster.md).
- **List writes are bounded and say what happened (ToDo 5.7.0, Taskmaster 1.3.3):** every write goes through one private writer, and the answer says whether it was applied, rejected, or may still land. A write is never retried, and a to-do write that hangs no longer blocks every later change: the tool stops it and says what is uncertain. See [ToDo](../scripts/zen_dojotools_todo_readme.md).

### Inventory (Grocy plugin)

- **Inventory 5.10.0 to 5.18.9 (Grocy plugin):** `receipt_intake`; `bulk_stock_add` checks every line before it writes; `stock_bbd_audit` and `stock_waste_expired` (paged); `product_unit_audit` and `product_unit_repair`; `bulk_location_move` reads each product back and reports moved, failed or unverified; paged reads for large inventories; and `provision_bom` books no stock unless you ask for it (`seed_stock`). `catalog_find_product` answers `[]` for no match and the candidate list for several, with a `resolution` key that says which. `receipt_intake` books a receipt line printed in a different unit than the product stocks (a pound of coffee into a gram product) through the product's own Grocy conversion instead of holding it, and handles products Grocy weighs with the container. A stock adjustment now keeps the note and best-before date you give it. See [Inventory](../plugins/grocy.md).

### Media Manager and Timekeeper

- **Media Manager 6.7.0 to 6.9.0:** a request for one room can no longer wake an AVR zone on another floor (`zone_unsafe`; `allow_cross_zone` or an `entity_id` overrides), `zone_plan` shows the plan, and `resolve_debug` and `discover` flag mis-labelled rooms. A request that names an intent in a room with no player labelled for it still works and now returns a `commissioning_advisory` with the safe next read. A streaming app's own metadata entity (for example YouTube on a Fire TV) can be labeled `zen_mm_metadata_provider`, so a room's Universal Media Player shows the real video title while the TV stays the control for play, pause, power and volume; it is listed in `discover` as a metadata provider, never picked as a default target and not counted as a second player, and `now_playing` names it when it supplied the title. Video content no longer triggers a music search, so a video title with an artist can't match an unrelated track. The Universal Media Player contract is 1.2.0. See [Media Manager](../components/media_manager.md#zone-safe-routing).
- **Timekeeper 1.6.1 to 1.7.0:** native satellite timer lists (`name=timer_list.<entity>`) on Home Assistant 2026.12 or later. Helper timers are unchanged, and a running timer's countdown is worked out from when it finishes instead of read from an attribute Home Assistant leaves at the full duration.

### Postman

- **Postman 5.6.0:** a call that reached nobody answers `no_channel`.

### Labels

- **Labels 5.11.0 to 5.14.0:** tagging or untagging through the tool re-arms the watchers that read that label (labeling in the Home Assistant UI still needs the watcher turned off and on), and `area_assign` places devices, including vacuums, and reports where each one landed. See [Labels](../scripts/zen_dojotools_labels_readme.md#area_assign).

### Display

The Display dashboard is held for the next release. What ships here are the readouts below.

- **Display readouts (beta):** an owner tool can publish a household-safe readout to the shared Display panel, and `mode=templates` finds them. Room Manager, AutoVac and Spa Master publish theirs; the panel needs no cast target to preview one. See [Display](../scripts/zen_dojotools_display_readme.md).

### Service Desk, Rolodex and Library

- **Service Desk 0.6.0 to 0.10.3 (Zammad plugin):** a scored summary and the `servicedesk` component, behind `zenos.service.read`, and an Oracle host. Searching the service desk with a field it doesn't have now says so and lists the right ones instead of showing an empty list. See [Zammad](../plugins/zammad.md).
- **Rolodex 1.16.0 to 1.16.7 (Twenty plugin):** a scored summary of guest stays (rooms and dates, never names) that seeds the `rolodex` component, behind `zenos.rolodex.read`. See [Twenty](../plugins/twenty.md).
- **Library 6.16.0 to 6.17.1:** a scored summary of the Paperless inbox and failed imports (counts and file names, never content) and the first `library` component, behind `zenos.library.read`. See [Library](../scripts/zen_dojotools_library_readme.md).
- **A plugin that's installed but not set up scores 0** in the Service Desk, Rolodex and Library summaries, instead of reporting itself unreachable every hour.

### Oracle, Scribe and acts

- **Oracle 1.0.1 (new, preview, off by default):** typed judgments through Home Assistant's `ai_task.evaluate`. 35 templates across eight components (Room Manager, Weather, Spa Master, Service Desk, Taskmaster, Autovac, and Plant's water and electrical), each naming its own outcomes, plus `ask` for an agent's own questions. One question can tell you whether a room is occupied, whether something is wrong and who is likely there. The same question about an unchanged room uses no model, every decision is logged with how it was answered, and an oracle-lens lookup lists what you can ask. `compose` checks, costs and runs a plan that combines decisions with Index's own set grammar. Oracle judges and never acts itself. It sits behind the operator's decision switch, `zenos.decision.use` and each component's decision cert (`zenos.decision.component.<component>`). See [Oracle](../scripts/zen_dojotools_oracle_readme.md#the-hosts) and [the story](#an-oracle-in-a-pear-tree).
- **Decisions you author (Scribe 5.17.0 to 5.23.0):** a component can carry a decision. It starts off, enabling it is your approval (and asks for its certs), the Scheduler asks it before the component's summary, and any edit turns it off until you approve again. See [Scribe](../scripts/zen_dojotools_scribe_readme.md#decision-v5170).
- **Plans that run on their own (Oracle 1.0.0, Scribe 5.23.0):** a component you author can carry a plan of decisions instead of questions. The stored, approved plan runs unattended under the agent that approved it, and its answer can hand an act to the gated act path, which previews unless you turned live acts on. Plans share one hourly call budget (`compose_calls_per_hour`, 60 by default), stop asking once the answer is settled, and `mode=ports` lists what each decision takes and gives. See [Oracle](../scripts/zen_dojotools_oracle_readme.md#plan-templates).
- **Decision-picked acts (Act Emitter 1.0.0, Ninja 5.12.0, Autovac act):** an approved decision can pick one room for the vacuum to clean. It goes through the same gates as a summary's act and is a preview until you turn live acts on for that component, on your phone. The Ninja's own direct acts now go through the same [act emitter](../scripts/zen_dojotools_act_emitter_readme.md).
- **Discoverable acts (Manifest 6.20.0, Inspect 5.4.0):** `act_directory` lists every act the house can be asked to take, with live options for its arguments, and Inspect shows the ones that apply to what you inspect. Listing an act is not permission to take it.

### Summaries and the Scheduler

- **Routine tasks from a summary (Ninja 5.14.0 to 5.16.0, Dispatcher 5.6.14, 5.6.15, Taskmaster 1.3.0):** a component can carry a [`disposition_policy`](../scripts/zen_dojotools_dispatcher_readme.md#disposition-policy) saying what its summary may do. One of those is to add a routine item to your task list when a condition you declared is true, such as a chore, without a Radar ticket and without asking the model. Taskmaster `task_create ensure=true` never files the same open item twice.
- **Exception tickets need a declared condition (Ninja 5.17.0, Dispatcher 5.6.17):** a component whose policy allows a Radar ticket must say when, as an entity state held for a number of minutes. The model's urgency alone no longer files one.

### Certificates and permissions

- **Certificates have a lifecycle (CertAdmin 1.10.0 to 1.17.0, Identity 5.18.0, Flynn 5.6.0):**
  - Basic, Steward and Advanced come from one policy with a level and stage ceiling per member, so a broad request is cut to what each member allows and the approval says what was cut. Custom bundles can be set and removed, behind their own approval.
  - Expiry is enforced. An expired or not-yet-valid grant no longer counts as held.
  - A daily and boot-time maintenance pass renames old flat names, caps over-level grants, and gives a legacy grant with no end date a window of three calendar months from the day it was migrated. It never extends or revives a grant.
  - `renewal_status` and `renewal_apply` renew one grant at a time inside its last 90 days, for up to a year, with a person's approval.
  - `enforcement_status` and `enforcement_apply` move the read-cert gate from audit to enforce, with evidence and a fresh approval.
  - See [the certification manual](../getting_started/security_certification_manual.md#68-expiry-renewal-and-maintenance).
- **A background services bundle:** `zenos_agent_background` grants the model-spend and decision certs together (twelve certs, stages `isc`, so one approval covers summaries, interactive use and scheduled decisions), and the grant level is capped per cert, and `zenos.decision.use` goes to 3, so pass `cert_level=1` to keep it at 1. See [the certification manual](../getting_started/security_certification_manual.md).
- **Model-spend certs:** `zenos.inference.summarize` (the Ninja and SuperSummary), `zenos.inference.vision` (camera look and scan) and `zenos.inference.generate` (ZenZork's narrator). They are logged until `seed_cert_mode` is on enforce, then a call without the grant is refused. See [the certification manual](../getting_started/security_certification_manual.md).
- **Permission report (Identity 5.16.0):** `mode=permission_report` is an operator-only, read-only report of cabinet permissions, each agent's grants, what audit mode would refuse, and what tools declare against what is held. It needs the new `zenos.identity.permission_report` cert (in no default grant) and a live approval every time. See [Identity](../scripts/zen_dojotools_identity_readme.md#permission_report--the-operators-permission-report).

### Index, History and Query

- **History `mode=history` (5.3.0):** the state intervals of up to 10 entities over up to 24 hours, from Home Assistant 2026.12's `recorder.get_history`. Needs Home Assistant 2026.12.0 or later. Statistics are unchanged.
- **Location-derived sensors keep their source's consent (Index 5.8.0, History 5.5.0, Query 4.13.0):** list a derived entity, such as a distance-to-home or an ETA sensor, in the household drawer `location_lineage` with its source people or trackers, and it answers only when every source has consented. Without consent, Index keeps only its name, icon, unit and device class, Query masks it (and cannot be used to classify it by value), and History refuses. Entities you don't list are untouched, and dashboards and automations still read Home Assistant directly. A helper you created in the interface, such as a proximity or a group, needs your own check that it is listed.

### FileCabinet

- **FileCabinet 6.41.0 to 6.45.0:** `list` and `fleet` report drawer sizes, so you can see what fills a cabinet. See [FileCabinet](../scripts/zen_dojotools_filecabinet_readme.md#list).

### SystemTools

- **SystemTools 5.4.3 to 5.9.0:**
  - the health report tells a Spook that failed to load from one that isn't installed;
  - it names the security watchers and any disabled automation, and lists advisory `log_findings` for known recurring log noise;
  - `ha_log_viewer` says whether it matched, how many lines and over what range, and that rotated logs aren't searched, and `mode=search` honors `lines=N`.

  See [SystemTools](../scripts/zen_dojotools_systemtools_readme.md).

### Flynn and the Cortex

- **Optional automatic Cortex upgrades (Flynn 5.5.0, Prompt Loader 5.18.0):** a new operator-only switch, "ZenOS: Automatic Cortex Upgrades", lets ZenOS install the newest bundled Cortex for you. With it off (the default) you get a Repairs notice instead. See [Flynn](../scripts/zen_flynn_readme.md#cortex-currency).

---

## The Coffee Bin

It starts with the coffee. The house buys it in one-pound bags and grinds from a bin. The bin weighs the same every time, so it's the tare. Weigh the bin, take the bin away, and what's left is coffee, counted in grams. Stock is the sealed bags at 454 g each, plus whatever is in the bin.

Grocy handles tare weights, but it expects every stock write as the total on the scale, and ZenOS was sending "bought one bag". A purchase was refused, a use was read as a new total, and a count left out the container. Friday hit it first.

2026.11.1 taught Inventory to set up a tare-weight product. It also made `amount` the net quantity in every stock write, so you say what you bought or used and ZenOS does the arithmetic Grocy expects. That's the shape of this release: the capability first, then the tools that use it. Here's what the same plumbing does for a house now.

**The shop.** You come home with the groceries and a receipt. [`receipt_intake`](../plugins/grocy.md#receipt_intake) books the whole receipt in one call: the lines, the discounts, the coupons and the tax, checked to the cent before anything is written, and safe to run twice. If you'd rather book a list, `bulk_stock_add` checks every line first. A line it can't resolve stops the call, or you pass `hold_invalid` to book the clean lines and hold the rest.

**The robot.** Autovac was set up from its own model: it suggests the model from the code your vacuum reports, you confirm it, and a catalog of 99 more models provisions the same way as the shipped presets. It seeds the parts that are installed and buys nothing, so stock is what's really in the house. Weeks later a part wears past its threshold and Autovac tells you once, when it crosses, and not again until it has recovered. With a spare on hand it says so. With none, it puts the part on the shopping list and raises the urgency. You fit the new one and say so (`log_replaced`), and the next spare moves into the install slot. Buy filters by the pack and say `packs=2`; Autovac does the pieces and answers ok only when Inventory recorded it. When you replace the robot itself, `swap_robot` takes the maintenance records with it. See [Autovac](../components/autovac.md#wear-monitoring).

**The hot tub.** Spa Master builds its catalog the same way, parts and chemicals as products with chores, from a preset, or from JSON for a model that has none. It books no stock you didn't ask for: a new product starts at zero, so the numbers are what you counted. When the monitoring sensor's hours run down the summary says so, and the salt generator's cartridge has its own chore. After a soak, `log` records it and can add the chemistry you need to the supplies list. See [Spa Master](../components/spamaster.md#consumables).

**The clean-up.** `stock_bbd_audit` finds the entries whose best-before date is just the day they were bought, dates that were never real. `stock_waste_expired` lists what has really expired, entry by entry, and wastes only the entries you approve, reading each one back. A product can't be saved without a real unit any more, and `product_unit_audit` and `product_unit_repair` fix the ones that were. Your dishwasher shows up as an installed appliance, not as spare stock to restock.

It's one Grocy, and the coffee in the bin, the brush on the robot and the sensor in the tub are all products in it. Where a write matters, ZenOS reads it back from Grocy before it says it worked, and says so when Grocy refused. See [Inventory](../plugins/grocy.md).

---

## An Oracle in a Pear Tree

Every background summary costs the same whether the house changed or not. A trigger fires, the Ninja gathers the evidence, and a model writes the whole picture again. Most of the time the answer is "nothing much".

Home Assistant 2026.11 added a model call that doesn't write. `ai_task.evaluate` answers a question: yes or no as a probability, one of a few choices, or a score. Oracle is ZenOS's door to it. A component asks a small question about its own evidence (*has the forecast changed enough to matter? is the hot tub ready for a soak? is that overdue chore still real? is the back office empty, or just quiet?*) and gets a typed answer back, usually in under a second. Eight components ask 35 questions so far, and you can author your own.

The rules come first. No hazard needs no model, a reading out of range is a problem without asking anyone, a severe storm is never judged away, and a smoke or leak state is never judged at all. And Oracle judges, never acts: it can say a fresh summary is warranted, but it can't request one or touch a device.

A decision you author can hand its pick to a gated act path, which previews by default and sends only when you turn live acts on. With decision mode on, you can ask Oracle yourself, and the house asks it before some background summaries: it skips one when nothing important has changed, and refreshes the room summary when rooms change enough to matter. Whether that saves anything is something we'll measure, not promise.

Oracle is off until you turn on decision mode, which no agent can reach. After that it needs `zenos.decision.use` and each component's decision cert. See [Oracle](../scripts/zen_dojotools_oracle_readme.md).

---

## Read this before upgrading

### Install and reload

- **Home Assistant 2026.8.0 is the minimum (the oldest release Spook 5.1 supports), and 2026.12.2 is strongly recommended for its patch.** If you reach your install through Nabu Casa, 2026.12.2 is required.
- **On Home Assistant 2026.11, use Spook 5.12.0** (see the [Spook advisory](../../../README.md)). Spook 5.6 to 5.10 can't load on 2026.11, and 5.11.0 and 5.11.1 freeze a ZenOS install.
- **Restart Home Assistant after upgrading.**
  - If you reload instead: custom templates first (the summarizers and the recovery router import a new macro, and cabinet mounts need the new cabinet templates), then template entities (the pressure sensor, Flynn health's `decision_mode` and the cabinet resolvers), then automations, wait, then scripts, last and on their own (a script reload stops automation runs in flight). Autovac's controller and the new watchers need the automations before the scripts, and background summaries start once scripts are reloaded (the Scheduler starts its work through a new script, `zen_abbot_launch`).
  - Then run `zen_dojotools_systemtools mode=zen_resolver_refresh`. Room timers expire through Home Assistant's `timer.finished` trigger on their labels, and a TV sleep timer gets its new `tv_sleep_timer` label at the next resync; until then it doesn't start. A restart does this for you.
- **New custom templates, `zen_act.jinja`, `zen_spa_chem.jinja` and `zen_scavio.jinja`:** reload custom templates before scripts, or restart. Copy the hidden `.spa_presets` folder with the rest of `packages`.
- **Some features need a newer Home Assistant:** Oracle needs 2026.11, and native timer lists and History's `history` mode need 2026.12. Without them those answer that they aren't available.
- **Four new automations:** the Zen Security Sentry, the Zen Climate Envelope Watcher, Zen DojoTools Housekeeping and Zen Safety Admit.
- **Includes 2026.11.1 and 2026.11.2,** with 11.1's security fixes.

### Certificates and permissions

- **Approve the stock bundles you're asked for (a phone approval each).**
  - `zenos_agent_parity` is gone. What your summaries, acts and model spend need is worked out from what you have switched on, and the ask goes through `zenos_agent_onboarding` (the read certs), `zenos_agent_background` (model spend) and `zenos_agent_autonomous` (the emit certs of enabled acts), once per bundle that holds something missing. Nothing is asked when nothing is missing. An old grant keeps its `zenos_agent_parity` note as history only.
  - `zenos.rolodex.read` and `zenos.library.read` are now in Steward, so the onboarding bundle covers them.
  - `zenos.registry.label_lifecycle_control` is in no standard bundle any more. Grant it on its own if the agent creates labels.
  - An existing grant doesn't gain new members by itself.
  - With `seed_cert_mode` on enforce, a summary whose cert is missing stops. In audit, the default on an upgrade, it logs `seed_cert_audit` and keeps running.
- **Expiry is enforced.** A legacy grant with no end date gets three calendar months from the day it was migrated. Renew what you still want inside its last 90 days (`renewal_status`, then `renewal_apply`), or it stops counting.
- **The first permission request after upgrading may say the catalog is refreshing.** Ask again.

### Autovac

- **Autovac's `clean` answers `dispatched`, not `ok`.** Anything that reads `ok` from it needs updating.
- **Autovac's controller has new triggers, and a new act cert.** Reload automations before scripts. `zenos.autovac.act` (stage `e` only) is in no bundle; grant it only if you want a decision to start a clean. Live acts are off per component until you enable them.
- **New Autovac folders:** copy `.autovac_presets_staged` and `.autovac_hw_codes.yaml` with the rest of `packages`.

### Climate and Weather

- **Climate has its own file,** `dojotools_climate.yaml`, out of the Utilities bundle.
- **The weather source is the entity labeled `main_weather`.** `zen_weather` is still read.

### Room Manager

- **Room Manager's `area_create` takes `area_name_new`;** `area_name` is gone. Completing a Grocy task through Taskmaster needs `inventory_kind`.
- **After adding a room, run `zen_dojotools_room_manager mode=state_sensor_areas`.**

### Taskmaster and ToDo

- **Ordinary tasks go to your To Do list, not the service desk.** Anything of yours that expects a Radar ticket from `task_create` has to pass `backend: radar` (and `backend: inventory` for a plain Grocy task).
- **`task_create` no longer marks an existing chore done.** Use `task_complete`.
- **A list write can answer `write_unconfirmed`:** the change may or may not have landed, and it isn't retried.

### Inventory (Grocy plugin)

- **With the Grocy plugin, run `zen_dojotools_inventory mode=userfields_deploy`** to move to schema 1.4.0 (the receipt entities). Then `mode=product_unit_audit` lists any product saved without a real unit; fix each with `product_unit_repair`.
- **`bulk_stock_add` refuses a line it can't resolve, and one bad line stops the whole call.** Pass `hold_invalid: true` to book the clean lines and hold the rest. A product whose default best-before is 0 days needs a date on the line.

### Oracle

- **Oracle needs Home Assistant 2026.11 and an AI Task entity that supports evaluation.** Without one, it answers `evaluator_unavailable`, and nothing else changes. Its `ask` fields reach an MCP client after a restart and a client reconnect.

### Scheduler and summaries

- **Your own trigger automations should send `summary_request`, not `summary_force`.** A force still works, but it's for maintenance now. See [the Scheduler](../scripts/zen_dojotools_scheduler_readme.md#requesting-a-run).
- **A background summary that runs past 2 minutes is stopped and logged** (it was 15 minutes). A slow local model that needs longer won't finish a summary.

### Flynn and the Cortex

- **Load the new prompt once:** run `zen_admintools_prompt_loader mode=load` after updating to move Friday to Cortex 50 'True North'. An install keeps the prompt it last loaded until you do, or until you turn on the optional automatic Cortex upgrades.

---

## Changed

### Security Manager

- **Arming locks the doors.** `arm` and the night arm lock every unlocked exterior lock first, read each back and refuse, naming the lock, when one does not lock. An unlocked exterior lock no longer reads as not ready. Turn it off with `lock_before_arm: false`.
- **An open garage door stops the house arming.** Readiness reads the covers the cover watch watches. The night arm asks readiness first: when something blocks it, it doesn't arm, tells you what, and tries again every 10 minutes for an hour (`night_arm_alert_if_not_ready`, `night_arm_retry_minutes`). Set `night_arm_alert_if_not_ready: false` to arm regardless, as before.
- **With the cover watch on, a cover left open while the house is secure is closed unless someone says No.**
  - "Secure" means the panel is armed, or the home mode is Away, Night or Night-Late.
  - That replaces `cover_day_policy` then, even one set to `ask`, and a cover left open while the house sleeps closes quietly.
  - Turn it off with `cover_secure_close_enabled: false`, or keep Yes-only with `cover_armed_policy: ask`.
  - With the cover watch off, nothing closes.
- **The security background summary seeds from Security Manager's `summary`.** It used to seed from Room Manager's `home_overview`. It needs `zenos.security.read`.

### Autovac

- **Autovac tells you once when it starts and once when it finishes,** however the run was started.
- **Autovac:**
  - Exactly one vacuum may carry the `autovac` label. With two, Autovac uses neither.
  - A bare call answers help (it answered `status`).
  - The pre-run briefing push and the run confirmations are settings, off on a fresh setup and kept on for an upgraded one.

### Weather

- **One weather label, `main_weather`, picks the weather source for every tool:** Weather, Room Manager's `home_overview`, Taskmaster and the dashboard sensors. `zen_weather` is still read.

### Room Manager

- **Room timers expire on their labels.** They used to expire on Home Assistant's event for every timer. TV sleep timers are found by the `tv_sleep_timer` label, applied at resync.
- **Room Manager labels its room sensors by what they are, not what they're named.** A live sensor carrying `room_state_room` gets `zen_room_state` and its room label at the next resync, and a dead leftover gives `zen_room_state` back.
- **The room summary is much faster.** It no longer gathers what only the home overview reports.
- **Room occupancy questions your sensors already answer no longer use a model.**

### Taskmaster and ToDo

- **Taskmaster 1.0:** asking for a task creates it or makes sure it exists, and never marks a chore done. A task marked maintenance or medication goes to the To Do list carrying that label.
- **Everyday tasks go to To Do.** A battery to replace or an errand lands on your list; only problems with the house become service-desk tickets. The Rolodex checkout nudge is a To Do item too.

### Oracle

- **Oracle is stricter:** a badly formed template, setting, request or model answer is refused with a reason. A decision stops if its permission or settings change while it is running.

### Scheduler and summaries

- **The Abbot only decides which background summaries run.** See [the Scheduler](../scripts/zen_dojotools_scheduler_readme.md).
  - Maintenance (reloads, the manifests, garbage collection, display and Rolodex checks) has its own automation, so a script reload no longer waits behind summaries.
  - A leak, alarm or smoke event starts its summaries at once, with no queue.
  - A routine refresh is a `summary_request`, through the normal gates; forces are for maintenance only. Autovac, garbage collection, Flynn's health refresh and the recovery router all send requests now.
  - SuperSummary runs every quarter hour, at start, and when a component's urgency asks for it, at most once every 5 minutes.
  - Every broadcast launches components 30 seconds apart, so a busy tick (midnight fires three at once) no longer overflows the summarizer. At start, a component with no summary yet is filled, and Flynn's start-up force is gone.
  - The recovery router works out when each summary is stale from that component's own schedule, recovers the `system` tier too, and logs why it ran one.
  - SuperSummary uses the same rule to flag stale component summaries: it gives their age and never presents them as current. See [Freshness](../scripts/zen_dojotools_summarizers_readme.md#freshness).
- **The summarizer kill switches can't be exposed to an agent.** They carry `zen_never_expose`, so Ectoplasm refuses them and Flynn keeps them unexposed.
- **`sensor.zen_scheduler_queue_depth` measures pressure: Scheduler runs plus Ninja runs.** A dashboard card on it shows different numbers. See [the sensor reference](../sensors/readme.md#sensorzen_scheduler_queue_depth).
- **With decision mode on,** the house skips a summary when nothing important has changed, notices rooms changing and refreshes the room summary only when it matters, and checks that summary hourly, never letting it get older than four hours. Turning a component on asks for any decision permissions it needs. Without decision mode, nothing changes.

### Certificates, permissions and privacy

- **Writes that were open now need a cert.** Nothing is revoked, but an agent that held none of these can no longer do them until you grant the cert. None is in a standard bundle unless noted. All pass when no user started the call (boot, Flynn, automations).
  - `zenos.identity.household_admin`: adding, wiring and removing household and family members (level 2 and a live approval to remove, set the principal or link partners).
  - `zenos.identity.persona_write`: writing or restoring the agent's own persona (level 2 and a live approval to sign it).
  - `zenos.finance.transaction_write`: a Firefly III transaction that really writes (previews stay open).
  - `zenos.plant.auto_shutoff_config_edit`: changing which devices the leak responder may shut off. Only a switch or a valve can carry the label.
  - `zenos.knowledge.stacks_edit`: wiki changes in FileCabinet (level 2 to delete). `clone` of a cabinet is administrative only.
  - `zenos.knowledge.inventory_asset_edit`, `kitchen_catalog_edit` and `kitchen_stock_edit`: asset records, the recipe and food catalog, and booking cooked, wasted or bought food.
  - `zenos.comms.dispatch` (a Steward member): `announce` called by a user or an agent. Notices the house sends on its own are unchanged.
  - `zenos.registry.label_lifecycle_control` level 2: a confirmed `install` in Labels. Level 1 is out of the Steward bundle.
  - Manifest's writing modes (`publish`, `bootstrap_kfc`, `repair` with `confirm` and the rest) need `zenos.system.cabinet_admin` level 1 when a user started the call.
  - The Z-Wave ticket sync runs only from the Scheduler, and the container codex no longer writes its own Portainer URL.
- **Location is shared only with the owner's consent.** `person_list`, `inspect`, `history` and Query's state filters answer a person's or tracker's state, source, trackers and coordinates only when their profile allows it (`tracking.gps_zone` for state, source and trackers, `tracking.gps_full` for coordinates, each on its own, default none). Without it the state reads `consent_required`. Grant consent in the profile first if you rely on these.
- **Household and family cabinet admin (expand, mount, ACL) is open to anyone holding `zenos.system.cabinet_admin` with the live approval,** not only the owner. Personal cabinets stay owner-only.

### FileCabinet

- **A mount carries its whole tree.** A drawer under a link to another cabinet now lives in that cabinet, and a link is never written over data that would leave it split between two. See [FileCabinet](../scripts/zen_dojotools_filecabinet_readme.md#virtualdrawer-mount-point).

### AdminTools

- **`reset_all` restarts Home Assistant when it finishes** (`restart_ha`, on by default for `scope: all`). The approval names the restart and the dry run says `will_restart`. `restart_ha: false` keeps it running. See [AdminTools](../scripts/zen_dojotools_admintools_readme.md#full-nuclear-reset).

### Flynn and the Cortex

- **Friday's start-up context is about 29% smaller, and she routes every request through one rule:** the right specialist first, and a refusal is final. That's Cortex 48, 'True North'. Cortex 49 adds one directive, COGNITIVE ROUTING: discover with Index, ask the specialist for facts, use the Ninja and Kata for context, Oracle for bounded judgments, and report missing evidence instead of inventing it. See [AdminTools](../scripts/zen_dojotools_admintools_readme.md).

### Utilities

- **The agent switches any helper toggle or switch you ask for,** even ones not exposed to Assist.

---

## Fixed

### Autovac

- **Autovac's `AUTOVAC HOLD` calendar events now block a run.** The hold calendars were never read correctly, so a real hold event was missed. A hold calendar that can't be read blocks unattended runs and sends a notice; a manual run is unchanged.
- **Autovac before setup:**
  - Its write modes answered ok and stored nothing; they now answer `autovac_not_initialized`.
  - `config` passed as an object is read.
  - `setup create_labels` creates the labels it names.
- **Autovac never empties its drawer.** After the drawer was expanded, the controller read it without following the mount and wrote empty rooms back. It now reads through the mount, and nothing writes over a drawer it couldn't read.
- **Autovac keeps tracking rooms after a robot swap or a renamed sensor.** Label the sensor `autovac_current_room`.
- **A mop wash in the middle of a run no longer ends it,** so rooms are tracked to the end and no false manual-clean alert is sent. Label the robot's status sensor `autovac_status`.
- **Room cleaning works again for Xiaomi vacuums.**
- **A failed vacuum map check no longer marks rooms as cleaned.**
- **Setting up a robot's parts no longer puts several parts on one product,** and finds a location on a house with more than 500.

### Security Manager

- **Security's panel, perimeter and camera components read your house.** They named one house's entities and hours. They now read by label.
- **Cancel on the vacuum notice stops the vacuum.** It sent the vacuum home and left Away armed while it was still moving. It now stops the run through Autovac and keeps the panel at Home until the vacuum docks.
- **`auto_arm_config` reads with no patch,** where it answered `missing_auto_arm_patch`. A patch of only numbers or booleans is accepted.
- **Arriving home no longer disarms the alarm.** An armed Away panel disarmed itself when the home count went above zero, a false arrival included. It stays armed and runs its normal entry alert.
- **A bare unlock no longer disarms the alarm; a named keypad code does.** With `lock_disarm_enabled` on, an exterior lock opened by a Keymaster code in a named slot disarms Home, Away or Night, and the ledger says which slot. A key, slot 0 or an unnamed slot leaves it armed. See [Disarm by code](../components/security_manager.md#disarm-by-code-5350).

### Spa Master

- **Spa Master's consumables answer.** Every action answered "Unknown action".
- **Spa Master no longer reads the IQ sensor's "salt" as salt.** It measures conductivity (TDS), and was compared with salt ranges, so a normal reading could be reported as too much salt. It is judged against the TDS bands, and salt comes only from a test strip. The monitoring sensor's remaining life is no longer reported as the salt cartridge's.

### Room Manager

- **A room no longer goes dark when you close the door right after walking in.**
- **Creating a room through Room Manager works.**

### Climate and Plant

- **Climate's `read` reports `hvac_mode`.** It was always null.
- **The leak watch closes shutoff valves,** not only switches.

### Postman

- **A missing notify service no longer ends a Postman call.** On a fresh install the default `notify.admin_devices` doesn't exist, and the error stopped the whole call: no wait for the tap, no spoken message, no log. Each push now runs on its own. The warning now names the service and how to set it up, and a call that wanted a tap answers `no_channel` at once instead of waiting.

### Calendars and Mail

- **A calendar that can't be read is no longer shown as empty.** Calendar, Spa Manager, Room Manager's calendar slice, Taskmaster's almanac, Twenty and Teams now say it is unreadable, with a reason, and carry on with the rest. A write to an unavailable calendar writes nothing.
- **Mail reports an unavailable inbox.** If the Microsoft 365 inbox is missing or unavailable, `list` and `read` now say the mailbox is unavailable instead of reporting zero messages or not found.

- **Teams and Mail take `mode` like every other tool.** `action_type` still works as a deprecated alias.

### Rolodex (Twenty plugin)

- **The Rolodex background summary runs on its own.** Its component had no seed, so it only ran when forced.
- **Twenty's `timeline` always showed no stays or appointments.** It read each calendar's answer in a form that never held events.

### Taskmaster and ToDo

- **An everyday component update, such as the dishwasher being ready to unload, no longer opens a service-desk ticket.**
- **A list that stops answering no longer hangs the agent.** You're told within seconds that the change isn't confirmed.
- **Deleting items from a Microsoft To Do list works,** completed ones included.
- **If your to-do integration is down, ZenOS keeps working** and tells you it couldn't read your lists.

### Inventory (Grocy plugin)

- **Editing a Grocy chore can turn it off or set its amount to 0.**
- **A Grocy write that failed says so.** A POST or DELETE that Grocy refused was reported as success, and `bulk_stock_add` reported every line as added.
- **A product with a 0-day best-before default isn't booked as expiring the day it was bought.** `stock_bbd_audit` finds the entries that were.
- **A product can't be saved without a real unit.** A unit that didn't resolve was saved as empty, and once the product had stock no tool could fix it. Now it's refused, and `product_unit_repair` fixes the ones that were saved.
- **Finding storage spots by parent location, name or room works on large inventories.** It stopped at 500 locations.
- **Your appliances show as installed,** not as spare stock to restock.
- **Completing an inventory task can no longer mark an unrelated chore as done.**
- **Editing a stock entry's best-before date saves.** Inventory's `stock_entry_update` addressed the entry in a way Grocy refused, then reported the values you asked for as saved. It now writes to the right entry and reads it back from Grocy before reporting success.

### Kitchen (Mealie plugin)

- **Creating a recipe saves everything you gave it,** and one that didn't save completely says so.
- **A recipe search that can't reach Mealie says so** instead of finding nothing.

### Media Manager

- **Discovering media without naming a room lists every room again.**

### FileCabinet and cabinets

- **History and room occupancy really move to their cabinets.** A link to another cabinet redirected only its own key, so `history` and `room_occupancy` drawers stayed in the household cabinet. Flynn and Room Manager now create their roots in the target, and Room Manager `setup` moves the data before it links.
- **Moving a folder of drawers removes nothing until every one has arrived,** and its labels move with it.

### Scheduler and summaries

- **The Scheduler no longer logs a template error on a cabinet that isn't built yet.**
- **The background summaries stop re-running fresh components.** The recovery router aged every summary from its creation time.
- **The Scheduler's housekeeping jobs all run.** They shared one first-match choice, so display session expiry, the resolver refresh, the Rolodex stay checks, the identity manifest and the compact index never ran from it.
- **A background summary whose seed answers with a list finishes.** The Ninja stopped with "'list object' has no attribute 'get'" (Logistics intake).
- **The recovery router leaves cache slots and views alone.** It re-ran Security's perimeter cache and a FileCabinet view every 10 minutes, which hid components that really were stale.
- **Busy moments no longer drop FileCabinet calls or launch several summaries at once,** and a skipped summary is logged by name.
- **A stuck summary is stopped after two minutes and logged,** instead of blocking for fifteen.

### Flynn, resets and boot

- **A reset or new install registers its components on its own.** `reset_all` deletes every `zen_` label, and Flynn recreated all but `zen_kfc_provider`, so Oracle's decision hosts, Scribe and the summary pipeline found no providers. Flynn now creates it, `bootstrap_kfc` creates it when it's missing, and an Oracle `ports` or `templates` call says what to do when none is labelled.
- **The cabinet resolvers recover after a cold boot.** The Dojo, Kata, System and Vault resolvers read only labels, which Home Assistant doesn't re-evaluate when a label is assigned later, so after a reset and restart they stayed unavailable and held up Flynn's bootstrap and onboarding. They now re-render once a minute.
- **A healthy install gets new default labels.** Flynn's all-green exit came before it assigned them, so a label added in a release never reached an install with every gate green. It now assigns them at start.
- **A removed component no longer stops the Kung Fu bootstrap.**

### Certificates and permissions

- **A bundle regrant keeps each member's scope.** It rewrote every member from scratch, dropping a scoped grant's constraints and held stages.
- **Permission requests reach your phone quickly,** even with many tools installed.

### SystemTools and Ectoplasm

- **SystemTools' `scheduler_anchors` repairs anchors a reset left at 00:00.** Every set was refused.
- **An unknown-icon repair no longer blocks approval guidance.** The health report counted it as a missing dependency; it is cosmetic. Postman's icon was one, and is now a valid name.
- **Ectoplasm's `repair_remove` said success for a repair that wasn't there.** It now reads the repair list, answers `not_found` for an unknown id, and reads the result back.

### Covers and Utilities

- **A covers set that was refused says so.** It answered success around the refusal.
- **Text answers a number as text.** A value like `"18"` reported an error after it had been written.

### Home Assistant compatibility

- **ZenOS loads and runs on Home Assistant 2026.10.4 again.** Optional-plugin calls stopped Flynn onboarding, ToolScan and `cert_audit` on older Home Assistant.

---

## Thanks

The Weather tool grows out of TheFes' Weather Forecast tool, which ZenOS ran as the house forecast script, keeping its fields. TheFes also wrote the Music Assistant LLM tool, and the trigger-based template sensors that hold data in their attributes, the pattern every ZenOS cabinet is built on. Thank you.

---

Keep the change, ya filthy animals.

---

## 2026.12.1 — Patch

**Status:** Released 2026-12-30 (patch on 2026.12.0, `feat/2026.12.1`)

### Fixed

- **A new install no longer stops at "needs manual init".** The scheduler wrote its trigger registry into the blank system cabinet before Flynn had set it up, and he then left it alone. Flynn now waits, and an install already stuck this way recovers on upgrade.
- **The admin writer refuses to write into a cabinet that has not been set up.**
- **`reset_all` answers before Home Assistant restarts**, and the restart no longer cuts a cabinet stamp in half.
- **A certificate index that fails to save now says so.** A full `cert_audit` reads the saved index back and answers `index_saved` and `index_error`, and a failure is logged as an error. A grant refused for a missing index says to run `cert_audit` and read `index_error`. This shows the failure; it does not remove whatever blocks the save.
- **The storage repair tool can set up a cabinet that grants depend on.** CabinetAdmin asked for a certificate, and a certificate needs the cert index saved on the scratchpad cabinet, so an install whose scratchpad was never set up could not fix it.
- **A cabinet that reads `unknown` with no contents is named in a notice** and is never initialized automatically. If it held data before, restore from a backup.
- **A dispatched CabinetAdmin call now reaches the cabinet it names.** The dispatcher sent the wrong field, so the tool saw no target.
- **Tool help no longer shows examples that a small model could repeat as real data.**

### Added

- **The summary run limit is a setting.** `run_timeout_seconds` in the household `zen_ninja_config` drawer (default 120, 60 to 1800). Raise it for a slow model.
- **A separate limit for the household rollup.** `super_run_timeout_seconds` (60 to 3600) applies to SuperSummary alone; unset, it follows `run_timeout_seconds`. If rollups are being stopped on a small GPU, try 900.
- **`zen_dojotools_systemtools tool=pipeline_tuning`** lists nine summary pipeline settings, previews a change and applies it with `confirm_action=true`. See [SystemTools](../components/systemtools.md#pipeline_tuning).

### Changed

- **CabinetAdmin has no certificate or approval gates.** `hammer_ok`, `confirm` and `confirm_action` stay. Do not expose it to an agent. `mode: reset` with no `target_cabinet` wipes every Ring-0 cabinet at once, so name the cabinet and back up first.

### Read this before upgrading

Reload templates, scripts and automations, then run Manifest `mode=cert_audit` once and check `index_saved`.

If `index_saved` is false because the scratchpad cabinet was never set up, run this from Developer Tools, Actions, then run `cert_audit` again and retry the grant:

```yaml
action: script.zen_admintools_cabinetadmin
data:
  mode: init
  target_cabinet: sensor.zenos_scratchpad_cabinet
  cab_type: Index Cabinet
  confirm_action: true
```

Do not use `hammer` on a cabinet whose state is `unknown`.

---

## 2026.12.2 — Patch

**Status:** Release candidate 1, release planned Saturday 2027-01-02 (patch on 2026.12.1, `feat/2026.12.2`)

Music fixes, [GitHub #140](https://github.com/nathan-curtis/zenos-ai/issues/140):

- **Music search works again.** It crashed on any result with no favorite value.
- **A refused play says so** instead of answering `ok`.
- **Album, artist and playlist lookups return data,** through Home Assistant's media browsing, so they no longer need `mass_queue`. An artist now returns its albums and up to 5 tracks. A podcast answers not available.

Replace `dojotools_media_manager.yaml` and `dojotools_music_assistant.yaml`, then reload scripts.
