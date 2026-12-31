# ZenOS-AI: Install Guide

> **Version:** 2027.1.0 | **Last Updated:** Dec 2026

*What this covers: getting the ZenOS-AI files into your Home Assistant install, confirming it started up correctly, and making sure your phone can actually receive the notifications the system will depend on almost immediately. By the end, Flynn (the system's own startup checker — see [Concepts](concepts.md)) will confirm everything loaded, and you'll be ready to talk to your AI for the first time in [First Run](first_run.md).*

**Time:** about 30 minutes on a clean install, 10 to 15 of them waiting while Flynn sets up.

---

## Prerequisites

- **Home Assistant** 2026.8.0 or newer (the oldest release Spook 5.1 supports), and **2026.12.2 or newer is strongly recommended** for its patch. If you use Nabu Casa to reach your install from outside your home, 2026.12.2 is required.
- **Spook Integration** Installable through HACS. [Spook Install instructions](https://spook.boo/installation/)
  > **The weather Forecast Watch (rain, snow and thunder alerts) needs Spook 6.2 or later.** On an older Spook, Home Assistant disables that one automation and logs `Invalid trigger 'spook.rain_expected'`; everything else loads.
  > **On Home Assistant 2026.11, install Spook 5.12.0.** It's tested with ZenOS on 2026.11. Avoid 5.6.0 to 5.11.1: 5.6.0 to 5.10.0 fail to load on 2026.11, and 5.11.0 and 5.11.1 freeze a ZenOS install for 30 to 40 seconds at a time. See the ZenOS Spook advisory in the [README](../../../../README.md).
  > **No Microsoft 365 Teams?** Spook will flag a ghost warning about `script.zen_dojotools_teams` referencing `sensor.homeassistant_chat` and `sensor.homeassistant_status`. These entities only exist with the M365 Teams integration. The warning is harmless — ignore it, or suppress it by assigning a `watchman_ignore` label to those entities.
- **Newer Home Assistant for some features.** Oracle needs 2026.11 and an AI Task entity that supports evaluation. Native satellite timer lists (Timekeeper) and the `history` mode (History) need 2026.12. Everything else runs without them, and a feature that needs a newer Home Assistant answers that it isn't available.
- **A conversation agent** configured in HA with a tool-calling capable model. Models smaller than ~8B parameters or with short context windows are not recommended — ZenOS-AI prompts are large and tool use is required.
- **The Home Assistant Companion App**, installed on your phone and logged into this HA instance, with notification permission granted. Step 3.5 below walks through confirming this works — do it before you finish this guide, not after. As of 2026.9.0 this isn't optional infrastructure: every certification grant (locks, alarm, covers, infra, room overrides) requires a real push notification reaching a real device, with no fallback, every time.
- SSH or filesystem access to your HA config directory

---

## Step 1 — Copy the Files

Copy two directories into your HA config:

**Packages:**
```
packages/zenos_ai/  →  <ha_config>/packages/zenos_ai/
```

**Jinja templates:**
```
custom_templates/zenos_ai/  →  <ha_config>/custom_templates/zenos_ai/
```

**Blueprints** (required for Room Manager v3):
```
blueprints/template/zenos/room_state.yaml  →  <ha_config>/blueprints/template/zenos/room_state.yaml
```

If `packages/`, `custom_templates/`, or `blueprints/template/zenos/` directories don't exist in your HA config yet, create them.

> **Copy the hidden folders too.** Several folders under `packages/zenos_ai/dojotools/` start with a dot (`.spa_presets`, `.autovac_presets`, `.autovac_presets_staged`, `.zenzork_loot`, `.zenzork_quests`), and so does the file `.autovac_hw_codes.yaml`. A file manager or `cp -r *` can skip them. Spa Master, Autovac and ZenZork load their presets and content from there.

---

## Step 2 — Enable Packages in configuration.yaml

Add this to your `configuration.yaml` if it isn't already there:

```yaml
homeassistant:
  packages: !include_dir_named packages
```

This tells HA to load all YAML files under `packages/` as configuration packages.

> **It must be `!include_dir_named`, not `!include_dir_merge_named`.** If you already have a `packages:` line from an earlier HA setup, it's easy to already be on `!include_dir_merge_named` — that's the more common directive in general HA package tutorials, but it is not compatible with how ZenOS-AI's own package files are structured (each file is a complete, self-contained package, not a fragment meant to be merged with others under shared top-level keys). Using `merge_named` here doesn't fail loudly with one clear error — it cascades: duplicate-key warnings, missing-integration errors for entities that do exist, and invalid package definitions across `templates`, `automation`, and `rest`, all at once. The one symptom that actually points back to this: **no `zen_*` scripts show up in the assist/conversation pipeline after restart**, with no single error explaining why. If you hit that wall, check this line first before anything else.
>
> *(Doc bug credit: [gazoodle](https://community.home-assistant.io/t/fridays-party-creating-a-private-agentic-ai-using-voice-assistant-tools/855862/651) — root-caused this exact failure on a fresh install and reported back with the fix.)*

If you already have a `homeassistant:` block, add the `packages:` line under it — don't create a second `homeassistant:` key. Example:

```yaml
homeassistant:
  customize: !include customize.yaml   # existing line — keep it
  packages: !include_dir_named packages  # add this
```

**Keep the cabinets out of the recorder.** A cabinet sensor holds its drawers as attributes, and a working cabinet is often larger than the 16,384 bytes the recorder stores per state. The recorder skips those states and logs a warning for each one. Add the exclude to your `recorder:` block (create one if you have none). ZenOS doesn't ship it, because a package can't add to a `recorder:` block you already have.

```yaml
recorder:
  exclude:
    entity_globs:
      - sensor.*cabinet*
```

---

Want messages on screens? Also [add the Display dashboard](../scripts/zen_dojotools_display_readme.md#set-up-the-dashboard-once).

## Step 3 — Add Required Secrets

ZenOS-AI requires a HA long-lived access token for its system tools. Add this to your `secrets.yaml`:

```yaml
ha_bearer: "Bearer <your-long-lived-token>"
```

Generate a token at **Profile → Security → Long-Lived Access Tokens** in your HA UI.

> **Plugin secrets:** If you install any plugins, add the corresponding secrets. Add all keys for any plugin you install — HA will fail to load if a secret key is referenced but missing:
> ```yaml
> # Core plugins (Mealie + Grocy)
> mealie_bearer: "Bearer <mealie-api-token>"
> grocy_api_key: "<grocy-api-key>"
>
> # Neo plugins (2026.7.0)
> zammad_token: "Token token=<your-zammad-api-token>"
> wikijs_token_bearer: "Bearer <wikijs-api-token>"
> paperless_ngx_token: "Token <paperless-ngx-api-token>"
> twenty_bearer: "Bearer <twenty-crm-api-token>"
> firefly_iii_bearer: "Bearer <firefly-iii-personal-access-token>"
> portainer_token: "<portainer-access-token>"
> opensearch_authorization: "Basic <base64 of user:password>"
>
> # Kitchen retailer availability (Scavio package, optional)
> scavio_auth: "Bearer <scavio-api-key>"
> ```
> **Not using a plugin?** Add a dummy value anyway (`"unused"`) — HA will fail to load if the key is referenced but absent.
>
> *(Doc bug credit: [lucianoj](https://community.home-assistant.io/t/fridays-party-creating-a-private-agentic-ai-using-voice-assistant-tools/855862/481) — caught `Secret mealie_bearer not defined` on a fresh install.)*

---

## Step 3.5 — Set Up Your Mobile Notification Path

**Do this now, before you go further.** This used to be optional setup you could get to later. It isn't anymore: as of 2026.9.0, every certification your AI is granted — unlocking a door, disarming the alarm, stopping a container, anything gated — requires a real yes/no push notification to a real device, every single time, with no fallback path. If this isn't working, your AI will hit a hard wall the first time it (or you) tries to grant one, often within the first real conversation after OOBE. See the **[Security & Certification manual](security_certification_manual.md)** for why this exists.

1. **Install the Home Assistant Companion App** on the phone that should receive these requests (usually yours, if you're the household admin). Log it into this HA instance.
2. **Grant it notification permission** on the phone itself (iOS/Android will prompt on first install; if you skipped it, fix it in the phone's own notification settings for the Companion App).
3. **Confirm the notify service exists:** open **Developer Tools → Actions**, search for `notify.mobile_app_` — you should see one entry per device that's logged in. Note the exact service name (e.g. `notify.mobile_app_johns_iphone`); you'll use it shortly.
4. **Send yourself a test notification** right from that same Actions panel:
   ```yaml
   action: notify.mobile_app_<your_device>
   data:
     message: "ZenOS test — can you see this?"
   ```
   Confirm it actually arrives and is tappable (not just visible in a notification shade preview).
5. **Give it the name Postman calls first: `notify.admin_devices`.** The first thing onboarding does is ask you to approve your agent (its backstage pass, 2026.11.0). Postman has no routing profile yet at that point, and sends the request to its default target, `notify.admin_devices`. Wrap your phone's notify service in a notify group with that name, in `configuration.yaml` (or a package), and restart:
   ```yaml
   notify:
     - platform: group
       name: admin_devices
       services:
         - action: mobile_app_<your_device>
   ```
   Then search **Developer Tools → Actions** for `notify.admin_devices` and send yourself the same test message through it. It has to show up there as an action; a notify entity with that name won't do.

You don't need to configure Postman's routing policy yet — that's covered in [Your First Alert](first_alert.md), right after OOBE, once your agent is approved. This step is just making sure the *device* is reachable at all before anything tries to depend on it.

### If no push can reach you

No phone, no Companion App, or `notify.admin_devices` won't resolve? Then the approval at the start of onboarding fails with `dispatch_failed` or times out, and your agent can use nothing but help and onboarding. The console override stands in for you. Run it yourself from **Developer Tools → Actions**:

1. Switch it on: `script.zen_admintools_prompt_loader` with `mode: cert_bypass`, `action_type: enable`. It answers `enabled: true` with your user.
2. Start onboarding (ask your agent, or call `zen_flynn_oobe` with `mode: run`). The approval is granted at once.
3. Check `zen_flynn_oobe` `mode: status` shows `badge_held: true`.
4. **Switch it off** right away: same action, `action_type: disable`.

While it is on, every live approval answers yes by itself, door locks and the alarm included. It's for getting unstuck, not for running on.

> **Do not run a real agent this way.** With the bypass on, your AI can grant itself any certification it asks for, and the minute it works that out, nothing you gated is gated. Turn it off as soon as the grant you needed has gone through. If you can never receive a push, run it only as a test system, and fix the push before your AI controls anything you care about. The full story is in the [Security & Certification manual, Section 4](security_certification_manual.md#4-granting-a-certification--and-the-mobile-requirement).

> **Companion App already installed from an earlier HA setup?** Skip straight to step 3 to confirm the notify service name.

---

## Step 4 — Configure the Conversation Agent Prompt

ZenOS-AI uses a custom prompt template to build its context. You need to paste this into your conversation agent's system prompt.

1. Open `custom_templates/zenos_ai/conversation_agent_prompt_template.yaml`
2. Copy everything between the marked lines (the file is clearly annotated)
3. Paste it into your conversation agent's system prompt in HA

You can test the template output in **Developer Tools → Templates** before pasting.

4. Add the label `zenos_conversation_agent` to the conversation agent entity (Settings → Devices & services → Entities → the agent → gear → Labels). Before ZenOS has started once the label may not be in the list; type the name to create it.

Flynn cannot read an agent's instructions, so this label is how you tell him. Until it is there he keeps a **"Flynn: Your AI needs its instructions"** notice up, and clears it within 5 minutes of the label appearing. Put it on exactly one agent, the one set in `input_text.zenos_conversation_agent`; on several, the notice stays.

---

## Step 4.5 — Tools, and Nothing Else

Your conversation agent must be allowed to call the ZenOS tools.

On a new install, Flynn exposes the first tools for you, once: the core tools (Index, Inspect, Help, SystemTools, Labels, FileCabinet, Identity, History, Todo, Persona Editor), onboarding (`zen_flynn_oobe`), Room Manager, the Profile Editor and Scribe. Everything else stays off until you turn it on. An existing install is never changed.

Turn more on by asking your AI, or with `zen_dojotools_systemtools mode=tool_setup`: `value=list` shows the batches, `value=on:home` previews one, and repeating with `confirm_action: true` applies it. Turning tools on needs the `zenos.registry.lifecycle_control` level 2 certification, which you approve.

As of 2026.10.0 the recommendation is to expose **only the tools, and zero entities**. The tools reach your lights, locks, sensors, and helpers on the agent's behalf, through labels. See [What to Expose](entity_exposure.md) for the full reasoning.

First, in Settings → Voice assistants → Expose, turn off "expose new entities by default". No ZenOS package can enforce this, and if it is left on, every new entity becomes visible to your agent ([details](entity_exposure.md#step-0-turn-off-the-global-default)).

To check, or to set up by hand, the full set is:

| Expose | Why |
|---|---|
| `script.zen_dojotools_*` | The agent-facing tool surface: Room Manager, Labels, Identity, FileCabinet, AlertManager, Postman, ZenLux, and the rest. Two are internal and stay unexposed by default: `zen_dojotools_lens_dispatch`, and `zen_dojotools_filecabinet_gc` (expose it only if you want your agent able to force a GC run). |
| `script.zen_flynn_oobe` | Onboarding. Your agent runs this to start OOBE, check its status, and finish it. It is not a `zen_dojotools_*` script, so the line above does not cover it; without it your agent cannot run onboarding. |

| Do not expose | Why not |
|---|---|
| `script.zen_admintools_*` | The repair, reset, and certification plane. Operator-only. |
| `script.zen_sutra_*`, `zen_stack_*`, `zen_codex_*`, `zen_root_*` | Internal layers the DojoTools call. Never agent-facing. |
| Every other entity | Lights, locks, sensors, cabinets, and helpers are reached through the tools. Label them instead. |

The ZenOS helpers no longer need to be exposed: the prompt layer reads `input_text.zenos_conversation_agent` directly, and your AI reads and sets home mode through `zen_dojotools_systemtools`. Add these friendly selectors to a ZenOS setup dashboard for yourself instead:

| Dashboard entity | Why it is friendlier |
|---|---|
| `select.zenos_conversation_agent` | Dropdown of available `conversation.*` agents; writes back to `input_text.zenos_conversation_agent`. |
| `select.zenos_active_persona` | Dropdown of registered AI personas; writes back to `input_text.zenos_persona_name`. |

These selects are UI overlays. The underlying `input_text` helpers remain the source of truth, but the selects prevent first-time users from typing entity IDs or persona names by hand.

```mermaid
flowchart LR
  Dashboard["ZenOS setup dashboard"]
  AgentSelect["select.zenos_conversation_agent"]
  PersonaSelect["select.zenos_active_persona"]
  AgentHelper["input_text.zenos_conversation_agent"]
  PersonaHelper["input_text.zenos_persona_name"]
  Flynn["Flynn and prompt layer"]

  Dashboard --> AgentSelect
  Dashboard --> PersonaSelect
  AgentSelect --> AgentHelper
  PersonaSelect --> PersonaHelper
  AgentHelper --> Flynn
  PersonaHelper --> Flynn
```

Rule of thumb: **expose the tools, label the house.**

---

## Step 5 — Point Flynn at Your Conversation Agent

Flynn needs to know your conversation agent. If you have exactly one besides Home Assistant's built-in one, he picks it himself and you can skip this step. With two or more, set it **before** restarting so Flynn sees it on the first boot pass and completes all gates in one shot.

Preferred after the ZenOS package has loaded:

**Dashboard dropdown:** `select.zenos_conversation_agent`

This select lists the available `conversation.*` entities and writes your choice into `input_text.zenos_conversation_agent`.

Manual fallback:

**Settings → Helpers → ZenOS: Conversation Agent** (`input_text.zenos_conversation_agent`)

Set this to the entity ID of your HA conversation agent, for example:
```
conversation.claude
```

> **Fresh install?** If neither `select.zenos_conversation_agent` nor `input_text.zenos_conversation_agent` exists yet, the packages have not loaded. Skip to Step 6 (restart), wait for HA to come back up, then return here. With one conversation agent besides the built-in one there is nothing to choose. With more, pick it from the dashboard dropdown; if Flynn asks for a restart, give him one.

> **Note:** Flynn confirms the entity exists and is reachable but does not perform a live inference test at boot. If your model is misconfigured or offline it will pass this gate — the failure surfaces at runtime when the summarizer first calls it.

> **⚠️ WARNING — Background Summarization Costs:**
> **The summarizer switches are manual on purpose, and your AI cannot turn them on unless you grant it a level 4 certification.** Continuous summaries can cost real money.
> ZenOS-AI ships with the background summarizers **disabled by default** (`input_boolean.zen_summarizers_enabled` = `off`). This is intentional — you should configure your AI task entity and verify your setup before enabling them.
>
> When you are ready to enable background summarization, turn on the master switch and the individual switches in **Settings → Helpers**:
> - `input_boolean.zen_summarizers_enabled` (master)
> - `input_boolean.zen_ninja_summarizer_enabled`
> - `input_boolean.zen_supersummarizer_enabled`
>
> Once enabled, ZenOS-AI runs two AI agents in the background on a continuous schedule: the Ninja Summarizer (fires multiple times per hour) and the SuperSummary (minimum 4 times per hour). The entity set in `input_text.zenos_ai_task_entity` — which Flynn auto-configures from your conversation agent — is what drives these background jobs. Flynn only counts `ai_task` entities that can generate data (a decision-only one does not count). With one, he picks it. With several, he picks the one from your conversation agent's own integration, if that integration has exactly one. Otherwise set `input_text.zenos_ai_task_entity` to the one you want (Settings → Devices & services → Helpers).
>
> **Do NOT point your AI task entity at a paid inference API** (OpenAI, Anthropic, Google, etc.) unless you have explicitly budgeted for continuous automated inference. The token volume will generate a significant bill.
>
> Use a **locally-hosted model** (e.g. Ollama, LocalAI, llama.cpp via the HA Local AI integration) for background summarization. Your frontline conversation agent — the one you chat with — operates on demand only and does not carry this risk.
>
> **Model selection guidance for background summarization:**
> - The summarizer does **not** require a tool-calling capable model — it needs strong summarization and JSON authoring skills
> - Models under ~4B parameters do not perform reliably here
> - **Context window is critical.** Each summarizer run ingests a supplemental prompt, the component's prior Kata drawers, and a full entity state snapshot. Your inference server must have enough context headroom to hold all of this in a single pass. If your model is silently truncating or your inference server is throwing context errors, your summaries will degrade or fail — check your inference server logs for context length warnings
> - Better instrumentation for context size diagnostics is planned for a future build

**Optional pre-seeds** (can also be set conversationally via OOBE):

| Helper | Entity | Purpose |
|---|---|---|
| ZenOS: Household Name | `input_text.zenos_household_name` | Your home's name |
| ZenOS: Primary User | `input_text.zenos_primary_user` | Your name |
| ZenOS: Persona Name | `input_text.zenos_persona_name` | Your AI's name |

If you leave these blank, OOBE will collect them conversationally. Once personas exist, use `select.zenos_active_persona` on your dashboard to switch the active persona instead of editing `input_text.zenos_persona_name` directly. Only `zenos_conversation_agent` is required before first boot.

---

## Step 6 — Restart Home Assistant

A full restart is required for packages and templates to load. A configuration reload is not sufficient.

**What to expect on a new install.** Setup now runs on its own clock, so give it time:

1. After the restart, Flynn waits out warmup, then builds ZenOS's memory (the cabinets). He waits 90 seconds before writing anything.
2. A few minutes later he turns on the first tools. No entities need exposing by hand.
3. When he posts **"Ready when you are. Come say hello"**, open Assist and say hello to start onboarding. Before that card, the tools are not there yet.

Don't restart or reload while the step cards are showing unless a card asks you to. It won't break anything, but the clock starts over.

After restart, watch the **Notifications** panel. Within a minute Flynn starts posting notices. A new install shows **"Flynn: Setting up, step 1 of 3"** and updates through step 3, about 10 to 15 minutes in all. Then you should see one of:

- **"Flynn: Ready when you are. Come say hello"**: system initialized, OOBE pending (this is normal on first install)
- **"Flynn: Just waiting on your OK"**: setup is done but the agent has not been approved yet; ask it to run `zen_flynn_oobe mode=run` again
- **"Flynn: All green, man"** (or **"Flynn: Good to go, still settling in"** while the Monastery catches up): all gates passed
- **"Flynn: One restart and we're rolling"**: Flynn just created the labels; restart once more
- **"Flynn: Who do I talk through, man?"**: you have more than one conversation agent; set `input_text.zenos_conversation_agent` and restart
- **"Flynn: Which AI Task, man?"** or **"Flynn: I'm missing an AI provider"**: set `input_text.zenos_ai_task_entity`, or add an integration that gives you a data AI Task
- **"Flynn: Your AI needs its instructions"**: do Step 4; the note clears within 5 minutes of the label
- **"Flynn: Hold up, I didn't touch this one"** or **"Flynn: I left something alone, man"**: a cabinet needs a person. If it ever held data, restore from a backup rather than initializing it
- Nothing visible yet — check `sensor.zen_agent_health` and `sensor.zen_cabinet_health` in Developer Tools → States

If you see errors in the HA logs related to missing labels or cabinets, wait for Flynn to finish — it runs automatically and is self-correcting.

---

## Step 7 — Verify

Check these sensors in **Developer Tools → States**:

| Sensor | Expected state |
|---|---|
| `sensor.zen_label_health` | `ok` |
| `sensor.zen_cabinet_health` | `ok` |
| `sensor.zen_agent_health` | `onboarding_required` once an agent can boot (the conversation agent from Step 5 is set and available, and the default AI cabinet exists) but has not been approved yet; `ok` after you approve it at the start of onboarding |
| `sensor.zen_monastery_health` | `disabled` on a fresh install. The summarizers ship off and you enable them during first run. |

`sensor.zen_agent_health` answers one question: can an agent boot? It rolls up label health, cabinet health, and the agent checks, and nothing else. The summarizers do not affect it. A disabled or degraded Monastery shows in `sensor.zen_monastery_health` and `sensor.zen_flynn_health`, and in the agent sensor's `reason` attribute as a non-blocking note.

If `sensor.zen_agent_health` is not `ok`, its `reason` attribute says why:

| State | Usual reason | What to do |
|---|---|---|
| `error` | "Conversation agent not configured or unavailable" | Set `input_text.zenos_conversation_agent` (Step 5) to an available `conversation.*` entity |
| `error` | "No bootable agent found" | The default AI cabinet is not assigned yet. Let Flynn finish, then run [first run](first_run.md) |
| `onboarding_required` | The agent can boot but does not hold its backstage pass | Run onboarding and approve the agent ([first run](first_run.md)); `reason` says to run `zen_flynn_oobe mode=run` |
| `restricted` | A background component was refused for a cert, or identity policy blocks every cert check | Read `reason`; it says whether a grant fixes it or a person has to change the policy |
| `warn` | A label health problem | Check `sensor.zen_label_health` and its attributes |
| `critical` | Labels or cabinets in a critical state | Check `sensor.zen_flynn_health`; its `next_step` attribute says what to fix |

Continue to [first_run.md](first_run.md) to complete OOBE and enable the summarizers.

If any other sensor shows `warn` or `error`, check its attributes for detail. Flynn will attempt self-repair on the next HA restart or health sensor change.

**Upgrading?** Read [Read this before upgrading](../releases/hot_tub_time_machine.md#read-this-before-upgrading) first. Coming from 2026.11, read [2026.12's list](../releases/home_alone.md#read-this-before-upgrading) too.

**Your agent needs its backstage pass.** Until you approve it at the start of onboarding, every ZenOS tool answers the agent with help and `guarded: onboarding_required`, and points it at `zen_flynn_oobe mode=run`. Home Assistant can't tell a dashboard button or your own Developer Tools call from the agent, so those are refused too until then. Approve the agent first; the plugin configure calls below work after that. See the [Security & Certification manual, Section 2.5](security_certification_manual.md#25-the-backstage-pass-zenosagentbasic).

**The vault cabinet.** `sensor.zen_cabinet_health` warns until the vault (`sensor.zenos_vault_cabinet`) is online. Flynn provisions it on its own on the first pass after warmup. Nothing to do unless the warning stays.

**Access control is on for a fresh install.** FileCabinet's access gate checks every cabinet call. On a fresh install Flynn arms it, and it switches to enforce on its own once every cabinet carries the ACL record; the log says "FileCabinet locked". From then on a call the rules deny is refused, and one that needs a person asks the household admin.

**An upgraded install stays in audit.** The gate refuses nothing, and `fc_acl_audit` warnings from `zen_sutra_filecabinet` in the Home Assistant log are expected, not errors: each one is a call enforcement would have refused or asked you to approve. Read them for a while, then lock it from the Home Assistant console with `zen_admintools_prompt_loader mode=fc_acl_mode action_type=enforce`. `action_type=audit` is the rollback, and `status` shows where it stands. See the [FileCabinet readme](../scripts/zen_dojotools_filecabinet_readme.md#access-control-acl-v2).

---

## Plugins (Optional)

Plugins live under `packages/zenos_ai/plugins/`. Install only the integrations you need — each is independent.

**Without a plugin, the rest still works.** As of 2026.11.1, a core tool's direct calls into a plugin script are skipped when that script isn't installed, so its bare call, `tool_manifest` and its other modes keep working, and the part that needs the plugin answers that it isn't available (FileCabinet's `stack=wiki` answers `stack_not_available` without Wiki.js). A few calls name their script at run time (tool scans, live drawers, Dispatcher's fan-out) and aren't covered yet: pointed at a plugin you don't have, one of those can still fail. If you remove a plugin later, Home Assistant can keep its script as an `unavailable` entity; ZenOS treats that as not installed.

Plugins compound. Tier 1 (Mealie + Grocy) gives food and inventory. Tier 2 (2026.7.0 Neo) connects external knowledge: tickets, documents, wiki, contacts, and finance. Each is independent — install only what you have running.

Each plugin gets its server URL one of two ways. A few read an `input_text` URL helper that the plugin package creates. Set it under **Settings → Devices & services → Helpers** after the restart:

Each connected service is set up the same way: see [Connecting a service](../plugins/connecting_services.md). The `input_text` URL helpers named below still work and are moved over for you.

| Plugin | File | Requires | Secret Key(s) |
|---|---|---|---|
| Mealie | `plugins/mealie/mealie.yaml` | Mealie instance + its address | `mealie_bearer` |
| Grocy | `plugins/grocy/grocy.yaml` | Grocy instance + its address | `grocy_api_key` |
| Kitchen Sync | `plugins/mealie/kitchen_sync.yaml` | Mealie + Grocy both installed | — |
| Firefly III | `plugins/firefly_iii/firefly_iii.yaml` | Firefly III instance + its address | `firefly_iii_bearer` |
| Battery Notes | `plugins/battery_notes/battery_notes.yaml` | The HACS "Battery Notes" integration, installed and configured. See [Battery Notes](../plugins/battery_notes.md). | — |

The rest have no URL helper. Their URL lives in the household cabinet's `integrations_config` drawer, written by a configure call. Your AI can make the MCP-exposed calls for you. Run the internal ones yourself from **Developer Tools → Actions**. Either way, the dojotools configure calls work only once your agent has its backstage pass:

| Plugin | File | Configure with | Stored at | Secret Key(s) |
|---|---|---|---|---|
| Zammad (Radar) | `plugins/zammad/zammad.yaml` | `zen_dojotools_servicedesk` `mode: configure`, `input_json: {"url": "http://your-zammad-host/"}` | `integrations_config.fulfillment.url` | `zammad_token` |
| Twenty CRM (Rolodex) | `plugins/twenty/twenty.yaml` | `zen_dojotools_rolodex` `mode: configure`, `input_json: {"action": "set", "url": "https://your-twenty-host"}`. The older `input_text.twenty_url` helper is deprecated and removed in 2027.2. | `integrations_config.twenty.url` | `twenty_bearer` |
| Paperless-NGX | `plugins/paperless_ngx/paperless_ngx.yaml` | `zen_dojotools_library` `section: stacks`, `mode: stacks_configure`, `input_json: {"action": "set", "url": "https://your-paperless-host"}` | `integrations_config.paperless_ngx.url` | `paperless_ngx_token` |
| Wiki.js | `plugins/wiki_js/dojotools_wikijs.yaml` and `plugins/wiki_js/wiki_js_rest_commands.yaml` | `script.zen_root_wikijs` `action_type: configure`, `base_url: https://your-wiki-host` (internal, not MCP-exposed) | `integrations_config.wikijs.url` | `wikijs_token_bearer` |
| OpenSearch (optional, Index search provider) | `plugins/opensearch/opensearch.yaml` | `script.zen_root_opensearch` `action_type: configure`, `url:`, `aliases:`. See [OpenSearch](../plugins/opensearch.md). | `integrations_config.opensearch` | `opensearch_authorization` |
| Portainer | `plugins/portainer/portainer.yaml` | `zen_dojotools_infra` `mode: configure`, `input_json: {action: set, url: https://your-portainer-host:9443}` (needs a certificate and a person's approval). Containers stay uncontrollable until each is allowed with `action: containers`. | `integrations_config.portainer.url` | `portainer_token` |
| Scavio (optional, Kitchen retailer availability) | `plugins/scavio/scavio.yaml` | Nothing to configure. Install it only with `scavio_auth` set; Kitchen authorizes the requests and owns the configured store. See [Mealie](../plugins/mealie.md). | — | `scavio_auth` |

One more plugin is not configured at all:

| Plugin | File | Notes | Secret Key(s) |
|---|---|---|---|
| Authentik | `plugins/authentik/authentik.yaml` | Nothing yet — this is an internal **placeholder/stub** with no real network call. It exists so identity checks have a stable call-site to swap in real OIDC login later. Nothing to install or configure today. | — |

SpaMaster is no longer an optional plugin. It ships as the core DojoTool `dojotools/dojotools_spa_manager.yaml` and discovers ESPHome spa hardware through `spa_*` labels.

---

## Next Step

Once sensors are green and the conversation agent is configured, continue to the **[First Run Guide](first_run.md)** to complete OOBE and name your AI.
