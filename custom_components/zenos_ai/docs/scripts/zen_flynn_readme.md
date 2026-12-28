# Flynn — Stepgate Sentinel & Bootstrap Engine — 5.7.0

> **2027.1.0 (5.7.0):** the Stepgate Sentinel runs CertAdmin `expiry_check` once a day from 09:00.

> **2026.12.0 (5.6.0):** the Stepgate Sentinel asks CertAdmin for certificate maintenance once per boot census, after each new cert index build, and at least daily. It always applies and never extends or revives a grant; the result is saved in the scratchpad cabinet key `_cert_maint_report`. No new automation. See [expiry, renewal and maintenance](../getting_started/security_certification_manual.md#68-expiry-renewal-and-maintenance). Flynn OOBE 5.6.0 no longer asks for the retired parity bundle: `complete` asks once per stock bundle that holds a missing cert.

> **2026.12.0 (5.5.1):** a reset or restored install registers its components on its own. Flynn creates the `zen_kfc_provider` label with the others (it never did, so after a reset nothing could label a component provider and Oracle, Scribe and the summaries found none), and the component seed also runs when no script carries that label.

> **2026.12.0 (5.5.0):** optional automatic Cortex upgrades. See [Cortex currency](#cortex-currency).

> **2026.12.0 (5.4.9 to 5.4.11):** the three summarizer kill switches and the decision switch (`input_boolean.zen_decision_enabled`) carry `zen_system` and `zen_never_expose`, so Ectoplasm refuses to expose them and Flynn keeps them unexposed: operator-only, with no agent path. Flynn creates `zen_never_expose` if it's missing. On `ha_start`, an install where every gate is green now runs `flynn_assign_labels` before it exits, so default helper labels added in a release reach a healthy install too.

> **2026.12.0 (5.4.8):** the boot warmup force (a full-fleet `summary_force` 30 s after start) is gone. Start-up already runs the rollup, and the Scheduler's [cold start](zen_dojotools_scheduler_readme.md#cold-start) fills any component with no kata.

> **2026.12.0 (5.4.7):** each mounted history cabinet gets its `history` root drawer, the drawer the parent's history mount points at. It was never created, so `fleet` showed the history mounts as broken. A missing root counts as history work, so an existing install gets it on the next pass.

> **2026.11.1 (5.4.2 to 5.4.6):** the Sentinel's boot calls into identity (household and family membership, partner links, the identity manifest, the ACL migration, the cert cache refresh and the persona name write) go through its own admin door, [`zen_admintools_identity_writer`](zen_admintools_identity_writer_readme.md), not the agent-facing Identity tool, so gating Identity can't stop a boot. Flynn starts the KFC bootstrap (found by its automation id, so a fresh install's entity name doesn't matter) once the Dojo cabinet is online and holds no component, so a fresh or reset install needn't wait until 00:01 for its components. If none appear, run `zen_dojotools_manifest mode=bootstrap_kfc`.

> **2026.11.0:** Flynn 5.4.0 adds the automation "Flynn: Admin plane guard": at start, hourly at :07, and on `zen_admin_plane_guard` (or a `zen_event` of kind `admin_plane_guard`) it unexposes the admin plane from Assist, Alexa and Google through Spook. Mode `all` (no drawer, the default) covers every `script.zen_admintools_*`; `listed` (a test server, set in the system cabinet's `admin_plane_guard` drawer) covers only its `entities`. `prompt_loader` and anything labeled `zen_never_expose` are always covered. OOBE 5.4.1: a first-time `complete` writes `seed_cert_mode` enforce, so a fresh install starts locked, and asks for whatever `zenos_agent_parity` is missing (stages `ise`). See [The admin plane](../getting_started/security_certification_manual.md#67-the-admin-plane).

*ZenOS-AI's boot guard, initializer, and onboarding driver*

---

## Overview

Flynn is the first thing that runs and the last line of defense before ZenOS-AI hands off to Friday.

On every HA startup — and whenever a health sensor changes state — Flynn walks through a **sequential stepgate sequence**. Each gate checks one precondition. If it passes, Flynn advances. If it fails, Flynn repairs what it can, notifies you, and stops. The next health sensor update re-engages the sequence.

Flynn also drives **OOBE** — the first-boot configuration flow that names your AI, seeds your household profile, and stamps the system ready.

Nothing inside ZenOS-AI runs until Flynn says it can.

---

## What Flynn Monitors

Flynn re-runs any time these sensors change state:

| Sensor | What It Watches |
|---|---|
| `sensor.zen_label_health` | Required labels exist and are assigned to entities |
| `sensor.zen_cabinet_health` | Required cabinet entities are present and initialized |
| `sensor.zen_monastery_health` | Schema templates + cabinet content are seeded |

States that re-engage Flynn: `critical`, `error`, `warn`, `ok`

Flynn also re-runs on these events:

| Event | When |
|---|---|
| `zen_event kind: warmup_expired` | 5 min after `ha_start` — warmup window closed, re-evaluate all gates |
| `zen_event kind: cabinet_mounted` | Cabinet mounted — gate 2.5 may now clear |
| `zen_event kind: cabinet_dismounted` | Cabinet dismounted — gate 2.5 may re-engage |

The `warmup_expired` event is fired by `automation.zen_warmup_timer` (also in `flynn.yaml`). It guarantees the warmup gate-down is a real signal, not a side-effect of monastery settling. If monastery never settles (real problem), Flynn will catch it at the 5-min mark rather than leaving sensors stuck at `warmup` indefinitely.

---

## Early Exit

Flynn skips all gates and exits immediately if **all** of the following are true:

- `binary_sensor.flynn_system_ready` is `on`
- All health sensors are `ok` (monastery and cabinet may be `warn` — both are non-blocking)
- OOBE is not pending
- Both `kfc_template` (Dojo) and `zen_template` (Kata) are already seeded
- No cabinets are in `init` state (checked directly via `slot_to_default_entity` — not the health rollup)
- Gate 3 has genuinely completed bootstrap at least once (`flynn_bootstrap_state.completed` — see Gate 3 below)

The init-state check is evaluated separately from `zen_cabinet_health`. Optional cabinet slots can appear healthy in the rollup even when their underlying entity is still in `init`. Flynn reads `slot_to_default_entity` directly to catch this case.

**The bootstrap-completed check matters here specifically, not just in Gate 3.** This early exit is health-rollup-only — it has no awareness of Gate 3's own re-entry condition on its own. On an already-healthy system (`monastery: ok`, the normal case for anything long-running), this exit fired on every single sentinel tick with no way for Gate 3 to ever be reached — meaning a system that had genuinely never completed bootstrap once could sit "ready" forever without ever actually finishing onboarding. The bootstrap-completed value is computed once here and reused (not recomputed) in Gate 3.

If the system is already clean and stable, Flynn steps aside.

---

## The Stepgate Sequence

### Gate 0 — Label Creation

**Trigger:** `sensor.zen_label_health == critical`

Labels don't exist yet. Flynn creates the required labels that are missing, with `homeassistant.create_label` directly rather than through the cert-gated labels tool (Flynn runs in admin trustspace, mid-bootstrap, and never waits on a certification), then fires a persistent notification telling you to restart HA. Label creation requires a restart to take effect.

**What you'll see:** Notification — *"Labels Created — Restart Required"*

**What to do:** Restart Home Assistant.

---

### Gate 1 — Label Assignment

**Trigger:** `sensor.zen_label_health == warn`

Labels exist but aren't assigned to the right cabinet entities. Flynn calls `script.flynn_assign_labels` to wire each cabinet sensor to its required labels. Step 0 first creates every label the script is about to assign that doesn't exist yet (expansion cabinet slot labels, health labels, the default helper labels), so one missing label can't stop the rest. Then five passes:

1. All slot entities → `zen_cabinet` parent label
2. Each slot → its specific slot label (e.g., `zen_dojo_cabinet`, `zen_kata_cabinet`)
3. Broad labels → default household, family, user, AI user cabinet entities
4. Static health sensors → their health labels (`zen_health`, `system_status`, …)
5. Default helper labels → ZenOS's own helpers, only for a label no entity carries yet:

| Label | Default entity |
|---|---|
| `zen_home_mode` | `input_select.zen_home_mode`, `sensor.zen_home_mode` |
| `zen_quiet_hours` | `binary_sensor.zen_quiet_hours` |
| `zen_work_hours` | `binary_sensor.zen_work_hours` |
| `zen_image_task` | `input_text.zenos_image_task` |
| `zen_display_surface` | `sensor.zen_display_surface_state` |

Moving one of these labels to another entity overrides the default, and Flynn leaves it there.

Once complete, Flynn stops and waits for `zen_label_health` to update.

**Every pass after Gates 0–1** also runs `script.flynn_assign_labels`, so an install whose cabinet labels are already assigned (an upgrade never enters Gate 1) still gets the Step 5 defaults. Every step is idempotent.

**Event fired:** `flynn_stepgate_event` (gate: 1, action: labels_assigned)

---

### Gate 2 — Cabinet Initialization

**Trigger:** `sensor.zen_cabinet_health` is not `ok`

Gate 2 behavior depends on the severity of the cabinet health state. Three cases:

**Case A — `error` or `critical` (hard stop, virgin-vs-broken checked)**

`zen_cabinet_health`'s rolled-up state uses a priority order (`missing_req > invalid_req > unhealthy_req`), so a `critical` reading alone doesn't tell you whether every affected slot is safe (not yet bootstrapped — missing label, or state `init`/blank/`absent`) or whether a *different* slot is genuinely broken (concrete state on an existing label) behind that higher-priority reading. Flynn checks every required slot individually before deciding to hard-stop: if **every** problematic slot is either genuinely virgin (`init`, blank, `unknown`, or `absent` — `absent` means no entity is tagged with that slot's label at all, the safest possible state) or its label doesn't exist in HA yet, Flynn does not hard-stop — those are handled by the normal bootstrap gates (Gate 0, Gate 2.1) instead. The hard stop fires only when at least one required slot has a concrete state (`online_mounted`, `online_unmounted`, `Variables`, anything non-virgin) **and** an existing label — that combination can't be explained by "not bootstrapped yet." When it fires, Flynn sends a persistent notification ("Cabinet Check Needed") and stops. Operator action required.

**What to do:** Open a conversation and say "initialize my cabinets", or run `script.zen_admintools_cabinetadmin` with `mode: init` directly. Check `sensor.zen_cabinet_health` → `missing_cabinets` to see which slots are affected.

**Case B — `warn`, outside warmup window, not `ha_start` (notify + continue)**

Legacy schema detected — one or more cabinets are on the pre-4.5 schema (state: `Variables`). The system is **fully operational**. Flynn fires a non-urgent notification ("Cabinet Upgrade Available") and continues — no stop.

**What to do:** When convenient, open a conversation and say "upgrade my cabinets". No urgency — nothing is broken.

**Case C — `warn`, inside warmup window OR triggered by `ha_start` (log only, continue)**

Same legacy schema condition but detected during the boot warmup window (≤5 min after last boot) or on `ha_start`. Flynn logs it and **continues** — no notification, no stop. The warmup window exists to avoid notification noise on normal restarts.

Cabinet types Flynn can initialize on demand (Case A):

```
system, dojo, kata, default_household, default_family,
default_user, default_ai_user, history, index
```

**Event fired:** `flynn_stepgate_event` (gate: 2, action: cabinets_initialized) — Case A only.

---

### Gate 2.1 — Virgin Cabinet Auto-Init

**Trigger:** One or more cabinets in `init` state, post-warmup, not `ha_start`

Detects cabinets that are present but genuinely uninitialized — `state=init` with no VolumeInfo. These are virgin cabinets: the sensor has evaluated at least once and found nothing. Flynn calls `script.flynn_initialize_cabinets` to bootstrap them.

**Through the factory (5.3.4).** `flynn_initialize_cabinets` stamps each cabinet with `zen_admintools_cabinetadmin_factory` directly, after the same virgin test cabinet admin's `init` uses; a cabinet with leftover data still raises the manual-init notice. Flynn never calls a gated tool: `init` is gated through identity, and on a fresh install the identity policy it reads isn't written yet, so before 5.3.4 every init was refused. Each cabinet's answer is logged.

**The FileCabinet lock (5.3.3).** When Flynn stamps the system cabinet, which happens only on a fresh install or after `reset_all`, it writes `fc_acl_mode` as `{mode: audit, arm_on_acl_v2: true}`. Identity's `acl_migrate` turns it to enforce once ACL v2 is applied. An upgraded install never gets an armed drawer and stays in audit.

**The vault.** The vault is a required system cabinet. Flynn's label gate labels it, and Gate 2.1 initializes it as "Vault Cabinet" on the first pass after warmup (not on the `ha_start` pass). Gate 2.1 also initializes a vault that was never written (state `unknown`, no `variables`): before 2026.11.0 every vault write was dropped, so an existing install's vault never left `unknown`.

**Why this gate exists:** `zen_cabinet_health` rolls up optional slots as healthy even when their underlying entity is still in `init`. New installs were deadlocking — present-but-uninitialized cabinets never appeared in `missing_cabinets`, so Gate 2 never saw them, and nothing ever called cabinetadmin. Gate 2.1 catches them by reading `slot_to_default_entity` directly and checking entity state.

**Safety guards:**
- **Warmup / `ha_start` skip** — during the boot warmup window, the recorder may not have restored variables yet. A live cabinet can transiently show `state=init` before its first re-evaluation completes. Gate 2.1 is skipped entirely until warmup expires. After that, `init` = genuinely virgin.
- **GUID gate** — `flynn_initialize_cabinets` checks VolumeInfo before touching any cabinet. Any cabinet that already has data is silently skipped. Live data is never at risk.

**What you'll see:** No notification — this is silent infrastructure. Cabinets self-initialize and Flynn continues to Gate 3.

**Event fired:** Handled internally by `script.flynn_initialize_cabinets`.

**History cabinet mount lifecycle (2026.7.1):** Gate 2.1's re-init trigger now also fires when any of the 4 history cabinets (`default_household_history`, `default_family_history`, `default_user_history`, `default_ai_user_history`) is `online_unmounted` — mounted but not yet wired to its parent cabinet's `history` mount point. When that happens, Flynn: waits for the cabinet's state to stabilize (bounded `wait_template`s, each with `continue_on_timeout: true`), calls `mount_cabinet`, extracts the mounted cabinet's GUID from its `VolumeInfo` (guarded against the value being a JSON string vs. an already-parsed mapping), then calls `set_mount` to wire that GUID into the parent's `history` mount point — skipping if already wired. If a cabinet has residue data that blocks auto-init (`reason: rearm_required`), Flynn posts a persistent notification asking a human to run `repair_volumeinfo` or `hammer` manually rather than guessing. This whole path degrades gracefully (`continue_on_error: true` throughout) rather than blocking boot — a stuck history cabinet delays its own mount wiring, not the rest of the system, and Gate 2.1 re-evaluates it on the same 5-minute Stepgate Sentinel cadence as everything else (see [Troubleshooting](#troubleshooting) below), not a tight retry loop.

---

### Gate 2.2 — Cert Catalog Cache

After warmup, each pass asks Identity (`cert_cache_refresh`) to rebuild the cert catalog cache in the vault. Fire and forget: Identity skips a fresh copy, and skips it entirely with no vault. It runs ahead of the all-green early exit, so a healthy system keeps its cache fresh.

---

### Gate 3 — Schema Seeding + Content Bootstrap

**Trigger:** `sensor.zen_monastery_health` is not fully settled, OR schema templates are missing

Gate 3 has three distinct sub-steps:

#### 3a — Resolver Stability Check

Before doing anything, Flynn checks that the three cabinet resolver sensors have settled:

- `sensor.zen_dojo_cabinet_resolved`
- `sensor.zen_kata_cabinet_resolved`
- `sensor.zen_system_cabinet_resolved`

If any resolver is `unknown`, `unavailable`, or empty — Flynn waits. Label assignment from Gate 1 needs time to propagate.

#### 3b — Schema Seed (always runs)

Regardless of monastery health state, Flynn checks whether:
- Dojo cabinet has a `kfc_template` drawer
- Kata cabinet has a `zen_template` drawer

If either is missing, Flynn calls `zen_admintools_reset_template` with `mode: reset` to press the templates. This is infrastructure — it runs on every boot if needed and is fully idempotent. (Before 5.3.2 Flynn called it with no mode, and a bare call to any `zen_*` script answers help, so a fresh install never got its templates and Flynn retried every pass.)

#### 3c — Content Bootstrap (critical or disabled)

If `zen_monastery_health` is `critical` **or** `disabled`, **or `flynn_bootstrap_state.completed` isn't set**, Flynn calls `script.flynn_bootstrap_content` with your configured helper values:

**Why a third, independent condition:** `monastery_health` alone can't catch every never-bootstrapped system — one that reached `warn` before `flynn_bootstrap_content` ever ran once (e.g. summarizers flipped on mid-onboarding) falls permanently outside the `['critical', 'disabled']` check, with no path back in. `flynn_bootstrap_state` is a durable household-cabinet drawer (`{completed, completed_at, gate_version}`, same idiom as `flynn_active_notification`) stamped only after a fresh read-back confirms both the household name and the AI essence identity name are real — never optimistically, so a silently-failed sub-write doesn't get marked done. This is an **OR** against the existing `monastery_health` check, not a replacement — both re-entry paths stay live.

`disabled` (summarizers off via the `zen_summarizers_enabled` kill-switch) is included alongside `critical` — the monastery sensor's own priority check resolves to `disabled` before it ever evaluates content freshness, so `monastery_health` can never reach `critical` while summarizers are off. Summarizer/pipeline health has nothing to do with whether a household/family/user/ai_user identity exists yet; without `disabled` here, a fresh deploy with summarizers left at their shipped-off default silently never provisions an identity at all. `flynn_bootstrap_content`'s writes are all self-guarded (see steps below), so calling it on an already-provisioned system is a safe no-op.

- `input_text.zenos_conversation_agent`
- `input_text.zenos_household_name`
- `input_text.zenos_primary_user`
- `input_text.zenos_persona_name`

> `warn` state = degraded but functional. Schema seed runs (3b), content bootstrap does not. System continues.

**After bootstrap:** Flynn only stops the automation run when `monastery_health == 'critical'` — `critical` is transient (resolves once content genuinely gets created), so stopping to re-evaluate fresh next cycle is correct. `disabled` is permanent as long as summarizers stay off, so a `disabled` run calls `flynn_bootstrap_content` (cheap, idempotent, all writes self-guarded) and then **falls through to Gate 3.5** in the same run, instead of stopping. Getting this wrong meant every sentinel cycle called bootstrap then immediately stopped, so Gate 3.5 (OOBE) could never run at all while summarizers were off.

**Bootstrap does the following:**

1. **Picks and validates the conversation agent**: with the helper empty, Flynn writes the one agent labelled `zenos_conversation_agent` (on several he picks none); with no label, the only conversation entity besides `conversation.home_assistant`. A missing or unavailable agent stops with a notification (`unknown` only means nobody has talked to it yet, and is fine). Nothing else proceeds without an agent.
2. **Auto-resolves AI task entity** — reads `input_text.zenos_ai_task_entity`. Only entities that can generate data count. One: picked. Several: the one from the conversation agent's own integration, if it has exactly one. Zero found = non-fatal (summarizer degrades gracefully). When no decision evaluator is chosen yet (no `zen_decision_evaluator` label, no `evaluate_entity_id` key) and exactly one `ai_task` can evaluate, Flynn pins it in `zen_decision_config`. Decision mode itself is not switched on.
3. **Fills the reasoning task**: with `input_text.zenos_reasoning_task` empty, Flynn writes the same data `ai_task` (never the decision one). A conversation entity left there by an older Flynn is replaced.
4. **Seeds household name** — write to `_household_name` drawer with `force_action: true`. This is a reserved (underscore-prefixed) FileCabinet key — those require `force_action: true` unconditionally; `force_action: false` doesn't mean "only write if empty," it means the write is rejected outright, every time. (This drawer had never once persisted on any install until this was corrected — `input_text.zenos_household_name` is the single source of truth, so writing it here on every gate cycle is idempotent sync, not an overwrite risk.)
5. **Seeds AI persona essence** — writes default legacy-schema essence with `identity.name = 'your AI'` as placeholder (non-destructive — skips if drawer already exists). Three-layer cabinets already have a real name stamped at mint; this step is a no-op for them.
6. **Seeds schema templates** — calls `reset_template` if either template drawer is missing.
7. **Loads prompt substrate** — calls `zen_admintools_zenos_prompt_loader` (Cortex, Directives, Purpose).
8. **Wires default family graph** *(4.5.6)* — calls `household_add_family` for the default family cabinet, then `family_add_member` for the default user and AI user. All three calls are guarded (skips if cabinet unavailable) and idempotent (no-op if already wired). Closes a gap where cold builds left the default family as an orphan in the identity graph. Every identity setup call passes `force_action`, so a household or family still on the old ACL schema is upgraded first instead of refused.
9. **Migrates ACLs** — runs identity `acl_migrate` with `dry_run: false` after the VolumeInfo stamps: every cabinet's VolumeInfo to the ACL v2 record and its class, with bad identity data fixed. Skipped while the system cabinet's `acl_schema` stamp is current, so script reloads don't re-run it. The migration is mandatory (identity setup needs ACL v2), so an existing install migrates the next time this bootstrap runs.
10. **Seeds home mode timers** *(4.5.6)* — each `input_datetime` schedule anchor and quiet/work bounds helper is individually checked and seeded to its default time if still bare (`''`, `unknown`, or `unavailable`). Each timer has its own guard — partially-configured installs are safe.
11. **Flags completion** — calls `flynn_unified_engine` with `action_type: flag_complete`.
12. **Stamps `flynn_bootstrap_state`** — only after a fresh read-back confirms `_household_name` and the AI essence identity name are both real (not `''`/`unknown`/`unavailable`/the `'your AI'` placeholder). A backfill on any install that predates this drawer: every system re-enters Gate 3 once on the next Stepgate tick, runs through idempotently (no-op on an already-good install), and gets tagged retroactively.

**Event fired:** `flynn_stepgate_event` (gate: 3, action: bootstrap_complete)

---

### Gate 3.5 — OOBE

Runs after Gate 3, with a 10-second delay to let Gate 3 writes settle.

**OOBE is pending when:**
- The AI user cabinet's persona name resolves to `''` or `'your AI'` — checked via `essence_probe()` which handles both legacy (`identity.name`) and three-layer (`jacket.name`) schemas
- AND no `_oobe_complete` flag exists in the cabinet

**Pending name values:** `''`, `'your AI'`, `'unknown'` (all treated as placeholder — system will prompt for a real name)

Three cases:

| Situation | What Flynn Does |
|---|---|
| Input helper has a name + cabinet has placeholder | Writes persona name to essence. Dismisses notification. |
| Input helper is empty + cabinet has placeholder | Creates "Flynn: Ready when you are. Come say hello" notification. Directs to conversation or Agent Builder. |
| Cabinet already has a real name OR `_oobe_complete` flag | Dismisses any pending OOBE notification. Nothing to do. |

The fastest path through OOBE: set `input_text.zenos_persona_name` in Settings → Helpers, then restart or let Flynn re-run. Flynn will write the name and clear the gate.

The conversational path: start chatting with your AI agent — Flynn's Agent Builder (mode: oobe) walks through the Q&A setup interactively.

**Onboarded is not approved.** An agent that finished onboarding but doesn't hold `zenos.agent.basic` (its backstage pass) gets one "Flynn: Just waiting on your OK" notification. It is recorded in `flynn_active_notification`, so a 5-minute pass doesn't raise it again, and it clears once the pass is granted. Flynn never asks for the approval itself: the agent keeps answering as itself, and its gated tools point it at `zen_flynn_oobe mode=run`, which asks you.

**One notice per gate.** `flynn_active_notification` is cleared only by the gate whose notice it holds. The labels gate and the content bootstrap used to wipe it every pass, so Gate 3.5 raised its notice again every pass and Gate 4's note lasted one pass.

---

### Gate 4 — System Ready

**Trigger:** All health sensors green + OOBE complete + monastery and agent health confirmed

Fires **once on transition** (not on subsequent green re-runs). Before creating the notification, Flynn verifies that `zen_monastery_health` is `ok` or `warn` and `zen_agent_health` is `ok`, `warn` or `restricted` (onboarded, with something held back by a cert; Flynn 5.4.1), and that no init-state cabinets remain. Reaching Gate 4 is necessary but not sufficient — all three conditions must hold.

Creates a persistent notification:

> *"ZenOS-AI: System Ready — Everything's looking good. All gates green. Handing off to the real talent."*

---

## Cortex currency

*(5.5.0)* Flynn checks whether the installed Cortex is older than the one bundled with the release, in the Stepgate's maintenance lane (never during warm-up or the `ha_start` pass). It asks the Prompt Loader's read-only `mode=versions`.

| Switch | Installed Cortex is behind |
|---|---|
| `input_boolean.zen_cortex_auto_upgrade` **off** (the default on a new install) | One Settings > Repairs item, "ZenOS: a newer Cortex is available", naming both versions and how to upgrade: run the Prompt Loader as the operator with `mode=load cortex_version=latest`, or turn the switch on. |
| **on** | Flynn loads the bundled Cortex itself, at most once an hour. The repair clears once a later read shows the installed Cortex current. |

- The switch is operator only (`zen_system`, `zen_never_expose`), so no agent tool can expose or change it, and it keeps its setting across restarts.
- It never downgrades: a newer or hand-picked Cortex is left alone. Missing, unreadable or inconsistent Cortex data is reported, never treated as older.
- Flynn's first-run content step no longer reloads the Cortex over one that is already installed.
- Flynn labels new helpers at Home Assistant start. After a plain reload, rather than a restart, the new switch can be unlabelled until the next start.

## Agent Builder (`script.flynn_build_agent`)

An interactive configuration tool for setting up the system through conversation. **MCP-exposed.**

| Mode | What It Does |
|---|---|
| `help` | Returns setup instructions and current state. Auto-fires on first call. |
| `status` | Read-only: returns current persona name, household name, primary user. |
| `build` | Non-destructive writes: household name, persona name, primary user, family members. |
| `oobe` | Delegates to the full OOBE protocol. |

All `build` writes are non-destructive — existing values are never overwritten.

---

## Companion Selects

Four `template: select` entities provide UI-level dropdowns for the critical input helpers. Each select reads the current value of its corresponding `input_text` and writes back to it on change. The `input_text` entities remain the canonical source of truth — selects are overlay controls only.

| Select Entity | Drives | Options Source |
|---|---|---|
| `select.zenos_persona` | `input_text.zenos_persona_name` | AI user cabinet essence names |
| `select.zenos_primary_user` | `input_text.zenos_primary_user` | `person.*` with `user_id` attr (login-bound only) |
| `select.zenos_conversation_agent` | `input_text.zenos_conversation_agent` | All `conversation.*` domain entities |
| `select.zenos_ai_task` | `input_text.zenos_ai_task_entity` | All `ai_task.*` domain entities |

Options resolve dynamically at render time. The persona select only shows personas with a valid name in their essence — `unknown`, `your AI`, and empty strings are excluded. `select.zenos_primary_user` additionally excludes any person already assigned as head-of-household elsewhere — matched by person entity through Identity's `member_index`, which reads each household's ACL owner — so the dropdown never offers a person who'd need a `set_principal` takeover to become someone's HoH twice.

**Fastest setup path:** Use these selects from Settings → Helpers instead of typing entity IDs manually.

---

## Health Sensor → Gate Map

| Sensor State | Gate Triggered | Action |
|---|---|---|
| `zen_label_health: critical` | Gate 0 | Create labels, notify, stop |
| `zen_label_health: warn` | Gate 1 | Assign labels to entities |
| `zen_cabinet_health: error/critical` | Gate 2 (hard stop) | Initialize missing cabinets — operator action required |
| `zen_cabinet_health: warn` (outside warmup) | Gate 2 (non-blocking) | Schema upgrade notification — system continues |
| `zen_cabinet_health: warn` (warmup/ha_start) | Gate 2 (log only) | Logged, system continues — no notification |
| Init-state cabs detected (post-warmup) | Gate 2.1 (silent, auto) | Auto-initialize virgin cabinets via `flynn_initialize_cabinets` |
| History cabinet `online_unmounted` (post-warmup) | Gate 2.1 (silent, auto) | Mount + wire GUID into parent's `history` mount point; notifies human only if residue blocks auto-init |
| `zen_monastery_health: critical` or `disabled` | Gate 3 | Full content bootstrap |
| `zen_monastery_health: warn` | Gate 3 (partial) | Schema seed only |
| All green + monastery/agent confirmed + OOBE complete | Gate 4 | System ready notification |

---

## Troubleshooting

### Stuck at Gate 0

`zen_label_health: critical` — labels haven't been created yet, or HA hasn't restarted after creation.

**Fix:** Check for the "Labels Created" notification. Restart HA.

---

### Stuck at Gate 1

`zen_label_health: warn` — labels exist but aren't assigned. Flynn should self-resolve on the next trigger. If it doesn't:

**Check:** Developer Tools → States → `sensor.zen_label_health` attributes. Look at `required_labels` vs what's assigned.

**Manual fix:** Run `script.flynn_assign_labels` directly from Developer Tools → Services.

---

### Stuck at Gate 2: "Flynn: Hold up, I need you to look"

`zen_cabinet_health: error or critical` — one or more cabinets uninitialized or unavailable.

**Check:** `sensor.zen_cabinet_health` attributes → `missing_cabinets` list.

**Manual fix:** Run `script.zen_admintools_cabinetadmin` with `mode: init` and the specific cabinet entity.

---

### Gate 2 — Cabinet Upgrade Available notification

`zen_cabinet_health: warn` — this is **not a stuck gate**. The system is fully operational. One or more cabinets are on legacy schema (state: `Variables`).

**What to do:** Open a conversation and say "upgrade my cabinets" when convenient. Or dismiss the notification and proceed — nothing will break.

If you keep seeing this notification on every non-warmup restart, it means the cabinet hasn't been touched since the upgrade notification first appeared. The upgrade is one-way and non-destructive — data is intact.

---

### Stuck at Gate 3 — "Conversation Agent Required"

Flynn stopped in `bootstrap_content` because `input_text.zenos_conversation_agent` is empty or the entity is unavailable.

**Fix:** Settings → Helpers → use the **ZenOS: Conversation Agent** select — it shows all available `conversation.*` entities as a dropdown. Or set `zenos_conversation_agent` manually. Verify the entity is available in Developer Tools.

---

### Stuck at Gate 3: "Flynn: Which AI Task, man?"

Several data `ai_task` entities that Flynn cannot choose between, and the helper is not set.

**Fix:** Settings → Helpers → set `zenos_ai_task_entity` to the correct entity ID explicitly.

---

### OOBE Notification Won't Dismiss

`binary_sensor.flynn_system_ready` is likely still off. Check upstream health sensors — if anything is warn/error, Flynn won't reach Gate 3.5 to dismiss it.

Alternatively: set `input_text.zenos_persona_name` to your desired AI name and trigger a restart or manually run the Stepgate Sentinel.

---

### `dojo_loaded: warn` in logs

Resolver sensors haven't settled after label assignment. Flynn gates on resolver state in Gate 3a — this is expected briefly after a restart. Give it 30–60 seconds. If it persists, check that `zen_dojotools_labels` created the label and that `zenos_dojo_cabinet` entity exists.

---

## Flynn as Prompt Fallback

Flynn is not just a boot guard — he is the fallback persona when the system cannot build a valid prompt. `render_prompt()` in `zen_os_1.jinja` checks for Flynn conditions before assembling Friday's prompt.

### Mode Detection Chain

`render_prompt(ai_entity)` evaluates these conditions in order:

| Priority | Condition | `_flynn_reason` |
|----------|-----------|-----------------|
| 1 | `input_boolean.zen_flynn_override` is `on` | `override` |
| 2 | `ai_entity` is blank or whitespace | `blank_persona` |
| 3 | persona label explicitly set to `flynn` | `explicit` |
| 4 | `identity_resolve_source()` returns error | error key from resolver |

If any condition matches, `prompt_system_flynn()` is returned — a hardcoded system prompt with zero cabinet dependencies.

### input_boolean.zen_flynn_override

Defined in `flynn.yaml`. Auto-creates on HA reload. Toggle this on to force Flynn mode for any conversation regardless of the selected persona — useful for maintenance, debugging, and testing without changing the persona selector.

Default state: `off`. Safe to leave off indefinitely.

### input_boolean.zenos_sim_mode_override

Defined in `flynn.yaml`. **Default state: `on`.** Controls the OS-level SP1 identity policy switch — `integrations_config.identity.sim_mode_allowed` (read by `zen_dojotools_identity` `resolve_caller_identity`, the platform-wide identity/cert chokepoint).

The automation **"Flynn: SP1 sim_mode Override — stamp every boot"** (`flynn_sim_mode_override_stamp`) writes `sim_mode_allowed` in the household cabinet to match this toggle on every HA startup and immediately on any manual flip of the toggle. This is an idempotent, reversible override: while real Authentik/OIDC (SP1) isn't live yet, leaving the toggle `on` keeps simulated identity resolution allowed platform-wide so tools that gate on `resolve_caller_identity`'s `policy_status` aren't silently blocked.

Flip the toggle `off` (or remove/disable the automation) to fall back to the fail-closed default (`sim_mode_allowed: false`) once real identity resolution is live.

### prompt_system_flynn()

Hardcoded system prompt — no Jinja cabinet reads. Works on a bare install, works when cabinets are corrupt, works when the identity resolver fails. Flynn will always answer.

### active_notification()

`active_notification()` macro in `flynn_onboarding.jinja` reads a `flynn_active_notification` drawer on the default household cabinet and returns its `{id, context, title}` if set, else `none`. Flynn's prompt reads this and acknowledges the active notification in its opening — giving coherent UX during first-boot and error states.

**Not a `persistent_notification.*` state read.** On this HA version, `persistent_notification` entities don't reflect into the template-readable state machine at all (confirmed empirically — count stayed 0 immediately after a real notification was raised via `persistent_notification.create`), so a direct `states('persistent_notification.' ~ id) == 'notifying'` check silently never fires. The drawer is written/cleared alongside every real `persistent_notification.create`/`dismiss` call site (8 total: Gate 0 create, Gate 1 dismiss, Gate 3.5's 3 branches, Gate 4 create, `flynn_bootstrap_content`'s create + dismiss) — the real HA panel notification and the drawer Flynn's prompt actually reads are two separate writes kept in sync, not one read reused for both.

All four Flynn persistent notification messages are written in Flynn's voice and include an invitation to open the conversation agent.

---

## Events Reference

| Event | When | Payload |
|---|---|---|
| `flynn_stepgate_event` | After each gate action | `gate`, `action`, `timestamp` + gate-specific fields |
| `flynn_onboarding_updated` | Unified engine state changes (onboarding state is written through the FileCabinet engine as `flynn_unified_engine`, so it lands even when the agent can't write the default user cabinet; `answer_clear` empties the drawer) | `type`, `drawer`, `key`, `timestamp` |

---

## Dependencies

| Dependency | Role |
|---|---|
| `sensor.zen_label_health` | Gate 0/1 trigger + label assignment data |
| `sensor.zen_cabinet_health` | Gate 2 trigger + missing cabinet list |
| `sensor.zen_monastery_health` | Gate 3 trigger |
| `homeassistant.create_label` | Gate 0 and Step 0 label creation (direct, never the labels tool) |
| `script.zen_admintools_cabinetadmin` | Gate 2 cabinet initialization |
| `script.zen_admintools_reset_template` | Gate 3 schema seed |
| `script.zen_admintools_zenos_prompt_loader` | Gate 3 prompt substrate |
| `script.zen_dojotools_filecabinet` | All cabinet reads and writes |
| `binary_sensor.flynn_system_ready` | Early exit gate |
| `input_boolean.zen_flynn_override` | Forces Flynn mode regardless of persona |
| `input_boolean.zenos_sim_mode_override` | Drives the SP1 sim_mode boot-stamp automation — controls `integrations_config.identity.sim_mode_allowed` |
| `zen_os_1.jinja` → `render_prompt()` | Calls `prompt_system_flynn()` when Flynn conditions met |
| `flynn_onboarding.jinja` → `active_notification()` | Surfaces active Flynn notifications in prompt |
| `input_text.zenos_conversation_agent` | Bootstrap validation |
| `input_text.zenos_persona_name` | OOBE persona name |
| `input_text.zenos_primary_user` | Bootstrap primary user seed |
| `input_text.zenos_reasoning_task` | Auto-resolved at bootstrap |
| `input_text.zenos_ai_task_entity` | Auto-resolved at bootstrap |
| `select.zenos_persona` | Companion UI for persona name |
| `select.zenos_primary_user` | Companion UI for primary user |
| `select.zenos_conversation_agent` | Companion UI for conversation agent |
| `select.zenos_ai_task` | Companion UI for AI task entity |
