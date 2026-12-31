```
ZENOS-AI SECURITY & CERTIFICATION SYSTEM
OPERATOR REFERENCE MANUAL
```

> **Version:** 2026.11.0 'This Is Spinal Tap' | **Last Updated:** Oct 2026

**Applies to:** `zen_dojotools_identity`, `zen_dojotools_persona_editor`, and every domain tool that gates actuation behind a certification (`zen_dojotools_locks`, `zen_dojotools_covers`, `zen_dojotools_security_manager`, `zen_dojotools_infra`, `zen_dojotools_room_manager`, `zen_dojotools_lights`, `zen_dojotools_display`).

**Read this before you grant your first certification.** Section 4 describes a hard requirement that will block you if you have not configured it. Section 2.5 describes the one certification every agent needs before it can use anything else.

---

## 1. WHAT THIS SYSTEM IS

Some tool calls only read state. Others act on the physical security of the household — unlocking an exterior door, opening a garage door, disarming the alarm panel, stopping a container the household depends on, unpausing a room a human deliberately paused.

An agent's ability to call a tool at all does not imply permission to perform every action that tool exposes. The actions above require a separate, explicit grant — a **certification** — held by the calling agent, checked at the moment of the call, every time.

This manual documents the certification system itself: what a certification is, how one is granted, what it does and does not protect, and the one prerequisite you must have working before you can grant anything.

---

## 2. CONCEPTS

| Term | Meaning |
|---|---|
| `cert_component` | The name of a certification. Examples: `zenos.actuation.lock_control`, `zenos.actuation.cover_control`, `zenos.actuation.security_control`, `zenos.infra.container_control`, `zenos.room.control_override`, `zenos.actuation.lighting_control`. |
| `cert_level` | An integer, 1 and up. A gated action declares a minimum level it requires; holding the cert at or above that level satisfies the gate. Level meaning is defined per tool, not globally. |
| `cert_scope` | An optional list of specific targets (entity IDs, or a literal token for a singular resource such as `"disarm"`) that a grant applies to. Absent or empty scope means the grant is unscoped — it satisfies the cert-level check for any target, but does not by itself skip a live-ack requirement (see Section 6). |
| `cert_constraints` | An optional list of additional restrictions a tool may choose to enforce on top of level/scope. Not interpreted by the identity system itself — each consuming tool defines what its own constraints mean. |
| Gated action | Any tool action that calls `zen_dojotools_identity mode=resolve_caller_identity` with a `required_cert` field before proceeding. |
| Live ack | A real-time yes/no request sent to a household admin, awaited synchronously by the calling tool. See Section 4. |

Two independent gate types exist. Which one applies is a property of the *action*, not the tool:

- **Cert-only.** Holding the certification at the required level is sufficient. No live ack per call.
- **Cert plus live ack, every call.** Holding the certification is necessary but not sufficient. A fresh live ack is required on every single invocation, regardless of how recently the same action was approved, unless the specific target is covered by an admin-granted scope override (Section 6).

Section 7 lists which tier applies to which action.

---

## 2.5 THE BACKSTAGE PASS (`zenos.agent.basic`)

Every other certification in this manual guards one kind of action. `zenos.agent.basic` guards all of them: it is the agent's backstage pass. Flynn, the roadie, asks you for it when onboarding starts, and until you approve it the agent can say it is here and nothing else. The pass gets an agent in to see the band. It does not let it touch the guitar; that still takes the guitar's own certification.

**Without the pass,** an agent gets every tool's `help`, `tool_manifest` and `kfc_manifest`, plus exactly the steps it needs to ask for the pass and to help you fix whatever stops the ask from reaching you:

| Open without the pass | Why |
|---|---|
| `zen_flynn_oobe`, `zen_dojotools_help` | Onboarding itself, and finding its way around |
| Identity `whoami`, `resolve_caller_identity`, `request_live_ack` | Knowing who it is, and the live ack every approval travels through. `whoami` shows only the agent until the pass is granted |
| Persona Editor `cert_req_grant`, `cert_list` | Asking for the pass |
| AlertManager `fire`, `get_response`, `clear`; Postman `resolve_and_dispatch`; Display `show`, `discover` | Carrying the approval request to your phone |
| Manifest `cert_audit` | The plain descriptions the approval prompt reads |
| SystemTools `zen_health_report` | Telling you what is wrong. Before approval it covers only the approval path: cabinets, Flynn, the internal API, and Postman, AlertManager, Display and Identity |

Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Repeats group into one log entry with a count.

**Calls no user started pass:** boot, Flynn, automations, the scheduler. They carry no `context.user_id`, the same rule the admin door uses.

**Getting the pass.** `zen_flynn_oobe mode=run` asks for the `zenos_agent_onboarding` bundle (one live ack; it is the Basic and Steward bundles together, 37 certs: the pass, everyday control, the house-model and alert settings, and the read certs the background summaries need) before it hands out any setup steps. A component's own certs are asked for when you turn that component on. On an install that finished onboarding before 2026.11.0, the agent already holds the pass if you approved the bundle then. If it doesn't, Flynn posts one "waiting for approval" notice, and every gated tool points the agent at `zen_flynn_oobe mode=run`.

**Home Assistant can't tell you from the agent.** A dashboard button, or a call you make yourself from Developer Tools, runs as a logged-in user, the same as the agent. Before the pass is granted, those calls are refused too. The exceptions are the console override (Section 4) and the admin tools, which have their own gates.

**If the approval can't reach you,** see Section 4: the notification path, and the console override for an install where no push can get through.

---

## 3. THE CERTIFICATION CATALOG

There is no file listing which certifications exist. The catalog is calculated live, on every query, by `zen_dojotools_manifest mode=cert_audit`: it asks every discovered tool what certifications that tool's own `tool_manifest` claims to gate on, and aggregates the answers.

This means a tool declaring `certs_required` in its own self-description is what makes a certification name valid — not a separately maintained list that can drift out of sync with what tools actually enforce.

**A tool's declaration is a claim, not a grant of power.** Nothing stops a tool from declaring a certification it doesn't actually check, or checking one it never declared (`mode=cert_audit`'s `conflicts` field flags the one case this can't silently hide — the same certification name declared by two tools with different level requirements, which is an authoring error). The declaration only affects what `cert_req_grant` will accept as a valid target. It has no bearing on what actually happens when a tool executes — that logic lives in the tool itself, and is what this manual's Section 7 describes.

Query the current catalog directly with:

```
zen_dojotools_identity mode=cert_list
```

This returns both the full catalog (every certification any tool currently declares) and, separately, what the calling agent currently holds. `catalog_source` says whether the catalog came from the cache in the vault cabinet (`cache`) or was built on the spot (`live`); `force_refresh=true` rebuilds the cache. Held grants are always read live.

Every certification has a short plain `description`, written for the phone approval prompt, and a longer `detail`. The catalog as of 2026.11.0:

| Certification | What the approval prompt says |
|---|---|
| `zenos.agent.basic` | Approve this assistant for use in your home |
| `zenos.actuation.climate_control` | Change thermostat and fan settings |
| `zenos.actuation.cover_control` | Open and close blinds and shades, and close the garage door |
| `zenos.actuation.display_control` | Show things on the house displays |
| `zenos.actuation.lighting_control` | Turn lights on and off and change brightness or color |
| `zenos.lighting.scene_snapshot_control` | Record how lights look and put them back (needs Spook 6); level 2 also replaces a recorded look or forgets it |
| `zenos.actuation.lock_control` | Lock any door and unlock interior doors |
| `zenos.actuation.scene_handling` | Save and set up room scenes |
| `zenos.actuation.security_control` | Arm the alarm and change alarm alerts |
| `zenos.actuation.security_disarm` | Disarm the alarm (asks you each time unless you scope it out) |
| `zenos.actuation.spa_control` | Run the hot tub: jets, lights, heat and cover |
| `zenos.actuation.water_heater_control` | Change water heater settings |
| `zenos.alerts.camera_policy_edit` | Change which camera events alert you |
| `zenos.alerts.policy_edit` | Change how and when alerts reach you |
| `zenos.autovac.act` | Let a background decision start one room clean on its own |
| `zenos.autovac.operate` | Start, pause and schedule the robot vacuum |
| `zenos.autovac.setup` | Set up the robot vacuum's rooms and settings |
| `zenos.autovac.status` | Read the robot vacuum's status summary |
| `zenos.comms.calendar_control` | Delete calendar events |
| `zenos.climate.read` | Read the whole-house thermostat picture for the background summary |
| `zenos.comms.dispatch` | Send you notifications (emergencies always go through) |
| `zenos.comms.mail_read` | Read your private mail |
| `zenos.comms.pii_disclosure` | Send messages and add events or tasks for you; level 2 also edits the mail safe list |
| `zenos.comms.telephony.answer` | Answer the house phone, set do-not-disturb, and talk on an incoming call |
| `zenos.comms.telephony.call` | Call an approved destination from the house phone and talk on that call |
| `zenos.comms.telephony.read` | Read the house phone's recent calls, numbers masked |
| `zenos.comms.teams_control` | Change your Teams status |
| `zenos.comms.teams_read` | Read your private Teams chat messages |
| `zenos.comms.teams_edit` | Reserved for editing Teams messages; nothing uses it yet |
| `zenos.comms.todo_control` | Add and edit to-do items; level 2 also deletes |
| `zenos.finance.account_control` | Delete finance accounts |
| `zenos.finance.transaction_delete` | Delete a finance transaction (level 2) |
| `zenos.finance.read` | Read your finances: balances, transactions, budget, bills and net worth, when asked and for the background summary |
| `zenos.finance.transaction_write` | Add, change and transfer finance transactions for real (previews stay open) |
| `zenos.health.read` | Read your medication reminders for the background summary |
| `zenos.helper.boolean_edit` | Flip on/off switches and toggles |
| `zenos.helper.datetime_edit` | Change date and time settings |
| `zenos.helper.number_edit` | Change number settings |
| `zenos.helper.select_edit` | Change dropdown choices |
| `zenos.helper.text_edit` | Change text settings |
| `zenos.helper.timer_control` | Start, pause and stop timers |
| `zenos.helper.zones_edit` | Add and change map zones like Home or Work |
| `zenos.identity.acl_take_ownership` | Unlock a locked file (asks you each time) |
| `zenos.identity.bundle_manage` | Ask to set or remove a custom permission set (asks you each time) |
| `zenos.identity.household_admin` | Add, wire and remove household and family members; level 2 also removes, sets the principal and links partners (level 2 asks you each time) |
| `zenos.identity.permission_report` | Read the permission report (asks you each time) |
| `zenos.identity.persona_write` | Write or restore the agent's own persona; level 2 also signs it (asks you each time) |
| `zenos.identity.profile_write` | Edit household and family profiles |
| `zenos.infra.container_control` | Restart server apps; level 3 also stops or removes them |
| `zenos.infra.zwave_control` | Turn on hidden Z-Wave device sensors; level 2 also rebuilds the routes of a few devices and re-interviews them; level 3 rebuilds a whole network |
| `zenos.inference.generate` | Let ZenZork's narrator call a model (stage `i`); without it the engine's own text stands |
| `zenos.inference.summarize` | Let the Ninja and SuperSummary call a model for a background summary (stage `s`) |
| `zenos.inference.vision` | Let the camera `look` and `scan` call a model on a picture (stage `i`) |
| `zenos.knowledge.catalog_edit` |
| `zenos.knowledge.inventory_schema_edit` | Change how the pantry inventory is organized; level 2 also deletes |
| `zenos.knowledge.inventory_asset_edit` | Create and change durable asset records in the pantry inventory; level 2 also deletes them |
| `zenos.knowledge.kitchen_catalog_edit` | Change the recipe, food, cookbook, organizer and unit catalog; level 2 also deletes |
| `zenos.knowledge.kitchen_stock_edit` | Book cooked, wasted or bought food into the pantry stock |
| `zenos.knowledge.kfc_publish` | Update what the assistant knows how to do |
| `zenos.knowledge.stacks_edit` | Edit and file your scanned documents and wiki pages; level 2 also changes the Stacks configuration and deletes wiki pages |
| `zenos.library.read` | Read what is waiting in the document inbox (counts and file names) for the background summary, and read a document's full text |
| `zenos.media.generate` | Create AI images (costs money each time) |
| `zenos.media.playback_control` | Play music and control the TVs and speakers |
| `zenos.media.prefs_edit` | Change audio and TV preferences |
| `zenos.pipeline.chain` | Let one background summary start another one it names |
| `zenos.plant.auto_shutoff_config_edit` | Turn on automatic water shutoff for leaks |
| `zenos.presence.read` | Read who is home and which rooms are in use for the background summary |
| `zenos.registry.label_lifecycle_control` | Create and edit labels; level 2 also deletes |
| `zenos.registry.lifecycle_control` | Hide, rename and organize devices; level 2 also disables or removes |
| `zenos.registry.purge` | Remove dead devices from the system |
| `zenos.registry.read` | Read the repairs list and other registry diagnostics, which name your entities and scripts |
| `zenos.rolodex.read` | Read who is staying, arriving and leaving (rooms and dates) for the background summary |
| `zenos.room.behavior_control` | Change how rooms react on their own |
| `zenos.room.control_override` | Take a room out of Paused |
| `zenos.security.camera_scan` | Scan the cameras on a schedule on its own (exterior always, interior only when away) |
| `zenos.security.read` | Read the house's security picture for the background summary |
| `zenos.spatial.household_config_edit` | Set your home's compass direction and doorways |
| `zenos.spatial.room_topology_edit` | Change your home's rooms and floors; level 2 also deletes |
| `zenos.system.cabinet_admin` | Make protected system changes (asks you each time); level 2 also changes cabinet labels |
| `zenos.system.cabinet_lifecycle_control` | Set up and repair the assistant's storage |
| `zenos.system.enforcement_cutover` | Move the read-cert gate from audit to enforce (asks you each time) |
| `zenos.system.home_config_write` | Change home mode, quiet hours and schedules |
| `zenos.system.log_read` | Read the Home Assistant log |
| `zenos.system.pipeline_switch` | Level 4, in no bundle: lets the assistant flip the summarizer, decision and Cortex auto upgrade switches, which are otherwise yours alone |
| `zenos.system.reload_restart` | Restart or reload Home Assistant |
| `zenos.weather.read` | Read the weather and forecast for the background summary |
| `zenos.service.admin` | Change the service desk (Zammad) configuration (level 2, interactive stage) |
| `zenos.service.work_accept` | Accept Radar work with evidence (uat to accepted); in no bundle |
| `zenos.service.work_approve` | Operator approval: adopt a ticket into the work model, or waive acceptance (level 2); in no bundle |
| `zenos.service.work_review` | Independent technical review of Radar work (review to uat); in no bundle |
| `zenos.service.read` | Read the open work in the service desk for the background summary |
| `zenos.spa.read` | Read the hot tub's water and chemistry for the background summary |

`cert_list` is the source of truth: it carries each certification's `max_level` (the highest level any tool actually checks) and its `detail`.

**Validity dates.** Every grant made in 2026.11.0 or later records `not_before` (when it was issued) and `not_after` (one year later), in UTC, using the X.509 field names. `cert_list` shows them. Expiry is enforced (2026.12.0): an expired or not-yet-valid grant does not count as held, and a date that cannot be read counts as expired. See [Expiry, renewal and maintenance](#68-expiry-renewal-and-maintenance).

**Renamed in 2026.11.0.** Every certification now lives under `zenos.*`. The 42 that had flat names (`lock_control`, `todo_control` and the rest) moved to dotted names, such as `zenos.actuation.lock_control` and `zenos.comms.todo_control`. For one release, a grant under either name satisfies a check against the other. `cert_list` shows a grant held under its old name as held, with `reissue_pending`. Reissuing it under the new name replaces the old grant and keeps its scope. A bundle grant drops its members' old grants. The alias is removed in 2026.12, so reissue before then. From 2026.12.0, certificate maintenance renames a flat-name grant for you (see [6.8](#68-expiry-renewal-and-maintenance)).

**Dotted certification names and prefix inheritance.** A certification name may be dotted (`zenos.<domain>.<capability>`); holding a broader parent node satisfies a check against any descendant below it at that parent's level, the same precedence X.509 policy OIDs use — an explicit narrower grant can still restrict below what a broader one implies. Every certification is dotted as of 2026.11.0. `resolve_caller_identity`'s response includes `cert_satisfied_by`, showing which held certification actually matched.

```mermaid
flowchart TD
    P["zenos.media\n(held by caller)"] --> C1["zenos.media.playback_control\nsatisfied by parent"]
    P --> C2["zenos.media.prefs_edit\nsatisfied by parent"]
    N["zenos.media.playback_control\n(held explicitly, narrower)"] -.overrides at this level.-> C1
```

A narrower grant held at the same or a lower level than the broader one it sits under restricts, it never widens — the explicit entry wins for its own node, the parent still covers everything else beneath it.

**Certification bundles.** `cert_req_grant` accepts `cert_bundle=` as an alternative to `cert_component=`, granting every certification in the named bundle with one combined live ack instead of one per member. A bundle's membership comes from one of three places. The three authority bundles, `zenos_agent_basic`, `zenos_agent_steward` and `zenos_agent_advanced`, are derived by `cert_audit` from one approved policy that gives each member a level and the stages a bundle grant may give it. `zenos_agent_background` is declared on the certs themselves (a certification's catalog entry carries `bundle: ['name']`). `zenos_agent_autonomous` is derived from every cert whose tool allows the Ninja emit stage. A household can also keep custom bundles, a runtime-editable set stored in the household cabinet and visible in `zen_dojotools_manifest mode=cert_audit`'s `bundles` view. Flynn requests Basic and Steward together as the onboarding bundle (one live ack) when onboarding starts. Editing an *existing* bundle's membership is not exposed to an agent directly. The operator uses `zen_admintools_certadmin` (never agent-reachable, `mcp_exposed: false`) with `cert_bundle_set`. An agent that holds `zenos.identity.bundle_manage` can ask for a custom bundle to be set or removed through Persona Editor (`cert_req_bundle_set`, `cert_req_bundle_remove`). Either way every change needs its own fresh live ack, since widening a bundle silently widens every future grant of it. Names beginning `zenos_agent_` are reserved: they cannot be created or edited, and a standard bundle cannot be removed.

`cert_req_grant` does expose one narrow path to *originate* a brand-new bundle: passing `cert_bundle` (a name that doesn't exist yet) with `cert_bundle_members` (a JSON array of cert names) registers that bundle. This is **define-only by default** — the bundle is created granted to nobody. Pass `also_grant=true` in the same call to also grant it to the target as part of the same live ack. `cert_bundle_members` has no effect if `cert_bundle` already names an existing bundle; changing an existing bundle's membership still requires an operator using `cert_bundle_set` directly.

**Standard bundles.** A grant of Basic, Steward or Advanced is cut per member by the policy: a broad `cert_stages` request is reduced to the stages that member may have in that bundle, and a level to the member's ceiling. A stage or level you already hold is never lowered, and the approval text and the answer say what was cut. The other bundles give every member the same level, so the level you grant decides what's included.

- `zenos_agent_basic` (18 certs, level 1, interactive): the backstage pass and everyday control: lights, scenes, covers, climate, water heater, locks (`zenos.actuation.lock_control`), displays, media playback, helper edits and timers, and to-do (`zenos.comms.todo_control`, level 2, so it includes delete), plus the weather and spa reads (`zenos.weather.read`, `zenos.spa.read`).
- `zenos_agent_steward` (21 certs, level 1): running the house. Alert policy and camera alert policy (`zenos.alerts.policy_edit`, `zenos.alerts.camera_policy_edit`), house settings (`zenos.system.home_config_write`), profiles (`zenos.identity.profile_write`), Room Manager behavior (`zenos.room.behavior_control`), zones (`zenos.helper.zones_edit`) and sending notifications (`zenos.comms.dispatch`, interactive), plus the fourteen read certs the background summaries need: spa, weather, `zenos.autovac.status`, climate, electrical, finance, health, library, `zenos.media.print_status`, presence, rolodex, security, service and water. Each read cert carries the stages its tool allows. Creating labels (`zenos.registry.label_lifecycle_control`) is in no standard bundle: grant it on its own.
- `zenos_agent_advanced` (5 certs, level 1, interactive): structure and physical security. Registry cosmetics and area assignment (`zenos.registry.lifecycle_control`), Room Manager topology (`zenos.spatial.room_topology_edit`), Grocy schema and locations (`zenos.knowledge.inventory_schema_edit`), `zenos.actuation.security_control` and `zenos.room.control_override` (clearing a room out of Paused). The bundle grants the ability only: every live acknowledgement these certifications require still goes to a phone.
- `zenos_agent_onboarding`: Basic and Steward together, 37 distinct certs (the spa and weather reads are in both). It is what Flynn's OOBE asks for first, behind one live ack.
- `zenos_agent_background` (2026.12.0): the model-spend and decision certs together, twelve in all: `zenos.inference.summarize`, `zenos.inference.vision`, `zenos.inference.generate`, `zenos.decision.use`, and the decision cert of each built-in host (`zenos.decision.component.` plus `autovac`, `electrical`, `room_manager`, `servicedesk`, `spamaster`, `taskmaster`, `water` and `weather`). Read certs stay out. It is granted with stages `isc` by default, so one approval covers summaries (`s`), interactive use (`i`) and scheduled decisions (`c`), and each member takes only the stages its tool allows. **Mind the level.** A bundle grant gives every member the same level, capped at that member's maximum (`cert_level`, default 2). Most members top out at 1, but `zenos.decision.use` goes to 3, so a default grant gives it level 2, which also allows free-form `ask` (advisory only). Pass `cert_level=1` to keep it at 1. A component you author with Scribe is not in the bundle: it asks for its own cert when you enable it.
- `zenos_agent_autonomous` (2026.11.0): every cert whose tool allows the Ninja emit stage: `zenos.comms.dispatch`, `zenos.security.camera_scan` and `zenos.pipeline.chain`. It is derived, not hand-kept, so a tool that later allows that stage joins on its own. Granting it adds the interactive and Ninja emit stages (`ie`), so the agent can send the summarizer's routine notifications in the background. See [Stages](#64-stages).
- `zenos_telecom_basic` (2027.1.0): `zenos.comms.telephony.call`, `zenos.comms.telephony.answer` and `zenos.system.home_config_write`. The last one is not limited to the phone.
- Admin certifications (cabinets, reload/restart, infrastructure, finance, registry purge, plant auto-shutoff, KFC publish, PII whitelist) are never bundled.

---

## 4. GRANTING A CERTIFICATION — AND THE MOBILE REQUIREMENT

Certifications are granted and revoked through `zen_admintools_certadmin`, which is never exposed to an agent. An agent asks through `zen_dojotools_persona_editor`, which forwards the request:

```
zen_dojotools_persona_editor mode=cert_req_grant
    cert_component=<name>
    cert_level=<integer>
    [cert_scope=[...]]
    [cert_constraints=[...]]
```

Every call to `cert_req_grant` or `cert_req_revoke` passes through two gates, in order, with no bypass at any certification level. The one exception is a human at the console, described at the end of this section:

**Gate 1 — catalog membership.** `cert_component` must appear in the live catalog described in Section 3. An unrecognized name is refused immediately, before Gate 2 runs. This gate catches typos. It is not a security boundary — see Section 8.

**Gate 2 — live household-admin acknowledgment.** Every grant or revoke, with no exception, triggers a real request sent through `zen_dojotools_identity mode=request_live_ack`, which dispatches a notification and blocks waiting for a real yes/no response. This is not a standing approval and cannot be pre-authorized. It fires fresh on every call, including a call that would only re-grant a certification already held.

The request reads in plain words: "<agent> asks to: <description> (<certification>, level N). Approve?" A bundle request lists each member by its description. Revokes, and creating, changing or deleting a bundle, read the same way.

**This is the requirement stated at the top of this manual: a working notification path capable of reaching a real person, configured before you attempt your first grant.** The first grant is the backstage pass (Section 2.5), at the start of onboarding, before the agent can configure anything. Postman has no profile yet at that point, and sends the approval to its default target, `notify.admin_devices`. Install Guide Step 3.5 connects your phone and gives it that name. After approval, First Alert Step 7 seeds the Postman profile that routes everything else.

The dispatch uses `notify_target: postman` internally — this is the only notification target that wires a real yes/no response capture back to the waiting call. If your household's Postman/mobile notification integration is not configured, or the configured device cannot receive and respond to the push, the request will time out or fail to dispatch. The result in either case is `approved: false`. **There is no fallback path.** A certification cannot be granted, at any level, for any purpose, without a real human successfully receiving and responding to a real notification at the moment of the request.

This holds regardless of what is being requested. There is no certification, however permissive, that skips this gate to grant itself. If you intend to grant an agent unrestricted access to every gated action in the household — nothing in this system stops you from declaring and requesting exactly that — you will still receive one real push notification and must tap "yes" on your phone to complete it. After that, the certification exists and future actuations under it behave exactly as scoped. What you choose to certify is entirely your decision; this manual's only claim is that you will be asked, in real time, on a real device, before it takes effect.

**The console override: the hard path.** If no push can reach you (no phone, no Companion App, the notify service won't resolve), the console override stands in for you. It is a switch, the `cert_admin_console_bypass` drawer on the system cabinet. While it is on, every live ack answers yes at once (`reason: console_bypass`), for the backstage pass and for everything else. Each use is audited: a `zen_event live_ack_console_bypass` and a system-log warning. On an install with no notification path at all, it is the only approval there is.

Only a logged-in person can switch it, and only from the console. It works before the agent has its pass. In **Developer Tools → Actions**:

1. Switch it on:
   ```yaml
   action: script.zen_admintools_prompt_loader
   data:
     mode: cert_bypass
     action_type: enable
   ```
   The answer is `status: success`, `enabled: true`, with your user. An answer that says it "requires a live console invocation" means the call carried no logged-in user: it came from an automation or a script, not from you.
2. Get the pass: ask the agent to start onboarding, or call `zen_flynn_oobe` with `mode: run` yourself. The approval is granted at once.
3. Check it: `zen_flynn_oobe` with `mode: status` shows `badge_held: true`.
4. **Switch it off.** Same action, `action_type: disable`. `action_type: status` reads it.

> **Don't leave it on.** While the override is on, every live ack approves itself: exterior unlocks, disarming the alarm, label wipes. Home Assistant has no admin check that templates can read, so an MCP client's service account, which also carries a logged-in user, looks the same as you at the console. The override is the strongest gate available, not a role check. A cabinet wipe (`reset_all`) clears it.

With the override on, `zen_admintools_certadmin mode=cert_req_grant`, run yourself from the console, grants without a push too, recorded as `console_admin_bypass` with your user ID. That's how you fully certify an agent without a phone, at the cost of a lot of typing.

**Configure your mobile notification path before you need this.** If it is not working, you will not be able to grant your first certification to find that out.

---

## 5. REVOKING A CERTIFICATION

```
zen_dojotools_persona_editor mode=cert_req_revoke cert_component=<name>
```

Identical gating to Section 4 — catalog membership, then a fresh live ack. Revocation is not exempt from the ack requirement; the household must confirm a revocation in real time the same as a grant.

---

## 6. SCOPED OVERRIDES

By default, a certification that gates on "cert plus live ack every call" asks every single time, with no memory of prior approvals. This is deliberate — see Section 8. It is also, for a frequently-used action on a specific known-safe target, real ongoing friction.

`cert_scope` exists to relieve exactly that friction, narrowly:

```
zen_dojotools_persona_editor mode=cert_req_grant
    cert_component=zenos.actuation.lock_control
    cert_scope=["lock.front_door"]
```

A target covered by a granted **allow** scope skips the per-call live ack for that certification's live-ack-tier actions, on that target only. A call covering multiple targets, some scoped and some not, still asks for the whole set — there is no partial silent authorization.

**Scope entries have two forms.** A bare string (`"lock.front_door"`) is shorthand for an allow entry. A full form, `{"entity": "lock.front_door", "acl": "allow"}` or `{"entity": "lock.front_door", "acl": "deny"}`, is explicit. **A `deny` entry is a hard block**, evaluated ahead of the certification check itself — a target explicitly denied is refused regardless of what level the certification is held at, with no live ack offered at all. This is not the inverse of an unscoped default; an unscoped target still asks normally, a denied target is refused outright.

**Granting again merges, it does not replace.** A second `cert_req_grant` for a certification already held adds to the existing scope rather than overwriting it — each entry is upserted by entity, so granting a new exemption never silently drops previously granted ones. To remove a single entry without touching the rest of the scope or re-granting the whole certification, submit that entity with `"acl": "remove"`:

```
zen_dojotools_persona_editor mode=cert_req_grant
    cert_component=zenos.actuation.lock_control
    cert_scope=[{"entity": "lock.front_door", "acl": "remove"}]
```

This still goes through both gates in Section 4 like any other grant — removing one exemption requires the same live ack as adding one.

**Scope does not weaken Gate 1 or Gate 2 in Section 4.** Granting a scope, narrow or broad, allow or deny, is itself a certification grant and goes through the exact same live-ack requirement as any other. The system will accept a `cert_scope` covering every actuatable target in the household if you request it, with the same single real-time confirmation as any narrower request. It does not evaluate whether the scope you are requesting is a good idea. That evaluation is the human's, made once, at the moment of the ack. The system's only job past that point is to enforce whatever you approved.

If you grant broad allow scope and later regret it, remove the specific entry as shown above, or revoke the entire certification (Section 5) — the same live-ack requirement applies either way.

---

## 6.4 STAGES

*(2026.11.0)* A grant says where it may be used. Most use is interactive: someone asks, and the agent calls a tool. The summarizer pipeline acts with no one asking, so its use is a separate stage, and a grant has to name it.

| Letter | Stage | Checked? |
|---|---|---|
| `i` | interactive | Yes, by every gated tool |
| `s` | Ninja seed | Yes: read certs on seeds, and a component's `meta.requires` |
| `e` | Ninja emit (the act at the end of a run) | Yes: acts and chaining |
| `l` | live drawer | Yes: FileCabinet, when a live drawer runs a gated mode of its tool. `seed_cert_mode` decides: audit logs `live_cert_audit`, enforce refuses with `live_cert_required`. |
| `m` | SuperSummary | Reserved. SuperSummary calls no gated tool, and reads katas the Ninja already filtered. |
| `c` | scheduler | Reserved. The scheduler only calls housekeeping. |

No tool allows `m` or `c` in its `st_ok`, so a grant can't ask for them. Two tools allow `l`, each for its `summary` mode: Print Shop's `zenos.media.print_status` and Autovac's `zenos.autovac.status` (both `st_ok: isl`). A tool opts a mode in by listing it in the cert entry's `modes` with `l` in `st_ok`; FileCabinet then reads a live drawer on that mode even when the tool isn't on the callout whitelist, if the agent the drawer runs as holds the cert with stage `l`. The admin plane never qualifies. Granting `l` raises the same phone acknowledgement as any other stage.

- A grant stores its stages as `st`. A grant without one is interactive only, which is every grant made before 11.0.
- Each tool declares the stages its certs allow (`st_ok` in its `certs_required`). A grant can't ask for a stage its tool doesn't allow.
- Outside `i`, only an exact grant counts. A parent cert never covers a child in the background.
- Adding a stage goes to your phone like any grant, and the prompt says it in plain words ("in the background, with no one asking"). Revoking with `cert_stages` drops just those stages.
- In 2026.11.0 three stages beyond `i` are read. The live-drawer stage (`l`) gates a live drawer's gated mode. The Ninja emit stage (`e`) gates the act at the end of a run. The Ninja seed stage (`s`) gates a component that sets a minimum level (`meta.requires`): the agent must hold that cert with `s`, or the run is refused (`kfc_cert_required`). Seed tools themselves are declared by the tool (`seed_modes`), not granted.
- The pipeline acts as the agent responsible for the household: the prime in its ACL, else the default agent. That agent must be onboarded, or summaries pause.

```yaml
# Let the agent send the summarizer's routine notifications
action: script.zen_admintools_certadmin
data:
  mode: cert_req_grant
  cert_bundle: zenos_agent_autonomous
```

The old seed and act whitelists still work through 11 as a bridge, and go away in 2026.12.

---

## 6.5 THE RESOLUTION PATH, END TO END

Sections 2–6 describe the pieces individually. This is the order they actually run in, for any gated action:

```mermaid
flowchart TD
    A["Caller invokes a gated action"] --> B{"Held cert matches\nrequired_cert exactly?"}
    B -- yes --> D{"Level >= required?"}
    B -- no --> C{"Held cert is a broader\ndotted parent?\n(zenos.media vs\nzenos.media.playback_control)"}
    C -- "yes, prefix match" --> D
    C -- "no match at all" --> X["DENIED: cert_insufficient"]
    D -- no --> X
    D -- yes --> E{"Action tier?"}
    E -- "cert-only" --> ALLOW["ALLOWED"]
    E -- "cert + live ack every call" --> F{"cert_scope entry\nfor this target?"}
    F -- deny --> REFUSE["REFUSED\nno ack offered"]
    F -- allow --> ALLOW
    F -- "none / unscoped" --> G["Send live ack request,\nawait real response"]
    G -- approved --> ALLOW
    G -- "timeout / denied" --> X
```

A `deny` scope entry (Section 6) short-circuits before the live-ack step ever runs — it is a hard block, not a slower path to the same answer. An `allow` scope entry skips the live-ack step entirely for that target. Everything else asks fresh, every time, per Section 4.

---

<a id="66-read-certs-and-parity"></a>
## 6.6 READ CERTS AND SEED REQUIREMENTS

*(2026.11.0)* Some summaries read private data in the background: your finances, your medication reminders, who is home. A tool says which cert reads each of those seed modes, and the background summary may read them only while the agent holds that cert with the Ninja seed stage (`s`). Asking in conversation isn't gated.

| Cert | What it reads |
|---|---|
| `zenos.climate.read` | Climate's `summary`: every thermostat, its mode and temperature, open doors and windows around it |
| `zenos.security.read` | Security Manager's `summary`: the panel, who is home, the secure stance, what is open, jammed or unlocked, garage doors left open, appliances on with nobody home, overrides |
| `zenos.service.read` | Service Desk's `summary`: how many tickets are open and new, which are past their escalation time, high-priority ones nobody owns, reminders come due; numbers and titles, no message bodies |
| `zenos.spa.read` | Spa Master's `summary`: water temperature against its range, chlorine, pH, ORP and salt against the profile, the cartridge, the cover |
| `zenos.rolodex.read` | Rolodex's `summary`: stays now, arrivals and departures in the next 24 hours, stays past checkout never released; rooms and dates, no names |
| `zenos.library.read` | Library's `summary`: the Paperless inbox count and imports that failed and nobody acknowledged; counts and file names, never content. Also gates `include_content=true` document text reads (closed in guest mode) |
| `zenos.finance.read` | Every Finance read, the background summaries included (stages `is`) |
| `zenos.health.read` | The medication summary (`taskmaster_meds`) |
| `zenos.presence.read` | Room Manager's `summary` and `home_overview` (the room_manager background summary; Security Manager seeds from its own `summary` since 5.26.0) |
| `zenos.weather.read` | Weather's `summary`: current conditions and the next day or two scored for freeze, heat, storm and wind |

**Two reads are checked when asked, not only for summaries (2027.1).** Every Finance read needs
`zenos.finance.read` and is closed in guest mode, whatever `seed_cert_mode` says. An OpenSearch collection can
require its own certificate; without it, or in guest mode, it returns nothing: no titles, no counts and no
backup search. See [OpenSearch corpus security](../plugins/opensearch_corpus_security.md#collections-that-require-a-certificate).
Until identity binding arrives, a caller with no identity counts as your default agent and carries its
certificates, so this does not yet tell one person or agent from another.

**The switch is `seed_cert_mode`,** read from the system cabinet and set from a console session, like the FileCabinet lock:

```
zen_admintools_prompt_loader mode=seed_cert_mode action_type=status   # what's missing
zen_admintools_prompt_loader mode=seed_cert_mode action_type=enforce
zen_admintools_prompt_loader mode=seed_cert_mode action_type=audit
```

- **Audit** is the default, and where every upgrade lands. A missing read cert logs `seed_cert_audit` and changes nothing.
- **Enforce** is where a fresh install starts (Flynn's first `complete` writes it). A missing read cert refuses the run (`seed_cert_required`), and that summary's data leaves the prompt until the cert is granted. Switching to enforce asks once for each stock bundle that holds a missing cert, if anything is missing.

**Asking for what's missing.** What the enabled summaries, acts and model spend need is the *seed requirements*. `cert_audit` computes the list (`seed_requirements`, with `seed_components` mapping each summary to its cert and level); nothing grants it. When something is missing, the ask goes through the stock bundles, once per bundle that holds a missing cert:

| Bundle | Covers | Stages |
|---|---|---|
| `zenos_agent_onboarding` | The read certs | `is` |
| `zenos_agent_background` | Model spend (summarize, vision, generate) | `isc` |
| `zenos_agent_autonomous` | The emit certs of the acts you have enabled | `ise` |

A cert is asked for once, under the first bundle that holds it, and nothing is asked when nothing is missing. On a fresh install the onboarding bundle covers the reads at OOBE; the first `complete` switches to enforce and asks only for Background. A summary refused for a missing read cert asks for the onboarding bundle once and remembers it for seven days. An upgraded install grants the bundles it is asked for:

```yaml
action: script.zen_admintools_certadmin
data:
  mode: cert_req_grant
  cert_bundle: zenos_agent_onboarding
```

No phone? The console override stands in for the approval, the same as any other grant (Section 4). Grants made before 2026.12.0 keep `granted_via_bundle: zenos_agent_parity` as history; nothing reads it for access.

**Model spend asks for its own certs (2026.12.0).** A call that pays for a model asks first, right before the provider call, so revoking a grant stops the next spend, queued work included. The three capabilities are `zenos.inference.summarize` (the Ninja and SuperSummary, stage `s`), `zenos.inference.vision` (camera `look` and `scan`, stage `i`) and `zenos.inference.generate` (ZenZork's narrator, stage `i`). Image generation keeps `zenos.media.generate`. `seed_cert_mode` decides what a missing grant does, the same switch as the read certs: in audit, the default, the call goes ahead and the miss is logged; in enforce, the call is refused with `inference_not_granted`, no provider is asked, and nothing falls back to another model. Life-safety and deterministic paths never ask. All three are in the `zenos_agent_background` bundle, so granting it covers the spend.

**Turning a component on asks for its own certs.** Scribe's `enable` lists what the component will need and requests anything missing for the agent that will run it. `zen_dojotools_manifest mode=component_certs` shows every component and what it's still missing.

---

## 6.7 THE ADMIN PLANE

*(2026.11.0)* Admin tools are never exposed to the agent.

- **`zen_admintools_prompt_loader` is never exposed.** It holds the lock switches and the cortex. It declares `never_expose`, and anything that exposes entities must refuse a tool that carries it.
- **Flynn's admin plane guard** removes the admin plane from Assist (and so MCP), Alexa and Google at start, hourly at :07, and on request (`zen_event` kind `admin_plane_guard`). It asks no one, because it only tightens. It needs Spook.
  - **`all`** (no drawer, the production default): every `script.zen_admintools_*`, plus anything listed.
  - **`listed`** (a test server): only what the system cabinet's `admin_plane_guard` drawer lists in `entities`.
  - Either way, `prompt_loader` and anything labeled `zen_never_expose` are always removed.
- **Ectoplasm `entity_expose` always refuses the admin plane,** before it reads any cert, whatever the caller holds. `entity_unexpose` only tightens, so it needs less (`zenos.registry.lifecycle_control` level 1; expose needs level 2).
- **`zen_dojotools_manifest mode=mcp_sync` answers `critical`** (`forbidden_exposed`) if any admin tool shows up in the agent's tool list.

## 6.8 EXPIRY, RENEWAL AND MAINTENANCE

*(2026.12.0)* A grant has a validity window, and the window is enforced.

- **Expiry is enforced.** An expired or not-yet-valid entry does not count as held, for `cert_held` or for resolving the caller's identity. A date that cannot be read fails closed.
- **Maintenance** (`cert_maintenance`) always applies. Flynn's sentinel runs it at the boot census, after a new cert index build, and daily. For each agent cabinet it renames flat legacy names to their dotted names, caps a grant above the declared maximum to the maximum, gives an undated legacy grant `not_before` = the day it was migrated and `not_after` = three calendar months later (once), and drops a legacy grant whose valid dotted successor is already held. It never extends or revives a grant. Each cabinet is backed up before the write, read back after it, and restored if the readback fails.
- **Renewal** is a separate, explicit step. `renewal_status` lists the grants inside the 90 day window. `renewal_apply`, or `renewal_request` from Persona Editor, renews one cert for up to 365 days. It needs the `evidence_ref` from the status call and a person's approval of that cert and term. A grant outside the window cannot be renewed, and an expired grant is not revived. A console override counts as the approval and is recorded as the approver `console_bypass`.
- **Enforcement cutover.** `enforcement_status` reports whether the read-cert gate is ready, with an `evidence_ref`. `enforcement_apply`, or `enforcement_request` from Persona Editor (cert `zenos.system.enforcement_cutover`), moves `seed_cert_mode` to enforce only with that reference and a fresh approval, and recomputes after the answer. Audit mode stays until it is applied.

---

## 7. GATED ACTIONS BY TOOL

| Tool | Certification | Cert-only actions | Cert + live ack, every call |
|---|---|---|---|
| `zen_dojotools_locks` | `zenos.actuation.lock_control` | Lock, and unlock any non-exterior target | Unlock any `ext_lock`-labeled (exterior) target |
| `zen_dojotools_covers` | `zenos.actuation.cover_control` | Close any cover; open any non-barrier cover | Open a barrier-class cover (garage door, exterior door, gate) |
| `zen_dojotools_security_manager` | `zenos.actuation.security_control` (arm, alert policy); `zenos.actuation.security_disarm` (disarm) | Arm; change alert policy | Disarm |
| `zen_dojotools_infra` (container-control codex) | `zenos.infra.container_control` | Restart/start a container (level ≥ 2 by default) | Stop/remove a container (level ≥ 3 by default) |
| `zen_dojotools_room_manager` | `zenos.room.control_override` | — (no cert-only tier; see next column) | Move a room out of a human-set Paused state |
| `zen_dojotools_room_manager` | `zenos.spatial.room_topology_edit` | Structural edits: `set`/`setup`/`area_create`/`area_update`/`link`/`unlink`/`boundary_link`/`boundary_unlink`/`room_zone_set`/`room_zone_remove`/`landmark_set`/`landmark_remove` (level 1); `area_delete` (level 2) | — |
| `zen_dojotools_room_manager` | `zenos.room.behavior_control` | `room_status_set`, `roomstate_enable`, `reflex_enable`, `reflex_dry_run`, `wasp_enable`, `reflex_wire` area writes, `room_control_set` writes (except setting Paused, which stays open) | — |
| `zen_dojotools_lights` (ZenLux) | `zenos.actuation.lighting_control` | All gated light/switch writes | — (no live-ack tier; lighting is not treated as a physical-security action) |
| `zen_dojotools_climate` (also owns `fan.*`) | `zenos.actuation.climate_control` | All real setters on a `climate.*` or `fan.*` target | — |
| `zen_dojotools_spamaster` | `zenos.actuation.spa_control` | `scene`, `lights`, `jets`, `temperature`, `cover` | — |
| `zen_dojotools_display` | `zenos.actuation.display_control` | `mode=show` — cast a Lovelace view to a house display | — (no live-ack tier; an info surface, not a physical-security action) |
| `zen_admintools_cabinetadmin` | none (admin plane) | Nothing is cert-gated; never expose it to an agent. `hammer_ok`, `confirm` and `confirm_action` are the only guards | — |
| `zen_admintools_reset_labels` | `zenos.registry.label_lifecycle_control` (level 2) | Every call | Every call (deletes every `zen_` label) |
| `zen_dojotools_provisioner` | `zenos.system.cabinet_lifecycle_control` (reused) | `provision`, `deprovision`, `replace` | — |
| `zen_dojotools_camera` | `zenos.alerts.camera_policy_edit` | `set_alert_policy` | — |
| `zen_dojotools_plant` | `zenos.plant.auto_shutoff_config_edit` | `leak_auto_shutoff_enable` | — |
| `zen_dojotools_alertmanager` | `zenos.alerts.policy_edit` | `set_policy` | — |
| `zen_dojotools_labels` | `zenos.registry.label_lifecycle_control` | `create`, `update` (level 1); `delete`, `reset` (level 2) | `reset` (untags all `zen_` labels house-wide — cert plus a mandatory live ack every time, no scope waiver available for this action) |
| `zen_dojotools_labels` | `zenos.registry.lifecycle_control` (reused) | `area_assign`, `area_remove` (level 1) | — |
| `zen_dojotools_mail` | `zenos.comms.pii_disclosure` | `create` (send, level 1) | — |
| `zen_dojotools_mail` | `zenos.comms.pii_disclosure` (reused) | `whitelist_set` (level 2 — edits the household mail-whitelist cabinet drawer) | — |
| `zen_dojotools_teams` | `zenos.comms.pii_disclosure` (reused) | `send` | — |
| `zen_dojotools_teams` | `zenos.comms.teams_control` | `set` (Availability/Activity — how the user is represented to their org; level 1) | — |
| `zen_dojotools_taskmaster` | `zenos.comms.pii_disclosure` (reused) | `task_create` | — |
| `zen_dojotools_todo` | `zenos.comms.todo_control` | `create`, `update` (level 1, in `zenos_agent_basic`) | — |
| `zen_dojotools_todo` | `zenos.comms.todo_control` | `delete` (level 2 — irreversible item removal) | — |
| `zen_dojotools_calendar` | `zenos.comms.pii_disclosure` (reused) | `create`, `update` | — |
| `zen_dojotools_calendar` | `zenos.comms.calendar_control` | `delete` (level 2 — irreversible event removal) | — |
| `zen_dojotools_ectoplasm` (Spook actions) | `zenos.spatial.room_topology_edit` (reused) | `area_create`/`area_delete`, `area_update`, `floor_create`/`floor_delete`, `floor_update`, `area_assign_device`/`area_unassign_device`, `area_assign_entity`/`area_unassign_entity`, `floor_assign_area`/`floor_unassign_area` (`area_delete`/`floor_delete` at level 2) | — |
| `zen_dojotools_ectoplasm` (Spook actions) | `zenos.registry.lifecycle_control` (reused) | Level 1: `entity_hide`/`entity_unhide`, `entity_rename`, `entity_set_icon`, `entity_set_aliases`, the alias modes for entities, areas and floors, `label_assign_area`/`label_unassign_area`, `label_assign_device`/`label_unassign_device`, `category_assign`/`category_unassign`. Level 2: entity/device/integration enable and disable, `category_create`/`category_delete`, `automation_snooze`/`automation_turn_on_for`, helper create/delete, `entity_set_id`, `schedule_create`/`schedule_delete`/`schedule_set_day`, `timer_set_duration` | — |
| `zen_dojotools_inventory` (Grocy) | `zenos.knowledge.inventory_schema_edit` | Level 1: `userfields_deploy`/`repair`/`create`, `userentities_create`, `locations_add`/`rename`/`update_description`/`metadata_set`/`reparent_bulk`/`hierarchy_rebuild`, `units_add`/`units_update`, `unit_conversions_add`, `shopping_locations_rename`. Level 2: `userfields_delete`, `userentities_delete`, `locations_delete`/`delete_safe`, `unit_conversions_delete`, `catalog_delete_product`, `products_merge`. Stock, products, chores, tasks, shopping and batteries stay ungated | — |
| `zen_dojotools_inventory` (Grocy) | `zenos.knowledge.inventory_asset_edit` | Level 1 or the entity owner's cert: `userobjects_create`, `userentity_values_set`, `link_field_set` (the link cert is chosen by the field: `ha_entity_id` needs `zenos.autovac.setup`, `mealie_ingredient_id` needs `zenos.knowledge.kitchen_catalog_edit`, `crm_company_id` on a shopping list or location needs this cert) (catalog_item needs `zenos.knowledge.catalog_edit`, depreciable_asset and asset_allocation need `zenos.finance.transaction_write`, every other entity this cert). Level 2: a confirmed `userobjects_delete`, always this cert. | `i` |
| `zen_dojotools_kitchen` | `zenos.knowledge.kitchen_catalog_edit` | Level 1: recipe, food, cookbook, organizer and unit writes, `foods_tag`, `notes_resolve`/`notes_promote`, `shopping_list_link`, the sync cases. Level 2: `recipes_delete`, `cookbooks_delete`, `organizers_delete`, `food_delete`, `unit_delete`. | `i` |
| `zen_dojotools_kitchen` | `zenos.knowledge.kitchen_stock_edit` | `recipe_consume`, `waste_log`, `leftovers_to_stock`, `receipt_to_stock` unless dry_run (level 1) | `i` |
| `zen_dojotools_filecabinet` (wiki stack) | `zenos.knowledge.stacks_edit` (reused) | Level 1: `stack=wiki` `create`/`update`/`upsert`/`relabel`, and a `copy` or `move` into the wiki (`destination_stack=wiki`). Level 2: `stack=wiki` `delete`, and a `move` out of the wiki. Reads, searches, a copy out of the wiki and the cabinet stack are not gated by this cert. | `i` |
| `zen_dojotools_ectoplasm` (Spook actions) | `zenos.registry.purge` | `orphan_cleanup` (level 2) | — |
| `zen_dojotools_ectoplasm` | `zenos.registry.read` | `repair_list`, `ghost_list`, `orphaned_db_list` (level 1, read only) | — |
| `zen_dojotools_scribe` | `zenos.knowledge.kfc_publish` | `publish_kfc`, `republish_kfc`, and `patch`/`replace`/`clear_field`/`delete` when the target artifact is an already-published `kfc` | — |
| `zen_dojotools_media_manager` | `zenos.media.prefs_edit` | `prefs_set`, `prefs_apply`, `room_default_set`, `setup` | — |
| `zen_dojotools_media_manager` | `zenos.media.playback_control` | `play_media`, `queue_command`/`queue_remove`/`queue_play_item`/`queue_clear_from_here`/`queue_unfavorite`, `source_set`, `sound_mode_set`, `activity_set`/`activity_apply`/`activity_end` | — |
| `zen_dojotools_library` | `zenos.knowledge.stacks_edit` | Level 1: Paperless-NGX document writes (stacks department). Level 2: `stacks_configure` writes (`set`, `update`, `reset`; `inspect` stays open) | — |
| `zen_dojotools_library` | `zenos.knowledge.catalog_edit` | Physical-item catalog writes (catalog department) | — |
| `zen_dojotools_zenzork` | `zenos.spatial.household_config_edit` | `mode=setup` (north calibration / portal commissioning) only | — |
| `zen_dojotools_boolean` | `zenos.helper.boolean_edit` | `input_boolean`/`switch` writes | — |
| `zen_dojotools_number` | `zenos.helper.number_edit` | `number`/`input_number` writes | — |
| `zen_dojotools_text` | `zenos.helper.text_edit` | `input_text` writes | — |
| `zen_dojotools_select_control` | `zenos.helper.select_edit` | `input_select`/`select` writes | — |
| `zen_dojotools_timekeeper` | `zenos.helper.timer_control` | `timer.*` writes | — |
| `zen_dojotools_water_heater` | `zenos.actuation.water_heater_control` | `water_heater.*` writes | — |
| `zen_dojotools_datetime` | `zenos.helper.datetime_edit` | `input_datetime` writes | — |
| `zen_dojotools_zones` | `zenos.helper.zones_edit` | `zone.*` create/update/delete (read/bearing stay open) | — |
| `zen_dojotools_room_manager` | `zenos.spatial.room_topology_edit` (reused) | `utility` mode's `set`/`delete` (household NFPA/emergency-cutoff registry writes) | — |
| `zen_dojotools_room_manager` | `zenos.room.behavior_control` (reused) | `label_discover`'s `confirm_action=true` bulk-tag-apply path (preview stays open) | — |
| `zen_dojotools_generate_image` | `zenos.media.generate` | Every generation call (costs real API spend per call) | — |
| `zen_dojotools_print_shop` | `zenos.media.print_control` | `configure`, `test_page`, `print_text`, `print_image`, `clean`, `nozzle_check` (`status`/`list_jobs`/`help` stay open) | — |
| `zen_dojotools_persona_editor` | `zenos.identity.persona_write` | `write` and `restore` (level 1); `sign` and `write` with autosign (level 2 and a live ack). `read` and the cert request modes stay open. | — |
| `zen_dojotools_identity` | `zenos.identity.household_admin` | The household and family wiring modes: `adds`, `provision`, `set_default_family` (level 1); `removes`, `set_principal`, `link_partners`, `unlink_partners` (level 2 and a live ack). `provision_member` also needs `zenos.system.cabinet_lifecycle_control` level 1. | — |
| `zen_dojotools_profile_editor` | `zenos.identity.profile_write` | `write` (household/user/family profile mutation; `read` stays open) | — |
| `zen_dojotools_postman` | `zenos.comms.dispatch` | `resolve_and_dispatch` (except life-safety/breakthrough urgency, which always goes), `direct_dispatch`, `author_policy`, `clear_tag` | — |
| `zen_dojotools_systemtools` | `zenos.system.reload_restart` | `ha_restart`, `ha_reload_all` (checked once `confirm=true` is given, in addition to the confirm gate) | — |
| `zen_dojotools_systemtools` | `zenos.system.home_config_write` | Write path of `home_mode`, `quiet_hours`, `work_hours`, `scheduler_anchors`, `guest_mode`, `entertaining` (reads stay open) | — |
| `zen_dojotools_servicedesk` | `zenos.service.admin` (level 2) | `configure` write (saving the Zammad url); a url that is not the stored one also needs a fresh live approval. `inspect` stays open | — |
| `zen_dojotools_rolodex` | `zenos.system.home_config_write` (reused) | `configure` write (url or labels); a url that is not the stored one also needs a fresh live approval. Inspect stays open | — |
| `zen_dojotools_climate` | `zenos.system.home_config_write` (reused) | `envelope` write (`envelope_offer_enabled`, the offer to turn the HVAC off when an exterior door or window stays open). The shutoff and the restore each also wait for a person's Yes on the phone. The status read stays open | — |

`zenos.comms.pii_disclosure` is a shared certification: level 1 gates any action that discloses or transmits household PII outward (mail/Teams send, task/calendar create-update (todo create/update moved to `zenos.comms.todo_control` level 1) since these can carry personal details to shared surfaces); level 2 gates changing the disclosure policy itself (the mail whitelist). It covers the *disclosure* axis only — irreversible deletes (`zenos.comms.todo_control`, `zenos.comms.calendar_control`) and presence representation (`zenos.comms.teams_control`) are separate, independent risk axes with their own certs, and can apply to the same tool as `zenos.comms.pii_disclosure` for different actions.

Every entry in the middle and right columns requires holding the listed certification at the tool's required level as a baseline. The right column additionally requires Section 4's live ack, per call, unless the specific target is covered by a granted allow `cert_scope` (Section 6) — and refused outright, no ack offered, if covered by a `deny` entry instead.

**ZenZork** (the text-adventure engine) holds one narrow cert of its own (above) for its household-config write surface; every other in-game `open`/`close`/`use`/`push`/`pull` that resolves to a real lock or cover routes through `zen_dojotools_locks`/`zen_dojotools_covers` in `dry_run` mode — the game narrates from the same real `cert_scope`/live-ack check this table describes, without ever performing the real actuation. Switch/`input_boolean` interactions (`use`/`push`/`pull`) are preview-only for the same reason, with no dry-run-capable gated tool to route through. See the ZenZork readme's Identity Gate section.

---

## 8. WHY IT WORKS THIS WAY

The catalog (Section 3) is not the security boundary. It was originally built as a hand-maintained file specifically so it could function as one — and that design was deliberately reversed the same day it shipped, in favor of live self-declaration, once it became clear that a second, separately-maintained list of what's grantable is exactly the kind of thing that silently drifts out of sync with what tools actually enforce. A tool can declare anything it wants in its own catalog entry. What actually validates a certification claim, unchanged before and after that reversal, is the live acknowledgment in Section 4. Catalog membership only rejects a flat typo before bothering a human with it.

The live-ack-every-call tier (no standing exception, Section 4's mobile requirement, Section 6's scope-is-still-gated design) exists because a standing certification was judged, deliberately, not to be sufficient authorization for the highest-risk actions on its own. Holding `zenos.actuation.lock_control` says an agent is allowed to operate locks in general. It does not say a specific exterior unlock at a specific moment is wanted. The system asks anyway, every time, because the two questions are different and only a human can answer the second one in real time.

This system does not evaluate whether a given grant is wise. It enforces exactly what was approved, and nothing was ever approved without a real person confirming it on a real device at the moment it mattered. What you approve is your decision to make.

**What this system does not protect against: the cert store itself.** Held certifications live as plain data in the household cabinet — an entry there, not a hardened credential. There is no encryption at rest, no tamper-evidence, and no separation between "the record of what was granted" and "everything else in that cabinet." Anyone with the access level needed to edit cabinet data directly (bypassing the tool layer entirely) could edit a cert entry without ever going through Section 4's live ack. This is a deliberate, function-first sequencing choice, not an oversight: the authorization *logic* — what gets checked, when, and against what — was worth building and shipping now; a genuinely hardened cert store (encryption, tamper-evidence, an out-of-band trust anchor separate from the rest of cabinet storage) is real future work, tracked under Longer-Horizon Work in the [Tron release notes](../releases/tron.md), and will land once the system around it is stable enough to be worth hardening. Today's threat model assumes the household cabinet itself is trusted; that assumption is correct for a single-household local install and would not be for anything more adversarial.

---

## 9. TROUBLESHOOTING

| Symptom | Meaning |
|---|---|
| `error: identity_policy_blocked` | `resolve_caller_identity` did not return an allowed identity — a prerequisite failure upstream of certification entirely. Not a cert problem; check the identity/sim_mode policy gate. |
| `guarded: onboarding_required` | The agent doesn't hold the backstage pass (Section 2.5). Run `zen_flynn_oobe mode=run`; it asks you to approve the agent. A dashboard button or your own Developer Tools call gets this too until the agent is approved. |
| `cert_list` shows `reissue_pending` | The grant is held under a certification's pre-2026.11.0 name. It works until 2026.12; reissue it under the new `zenos.*` name (Section 3). |
| `error: cert_insufficient` | The identity resolved, but the held certification level is below what the action requires (or the certification isn't held at all). Grant it per Section 4. |
| A gated action refuses a specific target with no live ack ever offered | The target is covered by a `deny` scope entry (Section 6) — a hard block, evaluated ahead of the certification check, not something a live ack can override. Remove the `deny` entry (submit it again with `"acl": "remove"`) if it was unintended. |
| `reason: dispatch_failed` on a `cert_req_grant`/`cert_req_revoke`/gated actuation | The live-ack request never reached a real device. Check the household's Postman/mobile notification configuration — this is the Section 4 prerequisite not being met. Before the agent's first approval, the push goes to `notify.admin_devices` (Install Guide Step 3.5); if you can't get a push through at all, use the console override (Section 4). |
| `reason: declined` | A human received the request and answered no. Working as intended. |
| `reason: timeout` | The request dispatched, but no response arrived within the wait window. Check that the device that received the push is actually being watched. |
| `cert_req_grant refused: '<name>' is not declared by any tool's tool_manifest` | The `cert_component` name doesn't match anything in the live catalog (Section 3). Check spelling, or confirm the tool you expect to gate on it actually declares it — run `mode=cert_audit` to see the real current catalog. |

---

*ZenOS-AI Security & Certification System — Operator Reference. Keep this document current with Section 7's table whenever a new tool adopts the identity gate.*
