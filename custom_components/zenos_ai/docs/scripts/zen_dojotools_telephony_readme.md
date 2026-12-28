# zen_dojotools_telephony (House Phone)

Version 1.3.10. Finds the house phone, reports its state, calls approved people, answers, and speaks.

## Modes

| Mode | What it does | Cert |
|---|---|---|
| `help` | Mode reference (default) | |
| `discover` | Phone lines and which entity plays which part | |
| `health` | `line_state`, config findings, whether `sip.dial` exists | |
| `status` | Registration, call activity, do-not-disturb. No caller details | |
| `history` | Recent calls, numbers masked | `zenos.comms.telephony.read` |
| `dial` | Call an approved destination (`target`, optional `message`, `assist`) | `zenos.comms.telephony.call` |
| `answer` | Answer a ringing call (optional `message`, `assist`) | `zenos.comms.telephony.answer` |
| `hangup` | End or decline the current call | `call` or `answer`, by call direction |
| `speak` | Say `message` into the connected call | `call` or `answer`, by call direction |
| `assist` | Start a voice conversation on the call | `call` or `answer`, by call direction |
| `dnd` | Do-not-disturb `state: on` or `off` | `zenos.comms.telephony.answer` |
| `setup` | Initialize and change the config. Preview unless `confirm_action=true` | `zenos.system.home_config_write` to write |
| `tool_manifest` | Identity, health, certs | |

The bundle `zenos_telecom_basic` grants `.call`, `.answer` and `zenos.system.home_config_write` with one approval (`cert_bundle=zenos_telecom_basic cert_level=1`). `.read` is in no bundle. Each can also be granted alone:
`zen_dojotools_persona_editor mode=cert_req_grant cert_component=<cert>`

`dial` and `answer` return once the call is started. `status` shows what happens next. Starting a call never means it was answered or heard.

Every control mode except `hangup` refuses unless `telephony_config.enabled` is true.

## line_state

| Value | Meaning |
|---|---|
| `not_installed` | No sip integration and no configured line. Healthy: telephony is optional |
| `ok` | The line is registered |
| `unregistered` | The line exists but is not registered |
| `unavailable` | The line or its registration sensor is unavailable |
| `ambiguous` | Several lines and no `default_line` |
| `missing` | A configured line, or the phone entity, is not there |
| `unknown` | Discovery itself did not answer |

## Setup

1. Install and set up the sip integration (hass-sip; written against 3.8.0) against your PBX. ZenOS does not install it and holds no SIP credentials.
2. Keep SIP and RTP on the local network or a VPN. No port forwarding. The provider has no TLS or SRTP.
3. Run `mode=discover` and note the phone line's `media_player` entity.
4. Run `mode=setup` to preview, then `mode=setup confirm_action=true`. It binds the line, with calling and inbound off.
5. Add destinations and a voice, one call each:

```
mode=setup target=family contact=<rolodex id> confirm_action=true
mode=setup target=resident principal=sensor.<user_cabinet> station=<extension> confirm_action=true
mode=setup tts_engine=tts.<engine> confirm_action=true
mode=setup enabled=true confirm_action=true
```

Adding a destination or station, turning calling or inbound on, confirming the pipeline, letting a caller in and changing the pipeline each ask a live approval. Removing and turning off do not. Running setup again keeps what is there. `limits` and extra line bindings are edited in the drawer.

Each line reports its `extension` (from the sip registration) and `outside_number`. Home Assistant does not know the outside (POTS) number, so give it once: `mode=setup line=house outside_number=<number> confirm_action=true`. Setup lists what is still `missing`. With several phones and none named, it returns them so you can pick one (`phone_entity=`, with `line=` to name it). Adding a line while calling is on asks a live approval.

The drawer it writes:

```yaml
enabled: false
provider: sip
default_line: house
lines:
  house:
    entity_id: media_player.<your_phone_line>   # or device_id:
destinations:
  family:
    contact: <rolodex contact id>       # with Rolodex installed
  # family:
  #   number: "<number>"                # only without Rolodex
  resident:
    principal: sensor.<user_cabinet>    # a household member's PBX station
    allow_inbound: true                 # may be answered unattended
assist_profiles:
  sensor.<ai_user_cabinet>:             # one per persona that speaks or answers
    tts_engine: tts.<engine>
    language: en
    voice: <voice>
    pipeline_id: <restricted assist pipeline id>
    greeting: Hello.
inbound_policy:
  enabled: false
  restricted_pipeline_confirmed: false
  allow_internal: false                 # also answer known extensions
  internal_extensions: []               # extensions with no household member, e.g. a door phone
  lines: []                             # extra lines besides default_line
limits:
  max_calls_per_hour: 6
  max_call_seconds: 300
  ring_timeout: 30
  allow_international: false
```

A household member on the PBX has a drawer `telephony_endpoint` in their user cabinet:

```yaml
extension: "<station>"    # 3 to 6 digits
```

A persona with no profile cannot speak or converse. There is no fallback to another persona's voice.

## What will not be dialed

Anything that is not a key under `destinations`; SIP URIs; emergency and N11 service numbers; US premium numbers; international numbers unless `limits.allow_international` is true; more than `max_calls_per_hour`; a second call while the line is busy.

A Rolodex contact must carry the whole number. A stored number without its country code is dialed as it is written.

**Who can change the list.** The calling cert is the control: an agent without `zenos.comms.telephony.call` cannot dial. The destination list is a cabinet drawer, so an agent that holds the cert and can write drawers can change who it may call. Grant the cert with that in mind.

## If outside calls fail with 404

Extensions ring but an outside number is refused with `404 Not Found`: check that the phone system lets this extension place outside calls (UniFi Talk: assign it to the outbound call group). After changing that, reconfigure the SIP integration in Home Assistant and enter the credentials again, so it registers afresh. A registration made before the change may keep being refused.

## Unattended answering

`zen_telephony_inbound` answers only when all of these hold: `enabled`, `inbound_policy.enabled`, `restricted_pipeline_confirmed`, a registered bound line with do-not-disturb off, a caller matching a destination with `allow_inbound` (or, with `allow_internal` on, any caller ID that reduces to 3 to 6 digits), and the household Prime holding `zenos.comms.telephony.answer` with its own profile. Otherwise the phone rings.

**Recommended: answer with an agent that controls nothing, or very little.** Give the phone its own Assist pipeline whose conversation agent has no, or only limited, control of the house and no private data.

**The risk.** Caller ID can be spoofed, so it screens callers and proves nothing about who they are. Anyone who gets through can ask the agent to do whatever its pipeline allows. ZenOS cannot verify what a pipeline's agent is able to do: `restricted_pipeline_confirmed` is your statement that you have limited it. Which pipeline to use is your decision. The same applies to `assist` on outgoing calls, where whoever picks up is talking to the agent.

**Internal extensions.** With `allow_internal`, a caller is internal only if the number is a bare 3 to 6 digits (no `+`) and is a household member's station or listed in `internal_extensions`. Someone who can fake a real extension still gets through; only the phone system can prevent that.

Also turn off the provider's own auto-answer and IVR, which would bypass these checks.

## Sessions and events

One call per line. `zen_sutra_telephony_session` owns the record (scratchpad drawer `telephony_sessions`, no numbers in it) and emits `telephony_state` events with session, line, persona, direction, state and reason. `zen_sutra_telephony_call` runs the call. Neither is for MCP or Assist exposure. A restart closes open sessions and never redials.

The provider gives no per-call id. Before hanging up, the worker checks that its session still owns the line and that the call has not been replaced since it connected.

## Privacy limits

- The read cert protects this tool only. The provider's own entities carry the unmasked call log and remote party as attributes, so anything that reads states can see them.
- Identity cannot yet tell a phone caller from the default agent. Do not give a phone voice pipeline access to this tool.
- Spoken messages are sent with `tts.speak`, never through the provider's `message` field, which renders its text as a template.
- The internal scripts and the inbound automation store no traces. Home Assistant still traces the public script.

## Not included

PIN entry, DTMF and IVR, recording, voicemail, transcription, transfers, intercom, checking that a pipeline id exists.
