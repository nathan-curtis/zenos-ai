# Zen DojoTools Office — Teams v1.4.0 · Mail v5.3.5

> **2027.1.0:** (Teams 1.4.0, Mail 5.4.0) reading needs its own cert: `zenos.comms.mail_read` for Mail `list` and `read`, `zenos.comms.teams_read` for Teams `read`. Neither is in a bundle. Calls no user started pass. Sending is unchanged.

> **2026.12.0 (5.3.5):** `mode` is the operation selector for Teams and Mail, as in every other tool. `action_type` still works as a deprecated alias and is no longer required; if both are given, `mode` wins. The tables below name the operation as `action_type` and read the same with `mode`.

> **2026.12.0 (Mail 5.3.3):** `list` and `read` answer `status: mail_unavailable` when the inbox can't be read, instead of an empty success or `not_found`. The reason is `no_mailbox` (no sensor carries both the `default` and `e_mail` labels) or `mailbox_unavailable` (the inbox sensor is unavailable or unknown), and the message says it is not an empty inbox. A readable inbox answers as before, and a healthy empty inbox is still a success with a count of 0.

> **2026.12.0 (5.3.2):** Teams `send` and status set answer `teams_unavailable`, with nothing sent or changed, when the chat or status entity is unavailable.

*M365 Teams and Mail tools for Home Assistant*

---

> **Response envelope (2026.10.0):** `zen_dojotools_teams` and `zen_dojotools_mail` return the standard OS envelope — `{status, mode, tool, result, system_message, caller_token}` (see [`envelope()`](../custom_templates/zen_os1_jinja.md#envelopestatus-mode-result-tool-caller_token--canonical-response-shape)). The response fields documented on this page live under `result`; top-level `status` is the generic `success`/`error` execution status. Read `.result` when consuming a response via `response_variable`.

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

`dojotools_office.yaml` contains two Microsoft 365 scripts: `zen_dojotools_teams` and `zen_dojotools_mail`. Both follow the standard DojoTools multitool pattern and return all responses as structured JSON.

Calendar (`zen_dojotools_calendar`) and Todo (`zen_dojotools_todo`) were split out to their own files in 2026.6.0 'Clue' and are no longer part of this module.

---

## zen_dojotools_teams

M365 Teams CRUD via the MS365 integration. Supports reading the latest incoming chat message, sending messages to a chat thread, setting your Teams presence status, and help.

### Modes

| `action_type` | Description |
|---|---|
| `read` | Returns latest chat message, your current Teams status, and the partner's chat ID |
| `send` | Sends a text message to an existing chat thread. Requires `chat_id` and `message`. Requires the `zenos.comms.pii_disclosure` certification (level 1) as of 2026-09-10 (#10390) — see the [Security Certification Manual](../getting_started/security_certification_manual.md). |
| `set` | Updates your Teams presence (availability + activity + expiration). Requires `availability`. Requires the `zenos.comms.teams_control` certification (level 1) — presence is how the user is represented to their whole org, a risk distinct from `send`'s PII-disclosure axis. |
| `help` | Returns capability summary, field reference, and setup notes |

Update and delete are not supported by the MS365 Teams integration.

### Key Fields

| Field | Required | Description |
|---|---|---|
| `action_type` | Yes | `read`, `send`, `set`, `help` (default: `read`) |
| `chat_id` | send only | Target chat thread ID. Get it from a `read` response (`partner_chat_id`) |
| `message` | send only | Text to send |
| `availability` | set only | `Available`, `Busy`, `Away`, `DoNotDisturb` |
| `activity` | set optional | Extended status. Invalid pairings with `availability` are auto-filtered |
| `expiration` | set optional | ISO 8601 duration. Default: `PT5M` (5 min). Range: 5–240 min |

### Setup Helpers

| Helper | Purpose |
|---|---|
| `input_text.zen_teams_chat_id` | Your Teams chat thread ID. Run `read` — `partner_chat_id` in the response is the value to set here |
| `input_text.zen_teams_display_name` | Your display name as seen in Teams (e.g. `Home Assistant`) |

**Entity resolution:** the chat and status sensors created by the `ms365_teams` integration are found via HA's `teams` label (`label_entities('teams')`, matched against `sensor.*_chat`/`sensor.*_status` name patterns), not a hardcoded entity name — the real sensor name is prefixed by the connected account's display name, which varies per install. **You must label your real `sensor.*_chat`/`sensor.*_status` entities with `teams`** before this tool works:

```yaml
zen_dojotools_labels:
  mode: tag
  target_entities: [sensor.homeassistant_chat, sensor.homeassistant_status]
  label_list: [teams]
  confirm: true
```

If nothing carries the label yet, `read`/`send`/`set` return a self-diagnosing `not_configured` error: it scans for the real candidate entity regardless of label and either reports the integration isn't installed, or hands back a ready-to-fire fix call naming the exact entity found and missing the label.

---

## zen_dojotools_mail — v5.0.0

M365 Mail via the MS365 integration. Supports listing inbox messages, reading a message by subject, and sending new mail. Includes a whitelist gate on outbound sends.

> **Spook v6 compatibility note:** `ms365_mail.get_message` (used by the previous `read` implementation) does not exist in the MS365 integration. Read mode now resolves messages via sensor attribute scan. This was surfaced by the [Spook v6](https://spook.boo/) unknown-actions sweep.

### Modes

| `action_type` | Description |
|---|---|
| `list` | Lists messages from a folder (default: Inbox). Supports `from_filter` and `query` filters. Returns `uid` in each header row. |
| `read` | Finds a message by `uid` OR `subject` substring (first match wins). Resolves via sensor attribute scan — `uid` is always empty string from the MS365 sensor, so **subject match is the practical path**. Returns full body. |
| `create` | Sends a new email. Requires `to`, `subject`, `body`. Requires the `zenos.comms.pii_disclosure` certification (level 1) as of 2026-09-10 (#10390). |
| `delete` | Not implemented — `ms365_mail` service does not exist. Returns `not_implemented`. |
| `move` | Not implemented — `ms365_mail` service does not exist. Returns `not_implemented`. |
| `help` | Returns capability summary, field reference, examples, and setup notes. |

### Key Fields

| Field | Required | Description |
|---|---|---|
| `action_type` | Yes | `list`, `read`, `create`, `help` (default: `help`) |
| `folder` | read/list | Folder name. Valid: `Inbox`, `Sent Items`, `Deleted Items`, `Junk Email`, `Outbox`. Default: `Inbox` |
| `uid` | read | Message UID — always empty string from sensor; use `subject` instead |
| `subject` | read | Subject substring match — practical read path |
| `to` | create | Recipient(s), comma-separated |
| `subject` | create | Subject line |
| `body` | create | Message body |
| `cc` / `bcc` | optional | Additional recipients, comma-separated |
| `importance` | optional | `Low`, `Normal`, `High`. Default: `Normal` |
| `content_type` | optional | `Text` or `HTML`. Default: `Text` |
| `from_filter` | list | Filter by sender address |
| `query` | list | Search string for subject/body/sender |

### Whitelist Gate

Outbound sends are gated by the `mail_whitelist_config` household-cabinet drawer (2026-09-10, #10390 — moved off the self-editable `input_text.zen_mail_whitelist` helper). If the drawer is missing or unavailable, sends are blocked and the AI surfaces setup instructions.

| Whitelist value | Behavior |
|---|---|
| `OFF` | All recipients allowed |
| `*@yourdomain.com` | Domain wildcard — any address in that domain |
| `user@domain.com` | Exact match only |

Editing the whitelist is now its own gated mode:

| `action_type` | Description |
|---|---|
| `whitelist_set` | Writes the `mail_whitelist_config` drawer. Requires the `zenos.comms.pii_disclosure` certification at **level 2** (higher than the level-1 requirement on `create`/Teams `send` — changing the disclosure policy itself is a bigger blast radius than one disclosure). |

### Setup Helpers

| Helper | Purpose |
|---|---|
| `input_text.zen_mail_sender` | HA send-from address (e.g. `homeassistant@yourdomain.com`) |
| `input_text.zen_mail_domain` | Your email domain for wildcard matching |
| Household cabinet drawer `mail_whitelist_config` | Whitelist mode. Required for sends to proceed. Set via `action_type: whitelist_set` (see above) — no longer a directly user-editable `input_text` helper. |

---

## Dependencies

| Dependency | Purpose |
|---|---|
| MS365 integration | Teams and Mail data source and action target |
| `sensor.homeassistant_chat` | Teams chat data |
| `sensor.homeassistant_status` | Teams presence state |
| Inbox sensor labeled `default` and `e_mail` | Mail inbox data. Apply both labels to the MS365 inbox sensor. |
