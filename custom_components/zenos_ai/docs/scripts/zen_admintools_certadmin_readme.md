# Zen AdminTools CertAdmin — v1.18.1

> **2027.1.0 (1.18.0, 1.18.1):** `mode=expiry_check` warns once at 30, 7 and 1 days before a grant ends and once when it has expired, as Alert Manager alert `cert_expiry`; Flynn runs it daily and nothing is renewed. A grant refused for a missing cert index says to run Manifest `mode=cert_audit` and read `index_error`.

> **2026.12.0 (1.17.0):** the `zenos_agent_parity` bundle is retired. Enforcement readiness reads `seed_requirements` and `seed_components` from the cert index: the certs the enabled summaries, acts and model spend need. A computed list, nothing grants it. The blocker is `seed_requirements_empty_or_index_missing` and the count key is `seed_certs`. A grant of `zenos_agent_background` defaults to stages `isc`, and `zenos_agent_autonomous` to `ie`. Existing grants keep their old `granted_via_bundle: zenos_agent_parity` text as history; nothing reads it for access.

> **2026.12.0 (1.10.0 to 1.16.1):** the certificate lifecycle.
>
> - **Bundles come from one policy (1.11.0).** A grant of `zenos_agent_basic`, `zenos_agent_steward` or `zenos_agent_advanced` is cut per member by the policy in `zen_identity.jinja`: a broad `cert_stages` request is reduced to the stages that member may have in that bundle, and a level to the member's ceiling. A stage or level already held is never lowered. The approval text and the answer say what was cut (`stages_bounded`, `level_ceiling`).
> - **Custom bundles (1.10.0, 1.16.1).** `cert_req_bundle_set` and `cert_req_bundle_remove` edit a custom bundle. They are reached only through Persona Editor, which checks `zenos.identity.bundle_manage` first, and each operation needs its own live approval. Names starting `zenos_agent_` are reserved: they cannot be created or edited, and a standard bundle cannot be removed, but a retired custom definition of that family can be removed. Grants are not touched.
> - **Maintenance (1.12.0, 1.14.0, 1.16.0).** `cert_maintenance` runs at every boot census, after a new cert index build and daily. Per agent cabinet it renames flat legacy names to their dotted names, caps a grant above the declared maximum to the maximum, gives an undated legacy grant `not_before` = its migration date and `not_after` three calendar months later (once), and drops a legacy grant whose valid dotted successor is already held. It never renews, extends or revives a grant. Each cabinet gets a backup before the write, a readback after it, and a restore if the readback fails.
> - **Renewal (1.15.0).** `renewal_status` lists the grants inside the 90 day window (read-only). `renewal_apply` renews one cert: it needs the `evidence_ref` from the status call, a term up to 365 days (`validity_days`) and a person's approval of that cert and term. It is not available outside the window and never revives an expired grant. Through Persona Editor it is `renewal_request`.
> - **Enforcement cutover (1.13.0, 1.13.1).** `enforcement_status` returns the readiness of the read-cert gate with an `evidence_ref`. `enforcement_apply` changes `seed_cert_mode` only with that exact reference and a fresh approval of the transition, recomputes after the answer, and records the change. Audit mode stays until it is applied. Through Persona Editor it is `enforcement_request` (cert `zenos.system.enforcement_cutover`). The readiness check tests each read cert at the stage its tool allows.

> **2026.12.0 (1.9.2):** the new stock bundle `zenos_agent_background` (the model-spend and decision certs) is granted with stages `isc` by default, so one phone approval covers summaries, interactive use and scheduled decisions. Each member still takes only the stages its tool allows, and a level already held is never lowered. The level is `cert_level` (default 2), capped at each member's maximum: `zenos.decision.use` goes to 3, so pass `cert_level=1` to keep it at 1.

> **2026.12.0 (1.9.1):** a bundle regrant keeps each member's scope, constraints, waiver and held stages. It starts from the grant the member already has, and rewrites only its level, validity, tool and the bundle tag.

> **2026.12.0 (1.9.0):** a grant reads only the tools that declare the requested cert or bundle, so the approval reaches your phone quickly however many tools are installed. The first grant after an upgrade can answer that the cert catalog is refreshing; ask again. Requests and answers are logged as `zen_event`.

> **2026.11.1 (1.8.4):** `cert_audit` skips `zen_dojotools_persona_editor` when it reads the catalog, so a grant no longer logs a "Disallowed recursion" warning.
>
> **2026.12.0 (1.8.5):** the `cert_stages` help names both tools that allow stage `l`: Print Shop and Autovac.

> **2026.11.0:** The `zenos_agent_parity` bundle (built by `cert_audit` from what your enabled summaries actually need) is granted with stages `ise` by default, and each member gets only the stages its tool allows: read certs `is`, emit certs `ie`. Retired in 2026.12.0 (1.17.0); see [Read certs](../getting_started/security_certification_manual.md#66-read-certs-and-seed-requirements).

*Admin-only cert issuance/revocation authority for AI persona (ai_user) cabinets*

---

> **Response envelope (2026.10.0):** `zen_admintools_certadmin` returns the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

## Overview

**Admin-only — not MCP-exposed (`mcp_exposed: false`).** Never reachable by an agent, even indirectly through MCP. Run via HA Developer Tools → Services.

`cert_req_grant`, `cert_req_revoke`, and `cert_list` were moved out of `zen_dojotools_persona_editor` (agent-facing, MCP-exposed) and into this new admintools script. persona_editor's three cert modes now **delegate here**, forwarding only the fields they already declared (`target`, `cert_component`, `cert_level`, `cert_tool`, `cert_constraints`, `cert_scope`, `stats_patch`, `caller_token`). persona_editor's own field schema never declares `waives_live_ack` or `ack_phrase`, so there is nothing for an agent calling persona_editor to pass through even if it tried — that absence is a hard exclusion, not a permission check layered on top of it.

`zen_dojotools_manifest mode=cert_audit` also reads through this same cert-drawer path for `my_certs` — it's a read-only consumer, not a delegate; certadmin owns all writes.

---

## New Capability: `waives_live_ack`

`cert_req_grant` only. Lets a household admin issue a scoped exemption from a cert's live-ack requirement (e.g. "don't ask me every time I open the garage door") **without** softening the cert system itself — nothing about the underlying gates, catalog, or default live-ack behavior changes. It's purely additive: an operator can request it, `cert_scope` still bounds it to specific entities/areas (never global), and it costs three independent layers of friction, **all required together**:

1. The existing live-ack gate `cert_req_grant` already required — a real human approves on their device, same as every other grant. This alone proves a live operator is in the loop right now, not just "some caller reached this script."
2. `confirm_action: true`
3. `ack_phrase` must equal, verbatim: `I UNDERSTAND THIS CERT BYPASSES ACKNOWLEDGEMENT` — same shape as the `run_repair`/label-repair `force_ack` pattern elsewhere in this codebase, deliberately a full sentence rather than a boolean so it can't be set by accident or copy-pasted from an unrelated confirm.

Missing any one of the three **silently drops the flag** — the grant still proceeds as a normal, non-waiving `cert_req_grant` rather than erroring. A half-satisfied bypass request degrades to the safe default instead of refusing the whole call. The response's `waives_live_ack_granted` and `waives_live_ack_note` fields report which of the two outcomes actually happened.

Because persona_editor's schema structurally cannot pass `waives_live_ack`/`ack_phrase`, obtaining a waiver requires calling certadmin directly as an operator — there is no agent-reachable path to it.

---

## Console-Admin Bypass (`cert_req_grant`)

The bypass is **off by default**. It applies only when both are true:

1. The call carries a real logged-in `context.user_id` (resolved through `zen_dojotools_identity mode=whoami`), and
2. The operator has enabled the `cert_admin_console_bypass` flag on the system cabinet.

Otherwise `cert_req_grant` goes through the normal `request_live_ack` flow. When both hold, the grant proceeds with `_cg_approved: true` and a reason of `console_admin_bypass user_id=<id> person=<person>`. A missing drawer means disabled, and only an explicit `true` counts.

The flag is written only by `zen_admintools_prompt_loader mode=cert_bypass` (`action_type=enable|disable`, `status` to read). Writes require a console session and are not reachable from automations or agent calls; the prompt loader is not exposed to MCP.

The bypass exists for installs with no working notify target, which could otherwise never approve a cert grant.

> **Note.** Home Assistant exposes no admin-status check to templates, so the flag is the operator's explicit opt-in and the strongest gate available. With it on, an MCP client's service account (which also carries a `context.user_id`) is indistinguishable from a human at the console. Leave it off unless you need it.

This is not a full admin-role check — HA has no built-in `is_admin()` template function — it only distinguishes "a real logged-in session drove this call" from "an automation/agent did, with no human in the loop." A fuller per-user admin-role design is tracked separately and not yet built.

---

## Modes

| Mode | Description |
|------|-------------|
| `help` (default) | Structured reference: all modes, field descriptions, the exact `ack_phrase` text. |
| `cert_req_grant` | Grant/update a KFC certification on `target=` (default AI user cabinet if omitted). Requires `cert_component` + live-ack approval. `cert_stages` sets where it may be used. `waives_live_ack=true` additionally requires `confirm_action=true` + exact `ack_phrase`. |
| `cert_req_revoke` | Revoke a certification. Requires `cert_component` + live-ack approval. With `cert_stages`, drops only those stages and keeps the grant. |
| `cert_list` | List all certifications + stats on `target=`. Read-only, no live-ack. |
| `cert_bundle_set` / `cert_bundle_remove` | Operator: create, replace or delete a custom bundle's member list. Each needs its own fresh live ack. |
| `cert_req_bundle_set` / `cert_req_bundle_remove` | The same edit for a custom bundle, reached only through Persona Editor with `zenos.identity.bundle_manage`. Reserved `zenos_agent_` names can be set by neither, and a standard bundle cannot be removed. |
| `cert_maintenance` | Operator and boot only. Renames legacy flat names, caps over-level grants, dates undated legacy grants, drops superseded legacy grants. Never renews or revives. |
| `renewal_status` | Read-only. Grants inside the 90 day renewal window, with eligibility and an `evidence_ref`. |
| `expiry_check` | Operator and boot only. Warns about grants that end within 30 days or have ended. Changes no grant. |
| `renewal_apply` | Renew one cert for up to 365 days (`validity_days`). Needs the `evidence_ref` and a person's approval of that cert and term. Not renewable outside the window. |
| `enforcement_status` | Read-only readiness of the read-cert gate (`seed_cert_mode`), with an `evidence_ref`. |
| `enforcement_apply` | Change `seed_cert_mode` to `enforcement_mode` (default `enforce`). Needs the `evidence_ref` and a fresh approval; recomputed after the answer. |
| `tool_manifest` | UMP self-description (`zenos_manifest.jinja` contract). |

---

## Fields

| Field | Type | Default | Description |
|---|---|---|---|
| `mode` | select | `help` | `cert_req_grant` \| `cert_req_revoke` \| `cert_list` \| `cert_bundle_set` \| `cert_bundle_remove` \| `cert_req_bundle_set` \| `cert_req_bundle_remove` \| `cert_maintenance` \| `renewal_status` \| `renewal_apply` \| `expiry_check` \| `enforcement_status` \| `enforcement_apply` \| `tool_manifest` \| `help` |
| `target` | text | `''` | Explicit target `ai_user` cabinet entity_id. Omit to resolve the default AI user. Refuses (does not fall back silently) if an explicit value is passed but doesn't resolve to a real entity. |
| `cert_component` | text | `''` | `kata_key` of the KFC to certify. Required for `cert_req_grant`/`cert_req_revoke`. |
| `cert_level` | number (1–4) | `2` | 1=Observer, 2=Advisor, 3=Operator, 4=Autonomous. |
| `cert_stages` | text | `''` | Where the grant may be used: stage letters (`i` interactive, `l` live drawer, `s` Ninja seed, `e` Ninja emit, `m` SuperSummary, `c` scheduler) or stage names, e.g. `ie`. On `cert_req_grant` it is the grant's whole stage set, and each stage must be allowed by the cert's tool (catalog `st_ok`); omit it to keep the stages already held (interactive for a new grant). On `cert_req_revoke` it drops only these stages. Unknown stages are refused before any ack. |
| `cert_tool` | text | `''` | Script or tool used by this persona for the KFC. Optional. |
| `cert_constraints` | text (multiline, JSON array) | `''` | Actions requiring explicit per-action confirmation, even with this cert. |
| `cert_scope` | text (multiline, JSON array) | `''` | Per-target exemptions from a cert's live-ack requirement. Each item is either a bare `entity_id` string (shorthand for allow) or a `{"entity": "...", "acl": "allow"\|"deny"\|"remove"}` object. **Merges** into any existing scope for this `cert_component` — does not replace it. `acl="remove"` deletes one entity from the merged scope without a full `cert_req_revoke`. |
| `waives_live_ack` | boolean | `false` | `cert_req_grant` only. See **New Capability** above — requires `confirm_action: true` and exact `ack_phrase` together, in addition to the normal live-ack approval every `cert_req_grant` already requires. |
| `confirm_action` | boolean | `false` | `waives_live_ack` only — one of the three required gates. |
| `ack_phrase` | text | `''` | `waives_live_ack` only — must equal verbatim: `I UNDERSTAND THIS CERT BYPASSES ACKNOWLEDGEMENT`. |
| `evidence_ref` | text | `''` | `renewal_apply` and `enforcement_apply`: the reference the matching status call returned for this exact change. A stale or missing reference changes nothing. |
| `validity_days` | number (1–365) | `365` | `renewal_status`, `renewal_apply`: the renewal term in days from the renewal. It can only shorten. |
| `enforcement_mode` | text | `enforce` | `enforcement_status`, `enforcement_apply`: the proposed mode of the read-cert gate, `audit` or `enforce`. |
| `stats_patch` | text (multiline, JSON) | `''` | Optional deep-merge patch into this cert's `stats` block. |
| `caller_token` | text | — | Opaque token passed through by the caller for correlation. Not interpreted by this script. |

---

## Behavior Notes

- **Catalog check** (moved verbatim from persona_editor's `cert_req_grant`): `cert_component` must be declared by some tool's own `tool_manifest` `certs_required` — there is no separate hand-maintained catalog. `cert_req_grant` calls `zen_dojotools_manifest mode=cert_audit` to read the live catalog and refuses with the list of available components if `cert_component` isn't in it.
- **Plain approval prompts.** The live ack reads "<agent> asks to: <description> (<cert>, level N). Approve?", using the cert's short `description` from the catalog (its cert name when the description is empty). A bundle grant lists each member by its description; revokes and bundle create, change and delete read the same way.
- **Renamed certs (2026.11.0).** A grant under a renamed cert's new `zenos.*` name replaces a grant held under its old flat name and keeps its scope; a bundle grant drops its members' old-name grants. The alias map is `cert_aliases()` in `zen_identity.jinja`, removed in 2026.12.
- **Stages (2026.11.0).** A grant stores its stages as `st`, in the fixed order `ilsemc`, and omits it when interactive only, so a grant without `st` behaves as it always did. Outside `i`, only an exact grant counts, never a parent cert. The phone prompt names each background stage in plain words. A re-grant without `cert_stages` keeps the stages already held, and a bundle grant keeps each member's.
- **Bundle grants take `cert_stages`** (v1.6.0). The requested stages are added to each member whose tool allows them, and a level the agent already holds is never lowered. `zenos_agent_autonomous` (every cert whose tool allows the Ninja emit stage, derived by `cert_audit`) adds `ie` by default, so one approval lets the agent act from the background summarizer. The prompt says so: "It may do these from: Ninja emit, in the background with no one asking."
- **Dates.** Every grant records `not_before` (issue time) and `not_after` (one year), UTC. Expiry is enforced (2026.12.0): an expired or not-yet-valid entry does not count as held, and a date that cannot be read fails closed. Renewal is the explicit `renewal_apply` path; nothing extends a grant on its own.
- **Console user.** The console-admin bypass reads the logged-in user from the call's own session (`context.user_id`), because `whoami` shows nothing about the console before the agent holds its pass.
- **Live-ack is unconditional** for both `cert_req_grant` and `cert_req_revoke` — requesting `waives_live_ack` does not skip it; it's layer 1 of the 3 required for the waiver itself.
- **Scope merge, not replace**: `cert_req_grant` merges `cert_scope` entries into any existing scope for that component (ported verbatim from persona_editor). When `waives_live_ack` is actually granted, `waives_live_ack: true` is stamped only onto the merged scope entries that were part of *this* request — existing entries from prior grants keep whatever waiver state they already had unless re-listed in the current call.
- **Target resolution**: refuses if an explicit `target` doesn't resolve to a real entity, or if no default AI user cabinet resolves and none was given — never silently writes to a nonexistent cabinet.
- Certification and revocation both write through `script.zen_dojotools_filecabinet` (`mode: create`, `force_action: true`) to the `zen_ai_certs` drawer.

---

## Expiry warnings (1.18.0)

Flynn runs `expiry_check` once a day from 09:00, catching up if Home Assistant was off. It reads every cabinet and warns once per grant at 30, 7 and 1 days before the end date and once when it has ended, as one Alert Manager alert, `cert_expiry` (`error` severity at 1 day or expired, otherwise `warn`). The alert clears when nothing is due. What was already said is kept in the `cert_expiry_notices` drawer of the system cabinet. Nothing is renewed automatically: renew with `renewal_request` before the end date; an expired grant needs a fresh one.

An expired grant no longer satisfies a check, reads as `held: false` with `cert_state: expired` in certificate lists, and a refusal names the date it ended.

## Related

- `zen_dojotools_persona_editor` — its `cert_req_grant`/`cert_req_revoke`/`cert_list` modes are thin delegates to this script; it is agent-facing and MCP-exposed, this is not.
- `zen_dojotools_manifest mode=cert_audit` — read-only consumer of the same cert-drawer path, surfaces `my_certs`.
- `zen_dojotools_identity mode=request_live_ack` — the live-ack chokepoint used by both `cert_req_grant` and `cert_req_revoke`.
