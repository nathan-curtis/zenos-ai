# Taskmaster — KFC Guide

> **2027.1.0:** (dojotools 1.3.6) with `backend: crm`, `task_complete` works on the CRM tasks list (labeled `crm_tasks`, or `crm_config.tasks_label`) and completes by `task_id` when no item is given. CRM rows in `task_list` carry `list_name`.

> **dojotools 1.3.3** (1.3.3: `catch_up` reads each date change's answer and stops at the first one that is not a success, reporting `status: error` with the To Do error, what failed and what was not attempted, instead of `applied: true` regardless. `task_create` and `task_complete` on the To Do tier now return To Do's own error, message and next step instead of a bare error, and `task_create ensure=true` stops with `read_unconfirmed`, writing nothing, when it cannot read the list. 1.3.1: `almanac` reads only the calendars that are available, and lists the ones it couldn't read under `unreadable_calendars` with a note that their events are unknown, not empty. 1.3.0, 1.3.0: `task_create ensure=true` on the To Do tier reads the list first and returns an open item with the same title, `existing: true`, instead of creating another; a completed item doesn't block a new one. 1.2.1, 1.2.0, 1.2.1: three more decision questions and scheduled support; with To Do missing, `briefing` and `catch_up` say so. 1.0.0: `task_create` only creates or ensures; 0.13.0: `task_label`) | ZenOS-AI 2026.12.0. 0.12.0: a service-desk ticket or a Grocy task only when asked; ordinary tasks go to To Do. 0.11.0: an Oracle decision host; see [Decisions (KF6.5)](#decisions-kf65).

> **Meds have their own summary (0.9.0).** `briefing` takes `case`: `household` (everything but medications), `medications` (only medications), or none (everything, as before). The `taskmaster` summary seeds `household`, and the new `taskmaster_meds` summary seeds `medications`, which carries the read cert `zenos.health.read`. Bare `briefing` is no longer a seed mode; a summary that still seeds it keeps working, mapped to `briefing:household` through Taskmaster's `seed_aliases` (0.9.1), with a one-time notice saying so. Under `seed_cert_mode` enforce, meds reach a background summary only while that cert is granted with stage `s`.

Taskmaster is ZenOS-AI's cross-backend task orchestration layer: household chores, tickets, calendar, and medications, urgency-scored and surfaced through one briefing call. As of 2026.8.0 it's a full dojotools script (`zen_dojotools_taskmaster`) with real modes, self-registering via KF5 — not a label-driven Ninja Summarizer component like earlier KF4 versions. If you're looking for the old conductor-pattern / label-graph docs, that architecture no longer exists; this page describes the current tool.

---

> **Response envelope (2026.10.0):** `zen_dojotools_taskmaster` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Progressive Enhancement

Taskmaster does **not** merge Radar, Inventory, CRM, and To Do into one data model — each backend keeps its native shape. It picks the best available backend at creation time and fans out reads across whichever backends are configured:

| Tier | Backend | When it's used |
|------|---------|-----------------|
| Base | O365 To Do (`zen_dojotools_todo`) | Always available — every household gets this with zero config. The list is the one you name with `list_name`, else the To Do list labeled `taskmaster_default`, else the first list labeled `taskmaster` (sorted). |
| + Radar | Zammad service desk (`zen_dojotools_servicedesk`) | Only when the caller passes `backend: radar`: problems with the house, system work and exceptions, tracked with lifecycle and triage. |
| + Inventory | Grocy (`zen_dojotools_inventory`) | When configured, chore-shaped recurring tasks upgrade to Grocy chores/tasks tied to product/location/stock. A chore is a persistent recurring *definition*: Taskmaster looks it up by name and creates it only if it's missing. |
| + CRM | Rolodex/Twenty (`zen_dojotools_rolodex`) | Explicit contact/company context always wins the routing decision, regardless of shape. |

`task_create` creates or ensures, and never marks work done: a chore that already exists is returned as it is (`existing: true`). Record work as done with `task_complete`. The optional `task_label` (for example `maintenance` or `medication`) picks the To Do list labeled `taskmaster` plus that label; with no match, or with `list_name`, it behaves as without it.

Routing at creation time: explicit contact or company → chore-shaped → `backend: radar` (a Radar ticket) → `backend: inventory` (a plain Grocy task) → the To Do list found by label. Configuring Radar or Grocy no longer turns ordinary tasks into tickets or Grocy tasks (0.12.0). The urgency handler and the Rolodex service requests ask for Radar explicitly.

Taskmaster self-registers with the Lens Bus (same pattern as `zen_dojotools_inventory`), so `task_evidence` surfaces anywhere Lens Bus queries already run.

---

## Modes

| Mode | Description |
|------|-------------|
| `briefing` | The scheduled seed — urgency-scored household briefing. Fires on `quarter_hour` + occupancy-change triggers via KF6 self-registration, 60-minute emission cooldown, 180s delay so it doesn't crowd every other component firing on the raw `quarter_hour` tick. Conductor items (Friday's own schedule-driven task list) surface first, then everything else from `task_list`, scored by shape (medication classification/PRN/date rules for todo+crm, chore due-status for inventory, priority passthrough for radar). Also returns a `context` block of real (not LLM-guessed) situational signals — see [Context Block](#context-block) below. |
| `almanac` | On-demand "what does today look like" — meal plan (`zen_dojotools_kitchen mode=run case=mealplan_today`), appointments (`zen_dojotools_rolodex mode=appointments_list`), plus a meal/appointment collision flag. Informational only, never blocking. |
| `stale_review` | Filters `briefing`'s own scoring to urgency ≥ 2, sorted highest-first. Suppresses Radar tickets triaged `radar_rank_backlog` regardless of raw priority — those are intentionally deprioritized, not stale in the "forgotten" sense. |
| `facilities_brief` | Building-super/housekeeping-lead view. Reads live kata cabinet entries for physical-plant components directly (`electrical` and `water` from the [Plant codexes](../components/plant_manager.md#the-plant-codexes) since 0.10.2, `hot_tub_manager`, `garage_freezer_thermal_model`, `dishwasher_manager`, `laundry_manager`) — no re-query — surfaces only urgency ≥ 2. Plus open Radar tickets tagged to a physical area and the house-wide chore backlog. |
| `task_create` | Create a task. Routes to the best available backend per the priority chain above. Requires the `zenos.comms.pii_disclosure` certification (level 1) as of 2026-09-10 (#10390) — see the [Security Certification Manual](../getting_started/security_certification_manual.md). |
| `task_list` | List tasks across whichever backends are configured. The data `briefing` and `stale_review` build on. |
| `task_complete` | Mark a task complete on whichever backend it lives on. With `backend: inventory` it needs `inventory_kind` (`task` or `chore`, as `task_create` or `task_list` returned it): Grocy numbers tasks and chores separately, so without the kind nothing is written (0.12.1). |
| `tier_status` | Reports which backends (Radar/Inventory/CRM) are actually configured right now, via each backend's own `tool_manifest`. |
| `setup` | Self-provisioning audit + fix — checks whether `zen_kfc_provider` label is applied (bootstrap_kfc discovery) and whether Taskmaster is on the summarizer seed whitelist (live briefing seed vs. index-fallback path). Both checked live, both fixed automatically unless `dry_run=true`. Same shape as `zen_dojotools_autovac mode=setup`. |
| `help` | Standard mode/field listing. |
| `register` / `unregister` | Lens Bus provider registration lifecycle. |
| `tool_manifest` | Standard manifest response. |
| `kfc_manifest` | KF6 self-registration payload — the `component_instructions` prompt text that ships with the KFC (see [KF6 Pattern](../scripts/zen_kf6_pattern_readme.md)). |

---

## Context Block

`briefing`'s response includes a `context` block of real, ground-truth situational signals — never LLM-guessed:

| Field | Source |
|-------|--------|
| `home_mode` / `is_away` | the `zen_home_mode`-labeled entity |
| `is_weekday` | Calendar |
| `quiet_hours_active` / `work_hours_active` | the `zen_quiet_hours` / `zen_work_hours`-labeled binary sensors |
| `guest_present` / `guest_note` | Manual flags + Rolodex `stays_list` for today |
| `upcoming_appointments` | Rolodex `appointments_list` |
| `prep_schedule` | `zen_dojotools_kitchen mode=run case=prep_brief` for today — scheduled `[PREP:N]`-tagged dishes sorted by `start_by`, plus `unscheduled_count`. Wired in 2026.8.0 so Kitchen's prep timing is proactive on Taskmaster's existing trigger, not pull-only. |
| `weather.outdoor_ok` | From the Weather tool when installed, else the entity labeled `main_weather` (then `zen_weather`, then the first `weather.*`); `false` when the condition now is rain, snow or storm. With the Weather tool, `weather` also carries `source`, `unit`, `temp_high`, `temp_low`, `urgency` and `hazards[]`. |

Consumer guidance (baked into the KFC's own `component_instructions`): use `context.prep_schedule.scheduled` entries whose `start_by` is within the next hour (or already past) as a real "start cooking now" signal, not background noise. `unscheduled_count` is informational only. `weather.outdoor_ok == false` means note outdoor chores as weather-blocked, not urgent.

---

## Deterministic Scoring

Scoring is rule-based, not LLM-guessed. Can be disabled via household cabinet key `taskmaster_scoring_enabled` (default `true`) — when off, items return unscored.

### MED HARD CAPS

> **HARD CAP — no override path.** Medications are not life-safety events. A missed dose is a reminder, not an emergency. **Medications never rank above urgency 3, for any reason.** This is enforced structurally in the tool, restated in the KFC's own prompt as defense-in-depth, and restated here as the source of truth. Medication classification (SUPPLEMENT/STANDARD/CLINICAL/BIOLOGIC) can be overridden per-title via household cabinet key `medication_classifications`.

### Chore Scoring

Active anomaly with no due date (e.g. equipment alerts) → urgency 3. Overdue 1–3 days → 2. Overdue 4–7 days → 3. Due today → 1–2 (inform, don't alarm). Due in future → 0–1, don't surface unless asked. Stale (>30 days) → ambient only, max urgency 1, surface count only.

### PRN / Optional Tasks

Tasks flagged "if needed"/"as needed"/PRN/optional never count toward `action_required` or urgency escalation — urgency contribution is 0, regardless of how overdue they are.

---

## Adding Task Lists

Any todo entity tagged with `taskmaster` + a domain label (`daily`, `weekly`, `tasks`) is picked up by the underlying backend readers — no drawer edit, no code change required. Tag the entity in HA's entity registry and it's included on the next `task_list`/`briefing` call.

---

## Decisions (KF6.5)

Taskmaster is a host for [Oracle](../scripts/zen_dojotools_oracle_readme.md), the decision service (KF6.5 preview, off until the operator turns decision mode on). The bind runs `briefing case=household` (a parallel self-call). **Medications are never bound**: the household briefing is the only evidence, so a decision can't see them.

| Template | Asks (and what's settled without a model) | Outcomes | Input |
|---|---|---|---|
| `overdue_relevance` | Is one task (subject= its id or exact title) still relevant, or likely stale? The evidence is that task, its same-titled copies and the household context. Advice only: nothing is completed or removed. | `relevant` / `likely_stale` | `subject=` required |
| `interrupt_now` | Interrupt the household now about a task, or wait for the next briefing? subject= one task, else the items at urgency 3 or more. Urgency 4 or more is now, quiet hours or night is next_briefing and nothing to raise is next_briefing, all without a model. Never medications. | `now` / `next_briefing` (a choice) | `subject=` optional |
| `task_grouping` | Are there open tasks worth doing in one go? Tasks sharing a category or a title word are offered as groups (`observed`); no shared group is `separate` without a model. Never medications. | `group` / `separate` | none |
| `reminder_moment` | When is a good moment to remind about one task? Urgency 4 or more is `now`, and an undated task under urgency 3 waits for the next briefing, without a model. No reminder is set. | `now` / `this_evening` / `tomorrow_morning` / `next_briefing` (a choice) | `subject=` required |
| `schedule_conflict` | Do upcoming appointments clash with tasks due today or tomorrow? No appointments or nothing due is `clear`, without a model. | `conflict` / `clear` | none |

Every template's model question is one `noul` at 0.6 and 0.35 unless the table says it's a choice (the chosen option wins at 0.5 or more). Anything in between, or a missing reading, is `insufficient_evidence`, never a confident answer. Each answer is advice: nothing is changed by a decision.

**Certs:** `zenos.decision.use`, `zenos.decision.component.taskmaster` (level 1, declared in the tool's `tool_manifest`) and no seed cert (the household briefing has none), plus the operator's decision switch. Decide through [Oracle](../scripts/zen_dojotools_oracle_readme.md): `zen_dojotools_oracle mode=decide host=taskmaster decision_template=<id>`.

`overdue_relevance` takes a task id or its exact title; its same-titled copies are part of the evidence. It never completes or removes anything.

---
## Related

- [Kitchen / Mealie](../plugins/mealie.md) — `prep_brief` feeds Taskmaster's `context.prep_schedule`.
- [KF6 Self-Registration Pattern](../scripts/zen_kf6_pattern_readme.md) — how Taskmaster registers itself without a manual Scribe authoring step.

---

*ZenOS-AI dojotools 0.3.0 — 2026.8.1 (patch on 'Chef')*
