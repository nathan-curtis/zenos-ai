# ZenOS Universal Media Player Spec
**Contract version:** 1.3.0  
**Owned by:** zen_dojotools_media_manager  
**Status:** Required for activity system participation

---

## What This Is

ZenOS Media Manager's activity system (`activity_apply`, `activity_snapshot`) routes all playback commands through a single entity per room labeled `zen_mm_universal`. That entity is your **Universal Media Player** — a household-built HA `media_player: platform: universal` (or equivalent) that knows your specific wiring: which HDMI port is which, how long your TV takes to boot, what to do when Friday interrupts.

ZenOS defines this contract. You build the implementation. ZenOS never touches your TV, AVR, or HDMI ports directly.

---

## The Contract

### 1. Required Label

Your UMP entity **must** carry two labels: `zen_mm_universal`, and the room's label (the same slug as the area, e.g. `back_office`).

```yaml
# Applied via zen_dojotools_labels or HA UI
# One entity per room — no duplicates
label: zen_mm_universal
label: living_room   # your room area label
```

**The room label is required, not just the area.** `activity_apply` finds the room's UMP by intersecting `zen_mm_universal` with the room's label. With only the area set, a room-only `power_off` can still find the UMP, but `activity_apply` refuses with "No zen_mm_universal entity found in room <room>". Add the room label and it resolves.

**Set the area on the entity itself.** A `platform: universal` entity has no device, so it doesn't inherit an area. Assign it directly, or `discover` for the room won't list it.

### 2. Must Accept `select_source` with Activity Names

When ZenOS calls `activity_apply room="Living Room" activity_name="Xbox"`, it sends:

```yaml
service: media_player.select_source
target:
  entity_id: <your zen_mm_universal entity>
data:
  source: "Xbox"   # the activity name, verbatim
```

Your UMP must translate that source string into whatever multi-device sequence is needed. A route script is the recommended pattern for several devices, but not required: a single-device UMP whose TV exposes real inputs can point `select_source` straight at the TV (`source: "{{ source }}"`) and pass the TV's own `source_list` through. ZenOS does not know — and must not need to know — about HDMI ports, boot times, AVR inputs, or sequencing delays. That is entirely your responsibility.

**A UMP without `select_source` is valid.** A music-only room (children such as a voice player and a PC, no sources to route) can leave out `select_source` and have an empty `source_list`. Activities are for a UMP that routes sources; on one that doesn't, `activity_apply` reports `channel_skipped` and does nothing else. A music-only UMP needs only the label, power, and volume and transport commands.

### 3. Must Define `turn_on` (and `turn_off`), Each as One Action (unless the room has nothing to power)

ZenOS wakes the UMP before it switches anything. `activity_apply`, `prefs_apply` and `source_set` turn an off or standby UMP on, wait up to 15 seconds for it to leave off, read `source_list` again, and only then call `select_source`. An off UMP has no `source_list`, so without the wake the channel check would fail. Media Manager's `power_on` and `power_off` also run these commands when a call names only the room.

- **The wake needs `turn_on` defined.** Media Manager wakes only an entity that reports the turn-on feature. An off `platform: universal` entity usually has no active child to borrow it from, so it reports turn-on only when `turn_on` is in its `commands`. Without it, the wake is silently skipped.
- **Each command is one action.** See the note under the example below.
- **Your route script must not assume the room's state.** It can be called with the room off or already on.
- **List only entities that can do the action.** Home Assistant raises on an explicitly named entity that does not support the action, and it does so before it calls any other entity in the same action. A `turn_on` or `turn_off` that lists a soundbar (a HEOS player has neither feature) ahead of the TVs fails every time, and the TVs are never reached: a room `power_off` leaves the TV on and a sleep-timer power-off logs "does not support action media_player.turn_off". List only entities whose `supported_features` include turn-on (128) and turn-off (256). A device that follows the TV over HDMI/ARC does not need to be listed. Do not replace a missing power action with stop or a toggle.
- **An audio-only room defines neither command.** A room of speakers with nothing to power has no `turn_on` or `turn_off`, and Media Manager then reports `can_power_on: false` in `discover` instead of raising.
- **Power and roles can pull apart.** An entity with no turn-on support (`can_power_on: false` in `discover`) cannot be the `zen_mm_television` or `watch` target. Keep those labels on the entity that can wake the TV, and put every power-capable entity in the one-action `turn_on` target list.

### 4. Must Reflect Current Activity in `source` Attribute

After an activity is applied, `state_attr(entity, 'source')` should return the active activity name (or a string close enough that `activity_snapshot` can capture it meaningfully).

This is what `activity_snapshot` reads to propose a saved activity. If `source` is a raw FireTV package ID instead of "YouTube", the snapshot will save noise.

### 5. Must Enumerate Activities in `source_list`

`state_attr(entity, 'source_list')` should return the list of valid activity names. This is what `discover` shows users when they ask what's available in a room.

```python
source_list: ["Xbox", "YouTube", "Netflix", "Media Player", "AV Receiver UI", "Music", "HDMI2"]
```

**The `source_list` attribute has to be configured, not only the command.** In Home Assistant's universal player, `supported_features` starts from the active child's features and each configured command adds its own, with exceptions: `select_source` needs the command **and** a `source_list` key under `attributes`, and `volume_mute`, `shuffle_set`, `repeat_set` and `select_sound_mode` likewise need their attribute. Without the `source_list` attribute the UMP only inherits select-source from its active child, so it loses it whenever a metadata provider (which has no `select_source`) becomes the active child. The symptom: `source_set` works with the app idle and fails with "does not support action media_player.select_source" while a video plays. Set `attributes: source_list: <room device entity>|source_list`, read from the room's real device, not from the active child. Use the `entity|attribute` form with no template: the `|` is required, and a templated list attribute can disappear from state.

A device that is off may expose no `source_list`, so the UMP's list is empty while the TV is off. Media Manager wakes the UMP before it reads the list, so that is normal. Test source switching with the device on.

### 6. Standard Media Controls Must Route Correctly

| Command | Expected behavior |
|---------|------------------|
| `turn_on` | Power on primary device(s) for the room |
| `turn_off` | Power off gracefully — your sequencing |
| `volume_up/down/set` | Route to the room's volume authority (typically AVR) |
| `volume_mute` | Route to volume authority |
| `media_play/pause/stop` | Route to currently active child |
| `media_next/previous_track` | Route to currently active child |

---

## Implementation Pattern

HA's built-in `media_player: platform: universal` is the recommended base. It gives you:
- `children:` — list of child players (state inheritance)
- `active_child_template:` — Jinja2 logic to pick which child is active right now
- `commands:` — map standard commands to services
- `attributes:` — override `volume_level`, `source`, `source_list` from any child

The `select_source` command is where your activity logic lives:

```yaml
media_player:
  - platform: universal
    name: Living Room Universal
    unique_id: your-unique-id-here

    children:
      - media_player.your_avr_zone
      - media_player.your_tv
      - media_player.your_ma_player
      # ... all room players

    attributes:
      volume_level: media_player.your_avr_zone|volume_level
      is_volume_muted: media_player.your_avr_zone|is_volume_muted
      source_list: media_player.your_avr_zone|source_list   # or hardcode

    commands:
      select_source:
        service: script.your_room_route_activity
        data:
          activity: "{{ source }}"   # ZenOS passes the activity name here

      turn_on:
        service: media_player.turn_on
        target:
          entity_id: media_player.your_avr_zone

      turn_off:
        service: script.your_room_power_off

      volume_up:
        service: media_player.volume_up
        target:
          entity_id: media_player.your_avr_zone

      # ... etc
```

Each command is **one action**, not a list of actions. A list stops the platform loading: the entity comes back restored or unavailable, with no error in the log, and a config check still passes. To power several devices from one command, use one action whose `target.entity_id` is a list, or call a script.

Media Manager's `power_on` and `power_off` run this entity's `turn_on` and `turn_off` when a call names only the room. If your `turn_on` powers only part of the room (an AVR but not the TV), callers should name the TV with `target_role=zen_mm_television`.

### When changes take effect

A change to `children`, `active_child_template` or `commands` on a UMP needs a Home Assistant **restart**; a template or script reload does not pick it up. The entity must exist before it can be labeled, so the order is: write the file, config check, restart, then labels and area. Set the area with the labels tool: `zen_dojotools_labels mode=area_assign target_entities=<ump> target_areas=<area_id> confirm=true`.

A passing config check does not prove the platform loaded. After a restart, `inspect` the entity: it should read `off` when the room is off, not `unavailable`, with an `active_child`.

### Standard Media Controls: check what each command does

`next` and `previous` are not "track" commands on every TV integration: some map them to channel up and down, some to fast-forward. Check what each transport command does on each integration (see [Platform Notes](#platform-notes)), and send `next` and `previous` somewhere safe (the metadata provider, or skip them) instead of to a TV entity that changes the channel.

### Your Route Script

`script.your_room_route_activity` receives the activity name and handles all sequencing:

> **Before you write HDMI routing:** check your TV integration first — see [Platform Notes](#platform-notes) below. Many TV integrations cannot switch physical HDMI inputs programmatically.

```yaml
your_room_route_activity:
  fields:
    activity:
      selector:
        text:
  sequence:
    - choose:
        - conditions: "{{ activity == 'Xbox' }}"
          sequence:
            - service: media_player.turn_on
              target: { entity_id: media_player.your_tv }
            - wait_template: "{{ not is_state('media_player.your_tv', 'off') }}"
              timeout: "00:00:20"
            # NOTE: only works if your TV integration exposes HDMI inputs in source_list.
            # Fire TV / androidtv integrations do NOT — use CEC instead (see Platform Notes).
            - service: media_player.select_source
              target: { entity_id: media_player.your_tv }
              data: { source: "HDMI 1" }
            - service: media_player.turn_on
              target: { entity_id: media_player.your_avr_zone }
            - service: media_player.select_source
              target: { entity_id: media_player.your_avr_zone }
              data: { source: "TV Audio" }

        - conditions: "{{ activity == 'Music' }}"
          sequence:
            - service: media_player.turn_off
              target: { entity_id: media_player.your_tv }
            - service: media_player.turn_on
              target: { entity_id: media_player.your_avr_zone }
            - service: media_player.select_source
              target: { entity_id: media_player.your_avr_zone }
              data: { source: "HEOS Music" }

        # ... one block per activity
```

**TV app names in a soundbar-centred room.** If the UMP's `select_source` runs a route script that sends names to the soundbar's inputs, a TV app name such as Netflix does nothing. Add a branch before the passthrough: if the name is in the TV's own source list and is not one of the input names the script already handles (`TV`, `HDMI`), switch the soundbar to the TV input and then call `select_source` on the TV. Keep the soundbar-input names working. The `source_list` attribute above must include the names the script accepts.

**Key pattern:** `wait_template` after power-on before source select. ZenOS wakes the UMP itself and waits for it to leave off, but it doesn't sequence the devices behind it: only you know how long your TV takes to boot, and HA `wait_template` with a timeout is the correct primitive.

---

## What ZenOS Manages

| ZenOS owns | You own |
|-----------|---------|
| Activity name registry (cabinet) | HDMI port map |
| `activity_get/set/apply/snapshot` | Boot wait times |
| Label resolution (`zen_mm_universal`) | Multi-device sequencing |
| LLM-facing activity name surface | Power-on/off order |
| `discover` room topology | AVR input routing |
| Volume/skip routing via active_child | Conflict resolution (Friday interrupts music) |
| Waking an off UMP before an activity or source (`turn_on`, then a wait) | A `turn_on` command that actually powers the room |

---

## Registering With ZenOS

Once your UMP is built and labeled:

```
zen_dojotools_media_manager mode=activity_set room="Living Room" activity_name="Xbox" channel="Xbox"
```

Or use `activity_snapshot` after manually switching to an activity — ZenOS reads your UMP's `source` attribute and saves it.

To verify ZenOS can see your UMP:

```
zen_dojotools_media_manager mode=discover room="Living Room"
→ look for role: zen_mm_universal with your entity_id
```

---

## Know Your AV Router

Before writing a route script, run this to get your actual source strings:

```
zen_dojotools_media_manager mode=source_get room="Your Room" target_role=zen_mm_av_tuner
```

The `source_list` in the response contains the exact strings your router accepts. Use them verbatim. Do not guess.

### Why this matters

Different hardware uses different source string conventions:

| Hardware | Example source strings |
|----------|----------------------|
| Denon AVR (full receiver) | `TV Audio`, `HEOS Music`, `Bluetooth`, `Game` |
| Denon HomeCinema (soundbar) | `<Room> HomeCinema - HDMI OUT (ARC)`, `<Room> HomeCinema - AUX In` |
| Sony / Yamaha / Onkyo | Varies — always check |

A source string that works in one room will silently fail in another if the hardware is different. `select_source` with an unrecognized string does nothing and returns no error.

### Common wiring topologies

**AVR-centric (e.g. living room):**
```
TV ──HDMI──► AVR (HDMI input)
                └── "TV Audio" source on AVR
AVR ──HDMI ARC──► TV (display only)
Volume authority: AVR
```

**Soundbar-centric (e.g. bedroom):**
```
TV ──HDMI ARC──► Soundbar ("HDMI OUT (ARC)" input)
Volume authority: Soundbar
```

Both map to the same ZenOS contract — `zen_mm_av_tuner` is the volume authority regardless. Only the source strings and wiring differ. Your route script handles it; ZenOS doesn't need to know.

### `source_list` is checked before every activity

`activity_apply` checks the activity's channel against your UMP's live `source_list` before it calls `select_source`. A channel that is not in the list is skipped, and the response says so, instead of Home Assistant raising a raw `ServiceValidationError`. So `source_list` has to enumerate every activity name your route script accepts.

Templating a *list*-typed attribute on `platform: universal` (rather than a scalar like `source`) can silently fail: the attribute disappears from state with no error logged, even when the config check passes. If that happens, hardcode `source_list` on the UMP instead of templating it.

> **Not yet built.** A per-entity opt-out (a label that skips the `source_list` check for route-script UMPs that validate their own channels) has been discussed but is not in the code. Every UMP gets the check today.

### `active_child_template` priority is yours to define

ZenOS does not prescribe which child wins when multiple are active. Design it for your room:
- Example: Music Assistant wins immediately when playing (music takes over everything)
- Example: the voice assistant's AUX input wins first, then the TV over ARC, then Music Assistant

There is no wrong answer — just document your priority order in a comment.

**The fallback child must always be reachable.** A `platform: universal` entity takes its state from the active child. If the fallback child goes `unavailable` when the device is off (common for TVs on webOS or Tizen), the whole UMP reads `unavailable`, and Media Manager cannot wake an unavailable entity. Fall back to a child that stays reachable and reports `off` (a streaming stick or box, an AVR zone), and use the TV only when it is on and the stick is off.

### App-aware children (metadata providers)

**Find the entity that reports the running app first.** The exact-source rule below assumes one entity exposes the foreground app. Turn each display on (the operator's go is needed), launch an app, and read every candidate: `state`, `source`, `app_id`, `media_title`. Do it with at least two apps, one that has a metadata provider (a YouTube-style app) and one that does not (Netflix), and record the exact strings. If no entity reports the app, first check whether another integration for the same TV does: on one Samsung TV the Cast entity stayed `off` for native apps and the native entity reported only power, volume and `TV`/`HDMI`, while SamsungTV Smart reported `source`, `app_name`, `app_id`, the full app list and turn-on support, which made the exact rule possible. A custom integration's app list is built when it loads, so an app added later appears after the integration is reloaded. If none does, gate the provider on its own live session (playing or paused with a non-blank title), the room's audio path and the TV being on, and say in the file header that this is a looser match than an exact source string.

A child can supply the title and artwork while another entity stays the control. The usual case is a streaming app on a TV: the TV integration reports the source (`YouTube (FireTV)`) but no title, and a second integration for that app reports the title, channel, position and artwork.

Label the second entity `zen_mm_metadata_provider`. ZenOS treats it as supplemental: it is never a default target, never an independent engagement signal, never counted as a second player, and it does not show as unlabeled in `mode=discover`.

Make it a conditional child in `active_child_template`, and select it only when all of these hold:

- the TV is on an exact configured source string (compare the full string, never a loose name match),
- the provider is `playing` or `paused`,
- the provider's `media_title` is not blank,
- no higher-priority route (music, voice) is active.

Otherwise return the TV as before. Never include the provider in an unconditional fallback. When the app changes, the TV turns off or the provider goes unavailable, the conditions fail and the title clears with them.

Send transport (play, pause, stop, next, previous) to the TV, not the provider: the provider supplies metadata, the TV stays the control. Power, volume and `source` do not change. `mode=now_playing` on the UMP then carries a `metadata` block naming the provider entity, its state, the TV source (app) and when its position was last updated. It is `none` when the active child is not a provider.

---

## Platform Notes

### Fire TV / Amazon androidtv integration

The `androidtv` integration talks to Fire TV OS, not the physical TV hardware. This means:

- `source_list` contains **streaming app package IDs** (e.g. `com.amazon.tv.launcher`, `com.amazon.tv.inputpreference.service`) — not HDMI input names
- `current_source` reports the active Fire TV app or service, not the physical HDMI port
- `select_source: "HDMI1"` **does nothing** — the string is not in source_list and will be silently ignored
- Switching to physical HDMI inputs (Xbox, Blu-ray player, etc.) is handled by the TV's hardware, not Fire TV OS

**Diagnostic:** if `source_get` shows only package IDs in `source_list`, and the list doesn't change when you physically switch to an HDMI input — your TV is in this category.

**How to handle HDMI-connected devices (Xbox, game consoles, etc.):**

Option A — CEC auto-switch (recommended):
- Enable CEC on both the TV and the connected device
- Your route script just turns on the TV and sets up the AV stack
- When the device powers on, the TV switches HDMI input automatically
- ZenOS fires `activity_apply`, stack comes up, user presses device power button

```yaml
# Xbox activity — CEC handles HDMI switching
- conditions: "{{ activity == 'Xbox' }}"
  sequence:
    - service: media_player.turn_on
      target: { entity_id: media_player.your_fire_tv }
    - service: media_player.turn_on
      target: { entity_id: media_player.your_avr_zone }
    - service: media_player.select_source
      target: { entity_id: media_player.your_avr_zone }
      data: { source: "TV Audio" }
    # No select_source on the TV — CEC switches input when Xbox turns on
```

Option B — IR blaster:
- Use a Broadlink, Harmony, or similar IR blaster with an HA integration
- Add an `action: remote.send_command` step to your route script after TV is on

**Fire TV apps work fine** — `YouTube (FireTV)`, `Netflix`, `Spotify` etc. are package names that ARE in `source_list` and respond correctly to `select_source`.

### Samsung Smart TV (native integration) and SamsungTV Smart

The native integration reports power and volume. Its source list is only inputs (`TV`, `HDMI`), with no app names and no `app_id`, and it has no turn-on support. `next` and `previous` are channel up and down, and play and pause are remote keys with an assumed state. A separate Cast entity for the same TV can stay `off` while a native app runs. The custom SamsungTV Smart integration reports `source`, `app_name` and `app_id` for the running app (for example `source: YouTube`), a source list of installed apps plus `TV` and `HDMI`, and supports turn-on. Updates can be slow (5 to 7 seconds against a 5 second interval, which logs repeating warnings). It is the entity to use for an exact-source rule on a Samsung TV.

### HEOS soundbars and Voice PE speakers

A HEOS soundbar and its Music Assistant proxy have no turn-on and no turn-off; the soundbar follows the TV over HDMI/ARC. Do not list it in a UMP power command. Its proxy can report `playing` for an HDMI input (`inputs/hdmi_arc_1`). The ESPHome Home Assistant Voice PE speaker has play, pause and volume but no turn-on or turn-off, so keep it out of power commands too.

### Fire TV polling and the fallback child

An `androidtv` entity polls, so its state lags by about 10 to 20 seconds, but it stays reachable when the TV is off and reports `off`. That makes it a good fallback child.

### LG WebOS, Samsung SmartThings, Sony Bravia

These integrations typically DO expose physical HDMI inputs in `source_list` as human-readable strings (`"HDMI 1"`, `"HDMI 2"`, etc.). An LG webOS entity also lists app names and reports the running app in `app_id`, but on some firmware it goes `unavailable` when the TV is fully off, so do not use it as the fallback child. `next` and `previous` depend on the running app. `select_source` works for input switching on these platforms. Verify by running `zen_dojotools_media_manager mode=source_get` with your TV on the HDMI input — if `current_source` shows the HDMI name, you're good.

---

## Compliance Checklist

- [ ] Entity carries **two labels**, `zen_mm_universal` and the room's label (same slug as the area). Without the room label, `activity_apply` says "No zen_mm_universal entity found in room <room>"
- [ ] Area set on the entity itself (a universal entity has no device to inherit it from)
- [ ] `select_source` routes to your activity script
- [ ] `source` attribute reflects current activity name after switching
- [ ] `source_list` enumerates valid activity names
- [ ] Volume commands route to AVR (or room volume authority)
- [ ] `turn_on` / `turn_off` work, each **one action** (a list stops the platform loading, with no log error)
- [ ] `turn_on` defined, or ZenOS's wake before an activity is skipped. An audio-only room, whose players have nothing to power, defines neither command (`can_power_on: false`)
- [ ] Every entity in `turn_on` and `turn_off` supports that action (`supported_features` 128 for turn-on, 256 for turn-off). Check with `inspect` on each target, and with the room-level `power_off`
- [ ] A `source_list` **attribute** is configured (`<device>|source_list`), not only the `select_source` command, so select-source survives a metadata provider becoming the active child
- [ ] The fallback child is always reachable and reports `off` when the room is off
- [ ] After an integration is added, swapped or renamed, every UMP that names an affected entity was re-read: `state`, `active_child`, and that the child list resolves
- [ ] Every child, and every entity named in `active_child_template`, `attributes` and `commands`, exists and is available. A renamed child leaves the UMP `unavailable` with no log error, and a config check still passes. `mode=discover room=<room>` shows the UMP's state; check it first
- [ ] `active_child_template` returns correct child for play/pause/skip routing. Media Manager (6.6.0+) sends `play`, `pause`, `stop`, `next` and `previous` to the UMP when it is what the room is playing, so this template decides which device gets them
- [ ] Activity names registered in ZenOS cabinet via `activity_set` (only for a UMP that routes sources; try one with `dry_run=true` first). To remove all of a room's activities, delete its `media_activities_<room>` drawer with FileCabinet; Media Manager has no delete mode
- [ ] If a templated `source_list` doesn't appear in state: hardcoded instead

---

## Build and Verify a UMP, Step by Step

Placeholders: `<room>` is the room name, `<area>` its area id, `<ump>` the new entity id. Live tests actuate hardware: powering a TV, launching an app and sending transport commands are real actions, so an agent needs the operator's go for each room. Entities poll, so wait before judging a test as failed: a streaming stick takes about 10 to 20 seconds to reflect a pause, a metadata provider a few seconds.

1. **Inventory the room's devices.** `media_manager mode=discover room=<room>`, then `inspect` each candidate with attributes. Record each device's integration, whether it can turn on (`can_power_on`), whether it has a `source_list` of apps or inputs, and whether it reports an `app_id`. A device that is `unavailable` while off must not be the fallback child.
2. **Find which entity reports the running app** (see [App-aware children](#app-aware-children-metadata-providers)). Record the exact strings for at least two apps. If none reports it, check another integration for the same TV before accepting the looser gate.
3. **Choose the children and the fallback.** The fallback is always reachable and reports `off` when the room is off. Document the priority order in a comment. Power targets are a separate list from children: only entities with the turn-on (128) and turn-off (256) bits. A soundbar or speaker that follows the TV, or an audio-only room, gets no power command.
4. **Write the file.** One `media_player: - platform: universal` block in a package file, with a `unique_id`. Each command is one action. Under `attributes:` add `source_list: <room device entity>|source_list`. If `select_source` runs a route script, make sure it handles the names in that list. Decide where each transport command goes by what the integration does with it. A metadata provider is a conditional child, never in an unconditional fallback.
5. **Check, then restart.** `systemtools mode=ha_config_check` should say `valid: true`. Then restart Home Assistant (the operator approves). After the restart, `inspect` the entity: `off` with an `active_child` when the room is off. `unavailable` means a child or an entity in the template, attributes or commands is missing, or the fallback goes unavailable when off. `off` with **no** `active_child` attribute at all means an entity named in the file does not exist, and nothing is logged: compare every entity id in the file with the live entity list. With the device on, read `supported_features` and the `source_list` attribute: the `select_source` bit (2048) must be set.
6. **Label and set the area.** `labels mode=tag target_entities=<ump> label_list=[zen_mm_universal,<area label>] confirm=true`, then `labels mode=area_assign target_entities=<ump> target_areas=<area_id> confirm=true`. Then `discover room=<room>`: `default_entity` is your UMP, `default_via` is `universal_media_player`, and the role `zen_mm_universal` is listed. Then `resolve_debug room=<room> intent=watch`: the `watch` intent should resolve to the entity you meant, with no duplicate role holders. **After a label change, trust `resolve_debug`:** `discover` can lag and show a newly labeled entity as unlabeled. Moving `zen_mm_television` and `watch` between two entities is a label change only and needs no restart.
7. **Prove power.** `power_on room=<room> target_role=zen_mm_television`, then `power_off`; allow up to a minute for a TV. If the call says it sent but the state stays `off`, the role label is on an entity that cannot turn the TV on. Also test the room-level `power_off` with no role: the UMP's own `turn_off` must leave every display off. If a TV is still on after 20 seconds, suspect a target in the command that cannot do the action.
8. **Prove source and the app rule.** `source_set room=<room> source=<an app from the UMP's source_list>`, wait 15 seconds, then `inspect` the UMP and the provider. While a video plays, `active_child` becomes the provider and the UMP carries its title, artist, duration and position. A provider can sit `idle` after a restart until a video actually plays, so start one before judging. Then the switch-away test, which is the one most often missed: with the provider active and a video playing, `source_set` to a different app. The app should change and the title clear. If it fails with "does not support action media_player.select_source", the `source_list` attribute is missing. Test one app from each group: one with a metadata provider, one without, and any the route script handles specially.
9. **Prove transport and `now_playing`.** `queue_command room=<room> command=pause`, wait, read, then `play`, then a bare `now_playing room=<room>`. If `play` does not resume, run it with `entity_id=<ump>`: the room-level call can be routed to a Music Assistant proxy that mirrors a soundbar input. Test `next` or `previous` only where the behavior is known to be safe.
10. **Leave the room as you found it.** Power off what you powered on, and note anything not tested in the ticket.

### Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| UMP is `unavailable` after restart | A child or a template, attribute or command entity is missing, or the fallback goes unavailable when off | Make the fallback a reachable device; check every entity id exists |
| UMP is `off` while the TV is on | The TV child stays `off` for native apps (some Cast entities) | Add the entity that reports power as a child, and fall back to it |
| Platform did not load, no error | A command was written as a list of actions | One action per command; a target list for several devices |
| `power_on` sent, state stays `off` | The labeled entity has no turn-on support | Move `zen_mm_television` and `watch` to an entity that can wake the TV |
| Title is null with `intent=watch` | `watch` resolves to the TV entity, not the UMP | Use a bare `now_playing` for the room (known gap below) |
| `next` changed the channel | The TV integration maps `next` to channel up | Send `next` and `previous` to the provider, or skip |
| Pause did not show | Polling lag | Wait 20 seconds and read again |
| Provider never selected | The exact-source string differs from the assumed one | Read the real string in step 2 |
| `source_set` fails with "does not support action media_player.select_source" while a video plays | No `source_list` attribute, so select-source is only inherited from the active child | Add `attributes: source_list: <device>\|source_list` and restart |
| UMP `off`, no `active_child`, nothing in the log | A child or template entity no longer exists (renamed, or its integration replaced) | Compare entity ids in the file with live entities; repoint and restart |
| An app name does nothing from the room UMP | The route script sends names to the soundbar or AVR inputs only | Add a branch that sends the TV's own app names to the TV |
| A TV stays on after the room `power_off`, or a call logs "does not support action media_player.turn_off" | The command lists an entity with no such action | Remove it (or remove the command in an audio-only room); keep only entities with the 128 and 256 bits |
| `play` after a pause does not resume | Room-level routing picked a proxy that reports an external input as `playing` | Test with `entity_id=<ump>` |
| A newly added app is missing from the source list | The integration builds its list at load | Reload the integration (not a restart) |
| `discover` still shows a labeled entity as unlabeled | `discover` lags after label changes | Use `resolve_debug` |

### Known gaps

- `mode=now_playing` with `intent=watch` resolves straight to the TV entity and returns a null title, even while the UMP carries the provider's title. A bare `now_playing room=<room>` goes through the UMP and returns the full block. The household cannot fix this; it is a Media Manager change.
- Room-level `queue_command play` can go to a Music Assistant proxy that mirrors a soundbar's HDMI input as `playing`, instead of the UMP. A proxy whose `media_content_id` is an input (`inputs/...`) should not count as music playing; until Media Manager ignores it, test with `entity_id=<ump>`.
- Other callers that send a power action to several UMPs in one call have the same hazard as the one found in the TV sleep timer (which now calls each target on its own and carries on when one fails).

---

## Why Not Just Let ZenOS Do It?

ZenOS calling your TV and AVR directly — with hardcoded delays — is fragile, household-specific, and wrong. Your TV takes 12 seconds to boot. Your neighbor's takes 3. Your AVR needs `TV Audio` selected *after* the TV is on, or the audio detection fails. ZenOS cannot know any of this.

The Universal Media Player is the right abstraction boundary. You build it once. ZenOS calls it forever. When you replace your TV with one that boots in 2 seconds, you update your script. ZenOS doesn't change.
