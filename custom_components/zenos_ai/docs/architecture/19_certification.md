# 19. Certification

A certification is a named capability, held at a level, by an AI persona. A tool that does something consequential declares which certification it requires and at what level, and it refuses the action unless the caller holds it. This is the authorization model ZenOS runs today. It replaced the ACL and session-token design in Volume 1, which never shipped.

Certification came out of a very specific worry. Once an agent can unlock a door, the tool that grants the right to unlock doors cannot be one the agent can reach, or it will simply certify itself and open the lock. It will absolutely figure that out. So the tool that grants certifications is not agent-exposed, every grant needs a human (at the console or through a live acknowledgement), and each tool declares what it requires instead of trusting the caller to say what it holds.

## 19.1 The catalog is declared, not maintained

There is no hand-maintained list of certifications. Each tool declares the certifications it enforces in its own `tool_manifest`, under `certs_required`:

```text
{'cert': 'zenos.comms.calendar_control', 'level': 2, 'modes': ['delete']}
```

`zen_dojotools_manifest mode=cert_audit` fans out across every tool's manifest and assembles the live catalog from those declarations. Granting a certification that no tool declares is refused, which catches typos and dead names. The catalog currently holds 45 distinct certification names across the tool surface.

The declaration and the gate are separate pieces of code, and they can drift. A tool that enforces a mode its manifest does not list will under-report itself in the catalog. `mode=audit_help` and `cert_audit` exist partly to catch that.

## 19.2 Names

Certification names come in two forms.

**Flat names** describe one capability on one tool family: `zenos.actuation.lock_control`, `zenos.actuation.cover_control`, `zenos.actuation.security_control`, `zenos.actuation.lighting_control`, `zenos.comms.calendar_control`, `zenos.comms.pii_disclosure`.

**Dotted names** live in the `zenos.*` namespace and form a hierarchy: `zenos.media.generate`, `zenos.media.print_control`, `zenos.media.playback_control`, `zenos.comms.dispatch`, `zenos.identity.profile_write`, `zenos.system.reload_restart`, `zenos.system.home_config_write`.

Dotted names inherit by prefix. Holding a parent node satisfies a check against any descendant at a dot boundary: holding `zenos.media` at level 2 satisfies a check for `zenos.media.playback_control` at level 2. When a caller holds both a parent and a more specific child, the most specific match wins, so a narrow grant can restrict below what a broad grant would imply. A flat name only ever matches itself. The resolution lives in `resolve_caller_identity` (Chapter 18).

The prefix rule is ZenOS's own. OIDs nest the same way when they are allocated, but X.509 certificate validation matches policy identifiers exactly, so a real certificate will carry the specific identifier that was granted, and the prefix rule stays ZenOS's to apply. The OID shape itself is not an accident. The dotted names are OID-shaped on purpose, because they are meant to become real object identifiers. Shaping them that way now means that when the OID space arrives, nothing has to be renamed and no granted certification has to be migrated. The code is already speaking the format it will need.

> **Not yet built.** A registered OID space for ZenOS is being pursued. Once it exists, the dotted certification tree maps onto real object identifiers under that arc, so a certification can travel as a standard policy identifier in a real certificate, not only as a name in a cabinet drawer. The dotted names in use today are the human-readable form of that tree.

The certification entry is shaped the same way, and for the same reason (Chapter 5):

| X.509 | ZenOS today |
|---|---|
| Certificate policies | The dotted certification name |
| Name constraints, permitted and excluded subtrees | Scope `allow` and `deny` entries |
| Subject | The persona cabinet the certification is written to |
| Issuer | CertAdmin, with a human's live acknowledgement or console presence |
| Validity period | `not_before` and `not_after`, one year, on every new grant since 2026.11.0; not enforced |
| Revocation checked at use | Explicit revoke only |

> **Not yet built.** The structure maps onto a certificate. The cryptography and most of the lifecycle do not exist yet: nothing is signed, nothing is checked against a revocation list at the moment of use, and the validity period every new grant records is not enforced. Those arrive with the certificate authority the entry is shaped for.

## 19.3 Levels

A level is an integer, 1 and up. A gated action declares the minimum level it needs, and holding the certification at or above that level satisfies it. Levels have no global meaning. Each tool defines its own scale, typically putting a destructive or broader action one level above the ordinary one:

| Tool | Certification | Level 1 | Level 2 or higher |
|---|---|---|---|
| Mail, Teams | `zenos.comms.pii_disclosure` | send (Mail `create`, Teams `send`) | edit the mail whitelist (2) |
| Calendar, To Do | `zenos.comms.calendar_control`, `zenos.comms.todo_control` | (none defined) | delete (2) |
| Infra | `zenos.infra.container_control` | (none) | restart or start (2); stop or remove (3) |
| Room Manager | `zenos.spatial.room_topology_edit` | structural edits | delete an area (2) |

## 19.4 Where certifications live

Certifications are stored on the AI persona that holds them: the persona's cabinet, drawer `zen_ai_certs`, under `kfc_certifications`, keyed by certification name. Each entry records:

| Field | Meaning |
|---|---|
| `level` | The level held. |
| `certified` | The date it was granted. |
| `not_before`, `not_after` | The validity period in UTC, with the X.509 field names: issue time, and one year later. Recorded on every new grant since 2026.11.0. Nothing enforces it yet. |
| `tool` | The tool the grant was issued against. |
| `scope` | Optional per-target scope entries (19.5). |
| `constraints` | Optional additional restrictions, interpreted by the consuming tool. |
| `st` | The pipeline stages the grant covers, one letter each (below). Absent means interactive only. Since 2026.11.0. |

> **Not yet built. In progress.** Certifications move out of the persona's cabinet into a secure enclave cabinet built only to hold them. Nothing outside the enclave reads a certification directly. A caller gets controlled access through a representative token instead. A session is one Home Assistant conversation, identified by its conversation ID, and the token is derived from that ID, salted and hashed. Sessions are short on purpose: they dissolve hard five minutes after they start, by the clock. The token's expiry is fixed at the session's start plus five minutes and thirty seconds, a grace window and never longer. The certification never leaves the enclave; the token stands in for it while the session lasts. It is also the missing half of session binding (Chapter 18): a token bound to a session is what lets the session, rather than a default, decide whose certifications apply.
>
> 2026.11.0 laid two pieces of the ground. The vault is now a required system cabinet that takes writes only from Identity and is read only through the admin door, and it holds the cert catalog cache. And a persona's `zen_ai_certs` drawer takes writes only from tools, a lock no cabinet rule can loosen. The grants themselves still live in the persona's cabinet, and the token is not built.

`zen_dojotools_identity mode=cert_list` answers two questions in one call: what certifications exist (the live catalog) and what the resolved caller actually holds.

### Where a grant may be used

A certification used to answer one question: may the agent do this when someone asks? Some of the agent's work happens with no one asking. The summarizer reads the house and, at the end of a run, may decide to act. Until 2026.11.0 that work answered to two lists in the system cabinet, one for the tools a run could read from and one for the acts it could take. Neither list said which agent was acting, and neither went through a person.

Since 2026.11.0 a grant names the stages it covers:

| Letter | Stage |
|---|---|
| `i` | interactive: someone asked |
| `l` | live drawer |
| `s` | Ninja seed: what a summary run reads first |
| `e` | Ninja emit: the act at the end of a run |
| `m` | SuperSummary |
| `c` | scheduler |

A grant without `st` is interactive only, so every grant made before then means exactly what it meant. Each tool declares which stages its certifications allow (`st_ok`), and a grant can't name a stage its tool doesn't. Outside interactive use, only an exact grant counts. The parent rule from 19.2, where `zenos.media` covers `zenos.media.playback_control`, never reaches into the background. Adding a stage is a grant like any other: it goes to a phone, and the prompt says what it means in plain words, "in the background, with no one asking".

The seed side is declared rather than granted. A tool lists the read modes a run may start from, and the summarizer refuses any other before the model sees anything. A seed mode that reads private data also names a read certification, which the agent must hold for stage `s` (Chapter 14.6). The act side is a certification: the target tool names the one cert whose stages include `e`, and the agent responsible for the household (Chapter 20) must hold it with stage `e`. Today those are Postman's `zenos.comms.dispatch`, Camera's `zenos.security.camera_scan`, and the summarizer's own `zenos.pipeline.chain`. A refused act is written onto the component's summary with what to grant, so the refusal is visible where the decision was made.

> **Not yet built.** The two old lists still work through 2026.11.0 as a bridge, stamped legacy each time they are used, and are removed in 2026.12. All six stages are defined, and a tool can allow any of them. In 2026.11.0 three are checked beyond interactive use: the summarizer's seed step (read certs and a component's minimum level), its emit step, and FileCabinet's live drawers. Two tools allow the live-drawer stage so far, each for its summary: Print Shop and, as of 2026.12, Autovac, so a live drawer can read a certified tool that isn't on FileCabinet's whitelist. SuperSummary and the scheduler still run as they did.

**Validity is enforced (2026.12.0).** Every grant records `not_before` and `not_after`, in UTC. An expired or not-yet-valid entry does not count as held, whether the question is `cert_held` or who the caller is, and a date that cannot be read fails closed. Three separate steps keep the window honest. **Maintenance** runs at every boot, after a new cert index build and daily: it renames flat legacy names to dotted ones, caps a grant above the declared maximum, dates an undated legacy grant (a three month window from the day it was migrated, once) and drops a legacy grant whose valid successor is already held. It never extends or revives a grant. **Renewal** is explicit: inside a 90 day window, one cert at a time, for up to 365 days, bound to evidence and a person's approval of that cert and term. **Enforcement cutover** moves the read-cert gate from audit to enforce the same way, with evidence and a fresh approval. Nothing consults a revocation list; a grant stays in force until it expires or is revoked explicitly.

## 19.5 Scope

A certification can carry scope: a list of entries naming specific targets and what the grant means for each one.

```text
{'entity': 'lock.front_door', 'acl': 'allow'}
{'entity': 'lock.back_door',  'acl': 'deny'}
```

The shared `cert_scope_check()` macro in `zen_os_1.jinja` answers one question for a given target: `allow`, `deny`, or `default` (not mentioned). Tools use that answer in two ways.

**`deny` is a hard block.** A target covered by a `deny` entry is refused outright, ahead of any other check, and no live acknowledgement is offered. This is how you certify an agent for locks in general while guaranteeing it can never touch one specific door.

**`allow` covers the per-call acknowledgement.** Tools with a "ask a human every time" tier (exterior unlocks, opening a barrier-class cover, disarming the alarm, destructive container actions) skip that ask for targets the caller's scope explicitly allows. Targets not mentioned still ask. If a single call touches both covered and uncovered targets, the whole call asks. It never splits into a partial silent action.

> **Not yet built.** CertAdmin records a `waives_live_ack` flag on scope entries, and setting it requires a live acknowledgement, `confirm_action: true`, and a verbatim acknowledgement phrase. No gated tool reads that flag today. The tools treat any `allow` scope entry as covering the per-call ask, so the effective control is the scope grant itself, which does require a live acknowledgement to issue. Making the tools require `waives_live_ack` specifically is an open design decision.

## 19.6 Bundles

A bundle is a named set of certifications granted together, with one live acknowledgement instead of one per member. Bundles come from three sources, which `cert_audit` merges into one view:

1. **Policy:** Basic, Steward and Advanced are derived from one approved policy (`bundle_policy`). For each member it fixes the level and the stages a bundle grant may give, so a broad request is cut to the member's ceiling and the approval says what was cut. A stage or level already held is never lowered.
2. **Declared:** a `bundle` tag on a certification's own entry in a tool's `certs_required`. Changing it requires a code change. `zenos_agent_background` is declared this way.
3. **Custom:** the household cabinet's `cert_bundles_custom` drawer, editable at runtime through `zen_admintools_certadmin mode=cert_bundle_set`, or by an agent that holds `zenos.identity.bundle_manage` through Persona Editor, each edit behind its own live acknowledgement. This is the place for sets that must be editable without a redeploy, such as a recovery set. Names beginning `zenos_agent_` are reserved.

Outside the policy bundles a grant is deliberately simple: uniform level, no per-member scope, no per-member constraints. Anything finer than that is a set of single grants.

| Bundle | Certs | What it is |
|---|---|---|
| `zenos_agent_basic` | 18, level 1 (to-do at 2), interactive | The backstage pass and routine, reversible control: lights, scenes, covers, climate, water heater, locks, displays, media, helpers and timers, to-do, and the weather and spa reads |
| `zenos_agent_steward` | 21, level 1 | Running the house: alert and camera alert policy, house settings, profiles, room behavior, zones, sending notifications, and the fourteen read certs the background summaries need |
| `zenos_agent_advanced` | 5, level 1, interactive | Structure and physical security: registry cosmetics, room topology, Grocy schema, the security system, and clearing a room out of Paused |
| `zenos_agent_onboarding` | 37 | Basic and Steward together (two reads are in both). What Flynn requests with one live acknowledgement when onboarding starts |
| `zenos_agent_background` | 12 | The model-spend and decision certs, so one approval covers background summaries and decisions (stages `isc`) |
| `zenos_agent_autonomous` | derived | Every certification whose tool allows the Ninja emit stage; granting it adds that stage along with interactive use and never lowers a level already held. It is the only bundle that adds the emit stage by default |

Nothing requests advanced or background automatically beyond what the onboarding and seed asks below describe; a person grants them. What the enabled summaries, acts and model spend need is computed from what runs (`seed_requirements`), and the ask goes through the stock bundles, once per bundle that holds a missing cert. Admin certifications are never bundled. Anything else is a custom household definition.

## 19.7 What a denial looks like

A tool that refuses an action for lack of certification builds its answer with the shared `cert_denial()` macro, so every denial in the system has the same shape: `status`, `error` (for example `cert_insufficient` or `identity_policy_blocked`), a human-readable `message`, `can_request`, and `request_via`.

Here is a denial as Friday relays it:

<p align="center">
  <img src="images/ch19_cert_denial.jpg" width="420" alt="Friday reports that Spotify is paused on a speaker, showing a different track than the requested playlist. Asked to switch to the playlist, she replies that playback control is locked behind the media-playback certification, so the playlist did not start and the speaker is unchanged." />
</p>

*Friday asked to switch a speaker to a playlist without holding `zenos.media.playback_control`. She calls Media Manager, it refuses, and she relays the refusal plainly: which certification is missing, that nothing started, and that the device is unchanged. Real 2026.10.0 output, September 2026; a device name redacted.*

`can_request` is computed centrally from the identity policy alone: true unless the caller's identity was itself blocked. No tool decides for itself whether a caller is eligible to ask. A tool requires the certification. Whether the caller may request it is the certification system's question, answered in one place.

## 19.8 How the agent knows what it may do

A denial in a conversation is easy: the tool answers, and Friday relays it. A denial in the background is harder. When a summarizer run is refused for a certification, nobody is in the conversation to hear it, and a notification is not something the agent can read back. So the refusal is written where the agent already looks. The run stamps `last_refusal` on the component's Kata: the reason, the certification, the level and stage it needed, and why the agent fell short (`none`, `level` or `stage`, or `not_onboarded` when it has no pass at all). The last good summary stays, and the next good run clears the stamp.

`sensor.zen_agent_health` rolls that up. `onboarding_required` means the agent boots but has no backstage pass, so every tool's gate refuses it (Chapter 20). `restricted` means it is onboarded and working, but something is held back: a component refused for a certification, an act blocked, or an identity policy that blocks every check. Restricted never alerts. An agent with one locked component is still up.

The health report's `certs` section is the part that matters most, because it says whose problem a gap is:

* **Agent side.** A certification the household's responsible agent lacks, with the level and stage it needs and what it holds back. A grant fixes it, so the agent may ask, and the report names the request.
* **System side.** A problem no grant can fix: the identity policy blocks the caller, the responsible agent is not onboarded, the cabinet access schema is behind, the vault is missing, or the approval path is broken. The rule is to tell a person and request nothing.

That second rule closes a loop I did not want. An agent that answers every refusal by asking for a certification will keep asking for one that cannot help, and a person will eventually approve something just to make it stop. Approval fatigue is how a careful system gets talked out of being careful. The health report draws the line, so the agent knows when the answer is a grant and when it is a person.

A certification is one control. It is not the whole of authority, and the next chapter is how the controls stack.

<!-- where -->
## 19.9 Where to look

Every claim in this chapter can be checked in the code. These are the places to start.

* Certificates declared by each tool, the catalog built from them: [`dojotools_locks.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_locks.yaml) (`'cert': 'zenos.actuation.lock_control'`). Docs: [zen_dojotools_locks_readme.md](../scripts/zen_dojotools_locks_readme.md).
* Scope resolution and the shared denial shape: [`zen_os_1.jinja`](../../../../custom_templates/zenos_ai/zen_os_1.jinja) (`macro cert_scope_check`, `macro cert_denial`). Docs: [zen_os1_jinja.md](../custom_templates/zen_os1_jinja.md).
* Granting and revoking: not agent-exposed, and every write needs a live acknowledgement or the console: [`dojotools_certadmin.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_certadmin.yaml) (`cert_req_grant`, `mcp_exposed`). Docs: [zen_admintools_certadmin_readme.md](../scripts/zen_admintools_certadmin_readme.md).
* Stages on a grant, and the caller check that reads them: [`zen_identity.jinja`](../../../../custom_templates/zenos_ai/zen_identity.jinja) (`macro cert_stages`, `macro caller`). The summarizer's seed and emit checks: [`dojotools_summarizers.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_summarizers.yaml) (`seed_tool_not_authorized`, `emit_stage_not_granted`). Docs: [Security & Certification manual](../getting_started/security_certification_manual.md#64-stages).
* What the agent may do, and whose problem a gap is: [`zenos_agent_health.yaml`](../../../../packages/zenos_ai/sensors/zenos_agent_health.yaml) (states `onboarding_required`, `restricted`), [`dojotools_systemtools.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_systemtools.yaml) (`zen_health_report`, `certs`), and `last_refusal` in [`dojotools_summarizers.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_summarizers.yaml). Docs: [Health sensors](../sensors/readme.md), [zen_dojotools_systemtools_readme.md](../scripts/zen_dojotools_systemtools_readme.md).
* Where a persona's certificates live: [`dojotools_certadmin.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_certadmin.yaml) (`zen_ai_certs`). Docs: [zen_admintools_certadmin_readme.md](../scripts/zen_admintools_certadmin_readme.md).
<!-- /where -->

<!-- nav -->
---

[← Principals](18_principals.md) · [Contents](00_toc.md) · [Doc hub](../readme.md) · [The Authority Ladder →](20_the_authority_ladder.md)
<!-- /nav -->
