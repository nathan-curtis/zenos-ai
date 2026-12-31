# Zen DojoTools Display — v0.12.10 (beta)

> **2026.12.0 (0.12.3 to 0.12.6):** the panel selects a specialist composition from the verified owner and template of a readout, with a native fallback. It renders registered Spa Master readouts, Room Manager's room and home compositions, and AutoVac's next-run and room-readiness compositions.

> **2026.12.0 (0.12.2):** when a readout cannot be built, `readout_bind_failed` carries the owner's reason in `outcome`: `needs_input`, `unknown_target`, `unsupported_scope`, `cert_scope_denied`, `identity_policy_blocked`, `cert_insufficient`, or `no_rooms` (the house overview has no registered rooms to show); anything else is `unavailable`.

**File:** `packages/zenos_ai/dojotools/dojotools_display.yaml`
**Script:** `zen_dojotools_display`
**2026.10.0 "Tron" — the agent-composable display surface, net-new this cycle. Beta: finishes in 2026.12.0, which ships the shared display dashboard.**

---

> **Backstage pass required (2026.11.0).** An agent without `zenos.agent.basic` gets this tool's `help`, `tool_manifest` and `kfc_manifest` only; `show` and `discover` stay open, because a cert request can cast its approval ask to a display. Anything else answers `status: error`, `reason: "guarded: onboarding_required: ..."` and `next_step: {tool: zen_flynn_oobe, mode: run}`, and writes one `zen_entry_gate` warning to the system log. Calls no user started (boot, Flynn, automations, the scheduler) pass. See [the onboarding gate](../developer_standards.md#the-onboarding-gate).

## Overview

Display publishes structured briefings, alerts, progress, and component readouts to the shared
ZenOS panel. It can also cast a Lovelace view to Google Cast, Fire TV or Android TV, and LG webOS.
For a phone or tablet already running HA Companion, Postman can open the same panel using
dashboard_path_override.

The shared YAML dashboard exposes the `panel` view. Native cards display the session with optional UIX styling. The projection sensor reports whether UIX loaded on the server.

For a browser-only rehearsal, use `preview` with a `presentation` JSON string, then use `preview_clear`. Both require Display Control level 1 and preserve a real active presentation. A presentation can include the title, Markdown, alert, progress, up to eight `items` with `label`, `value`, and optional `detail`, plus `source` and `freshness`. The same payload works with `show` and `update`.

---

## Theme it

The dashboard is a prototype, styled through UIX. Its colours and spacing come from variables you can set in any
Home Assistant theme. Without UIX the native cards still work and follow your theme as usual.

```yaml
# themes.yaml
zenos_night:
  zenos-surface: "#141e2c"       # card background
  zenos-ink: "#f0f2fa"           # main text
  zenos-muted: "#b7c3d9"         # secondary text
  zenos-accent: "#9dded7"
  zenos-border: "rgba(155, 184, 215, .22)"
  zenos-radius: "14px"
  zenos-card-padding: "16px"
  zenos-body-size: "18px"
```

## Set up the dashboard (once)

Display has one address, `/zenos-ai-display/panel`. Add it to `configuration.yaml` and restart:

```yaml
lovelace:
  dashboards:
    zenos-ai-display:
      mode: yaml
      filename: lovelace/zenos-display.yaml
      title: ZenOS Display
      icon: mdi:message-text-outline
      show_in_sidebar: true
```

Alerts and questions sent to a screen open this view, with their answer buttons.
Approvals are answered on a phone only: anyone in the room can tap a screen.

While nothing is being presented the panel shows a standby view: the ZenOS version and
agent name, then weather, home mode, how many people are home, active rooms, doors and
locks, and the number of active alerts. A row appears only when your home has something
behind it. Anyone in the room can read it, so it shows counts, not names.

`mode=configure` reads the screen settings: the dashboard and view alerts open, and
the `base_url` browser-based screens use. Changing them needs
`zenos.system.home_config_write` and your approval:

```yaml
mode: configure
input_json: {action: reset}     # back to the shipped panel
confirm_action: true
```

## Open a readout on a phone

1. Use Display mode=templates to find the readout, then use mode=preview with the readout subject.
2. After preview succeeds, use Postman mode=resolve_and_dispatch for the requested person.
   Set open_dashboard=true and dashboard_path_override to the panel_path in the preview receipt.
   Use a regular notification without response buttons.
3. Tapping that notification opens the shared panel in HA Companion. Without the path override,
   Postman uses the recipient's normal Assist dashboard. The phone chooses the destination;
   the readout's area or display_areas chooses what appears on the panel.

## Component readout discovery and binding

Display follows Oracle's KFC provider lifecycle.

1. The component owner advertises KFC support in its tool manifest and marks its Display contribution with `display: true`. Its `kfc_manifest` returns a component keyed by `kata_key` with a `display` block alongside any `decision` block. The Display block declares `requires` and `templates`. Each template declares an ID, version, purpose, typed scope and fields, return type, and audience.
2. Manifest's existing `bootstrap_kfc` discovers and labels the provider `zen_kfc_provider`, then registers the component's Dojo cabinet mount. The mount references the owner's live `kfc_manifest` for that component. A new provider needs bootstrap registration. A template added to an already registered provider becomes discoverable after scripts reload.
3. Display `mode=templates`, Index `mode=display_templates`, and Manifest `mode=display_templates` share one directory. Broad discovery scans the labeled provider set and pages visible rows using `next_offset`. `host=<kata_key>` resolves through the existing mount and reads just that owner's declaration. The directory checks registration, enabled state, exposure, read cert, and household audience. It returns metadata without binding readout data, projecting anything, or contacting a receiver.
4. For publication, Display uses the same directory to resolve one `host` / `display_template` pair. It calls the resolved owner's `display_bind` mode with the typed area and initiating caller context. The owner checks read permission and returns the versioned readout internally. Display checks the binding and payload, then applies its existing Display Control and receiver checks. The MCP caller gets a receipt. The native panel and optional Foundry consume the shared projection.

AutoVac also publishes a house-scoped next_run readout. Preview with host=autovac and
display_template=next_run and omit area. It shows the next schedule, current elected room
count and names, readiness, and water warning. The current election can change before the run.

Room Manager publishes room_overview for a registered Home Assistant area. Discover it with
mode=templates host=room_manager. Preview with host=room_manager, display_template=room_overview,
and area=<exact area ID>. The readout shows control mode, lighting, and climate, and omits occupancy
and identity details.

For a house-wide readout, use host=room_manager and display_template=home_overview with no
area. It leads with the same v3 room states used by the Room State dashboard, including
Vacant, Occupied, Engaged, Asleep, and Hold. The overview shows up to seven rooms and includes
a vacant room when one is available. Rows can report the active timer at capture and lights
reporting on. The summary counts room states and active ZenOS notices. Identity, detailed
hold reasons, notice text, and security topology are omitted. House and room read scopes
are checked before rendering.

For one panel comparing multiple rooms, use host=room_manager and display_template=rooms_overview.
Supply display_areas as a JSON array of one to eight distinct registered HA area IDs, in the
order you want them shown. Omit area. In the compatibility readout_ref JSON, use an areas
array instead. Room Manager checks the caller's access to every area before fetching room
status. If any area is unknown or denied, Display leaves the existing presentation in place.

For commissioning and configuration review, discover the owner's templates and preview one of
these read-only screens. Room Manager reuses its coverage map for the room and shows aggregate
results. AutoVac reads its existing wiring and settings. Open the respective owner help for the
setup or configure operation when you want to make a change.

| Host | Template | Subject | Screen |
|---|---|---|---|
| room_manager | room_setup_status | Exact registered area | Room-state sensor, covered signal classes, gaps, setup candidates, and Room State, Reflex and WASP enablement |
| autovac | setup_status | House | Robot and configuration availability, room and schedule counts, mapping and sensor wiring |
| autovac | system_config | House | Enabled and paused state, battery limit, low-water and dispatch policies, briefings and run notices |
| autovac | room_config | Exact configured area | Cleaning cadence, readiness and mop rules, occupancy policy, opportunistic cleaning, duration and target |

AutoVac publishes `run_readiness` for an exact Home Assistant area. Here is the no-cast commissioning flow on H:

~~~yaml
# Display template discovery
mode: templates
host: autovac
~~~

~~~yaml
# Display no-cast preview on the shared panel
mode: preview
host: autovac
display_template: run_readiness
area: dining_room
~~~

Open `/zenos-ai-display/panel` to see the result and use `preview_clear` to return the panel
to standby. For a configured receiver, select the destination separately and use
`dashboard_path=zenos-ai-display` and `view_path=panel`. `dry_run=true` with `show` or
`update` leaves the projection and receiver untouched. Native projection is household-visible.

## Delivery Flow

```mermaid
flowchart TD
  Discover["mode=discover"]
  Cast["cast integration entities"]
  Adb["androidtv integration entities"]
  Webos["webostv integration entities"]
  Show["mode=show / update"]
  Cert["zenos.actuation.display_control cert gate"]
  Family{"Which family?"}
  CastGo["cast.show_lovelace_view (no wake needed... except panel-wake bug, see below)"]
  AdbGo["media_player.turn_on + 3s delay + androidtv.adb_command (am start -p com.amazon.cloud9)"]
  WebosGo["media_player.turn_on + 3s delay + webostv.command system.launcher/open"]
  Drawer["Write session drawer: display_session_<slug> AND display_session_current"]
  Sensor["sensor.zen_display_surface_state (single shared template sensor)"]
  View["panel (single shared Lovelace view)"]

  Discover --> Cast
  Discover --> Adb
  Discover --> Webos
  Show --> Cert --> Family
  Family -->|cast| CastGo
  Family -->|adb| AdbGo
  Family -->|webos| WebosGo
  CastGo --> Drawer
  AdbGo --> Drawer
  WebosGo --> Drawer
  Drawer --> Sensor --> View
```

Both `adb` and `webos` show the target device's own normal HA login screen — never bypassed.
**Hard house rule**: never add trusted_networks/segment auth bypass for these targets. Whoever's
in front of the screen logs in like any other browser.

Even the `cast` family needs a `media_player.turn_on` before `cast.show_lovelace_view` on at
least some models — the Chromecast-built-in module and the TV's own display panel can wake
separately; HA's own media_player state can show `playing` with the correct
`app_name`/`media_title` while the physical panel stays asleep. `turn_on` is called
unconditionally now (cheap, idempotent) on all three families.

---

## Which screen (`mode=show`)

The same order announcements use for speakers. The first that applies wins:

| Order | Screens |
|---|---|
| Named | `entity_id=`, `room=` (one or a comma list) or `label=`. Every match; in a room with several, those labeled `zen_display_target`. |
| Urgent | `urgency` 9 or higher and nothing named: every `zen_display_target` screen. |
| One person home | Their `postman_profile.display_surface`: `{"mode": "fixed", "preferred": "media_player.x"}`, `{"mode": "follow_me"}` or `{"mode": "handset"}`. Without it, a `follow_me` or `handset` voice preference (`tts_satellite`) applies. `follow_me` needs location consent. |
| Default | The screen labeled `zen_display_default`. With no such label, nothing is cast. |

`zen_display_default`, `zen_display_target`, `zen_announce_default` and `zen_announce_never` are guarded labels: tag them in Home Assistant as usual; an agent changing one needs `zenos.system.home_config_write` and a person's approval.

A screen that is unavailable, in use, or missing its `base_url` is skipped, then the default is tried.
`handset` casts nothing and returns `status: handset`: send a Postman notification.
`update`, `dismiss` and `status` still take one screen: pass `entity_id` from the reply's `entity_ids`.

## Active-Use Guard (`mode=show`)

A cast can interrupt real, in-progress media on the target. An earlier version of this guard
checked the session **drawer** for a pre-existing record and skipped the guard if one existed —
wrong: a stale, never-`dismiss`ed record from a prior interruption can trust itself right through
a second one.

Fixed version checks the target's **live foreground app/source** instead of anything this tool
wrote earlier:

| Family | "This is our own display" signature |
|---|---|
| `cast` | `app_name == 'Home Assistant Lovelace'` |
| `adb` | `app_id == 'com.amazon.cloud9'` (Silk) |
| `webos` | `source == 'Web Browser'` |

If the target's live state is `playing` **and** the foreground isn't already one of the above,
`show` returns `error: target_active_use` and does not dispatch — pass `override_active_use=true`
to interrupt it anyway. Live state can't go stale the way a self-written record can; this is
checked fresh on every call, order: is it actually playing at all, then is the foreground
already ours. `update`/`dismiss` never gate on this — they act on a session this tool already
knows it owns.

---

## Session Auto-Expiry

`mode=expire_sessions` clears any `display_session_*` drawer — per-entity or the shared
`display_session_current` — idle 5+ minutes (`updated_at` if the session was ever patched via
`update`, else `created_at`). Same clearing mechanism as `mode=dismiss`, just automatic.
Directly closes the staleness class of bug the active-use guard above exists to catch: a
forgotten session record shouldn't be able to sit around indefinitely.

Called from `dojotools_scheduler.yaml`'s existing `quarter_hour` trigger (same cadence
FileCabinet GC already uses there) rather than a standalone automation — consolidated
deliberately, not left as its own independent automation.

---

## Single-Display Assumption (v1, explicit)

Per the operator's direct call ("one view, period, do not solve concurrency, assume one
display"): there's no per-target Lovelace view or per-target template sensor. `show`/`update`
write the real per-entity session drawer (`display_session_<entity_slug>`, used by
`status`/`dismiss` for per-target correctness) **and** a second, fixed key
(`display_session_current`). Exactly one template sensor and one shared view read that fixed
key — whichever display was shown/updated most recently is what "the" display surface shows,
system-wide. If two displays are cast to in quick succession, the second one wins in the shared
sensor; per-target `status` still tracks each independently underneath.

---

## Modes

| Mode | Cert? | Description |
|---|---|---|
| `templates` | Owner read cert filters the listing | Discover registered readout declarations. Optional host and offset. |
| `preview / preview_clear` | `zenos.actuation.display_control` | Write or clear a shared-panel preview without dispatch. |
| `discover` | No | List castable targets by family (`entity_id`/`room`/`label=` scoping — label=zen_display_target narrows to household-designated displays). |
| `show` | `zenos.actuation.display_control` | Dispatch a new session. `dashboard_path`+`view_path` required. `base_url` is optional (see Base URL Resolution below). Content fields optional. |
| `update` | `zenos.actuation.display_control` | Patch an active session's content. Requires an existing session (`no_active_session` error otherwise). Skips wake+delay on adb/webos (target's presumably already up). |
| `status` | No | Active-session lookup for one target — the mechanism other tools (Media Manager) can consult before taking over a screen. |
| `dismiss` | `zenos.actuation.display_control` | Clear a session. Idempotent — succeeds even if none exists or the receiver's offline. |
| `register` / `unregister` | No | Lens Bus provider registration (`lens_registry` drawer), same shape as `zen_dojotools_locks`. |
| `stacks_by_anchor` | No | Lens Bus evidence query, `anchor_type=area_id` only. |
| `help` / `tool_manifest` | No | Self-description. |

---

## Base URL Resolution (adb/webos)

`cast` targets never need a `base_url` — they take `cast.show_lovelace_view` directly, no login wall. `adb`/`webos` targets open `base_url` in their own browser via a wake + intent/launcher call, so they need a real scheme+host to open. `base_url` is resolved through a 3-tier fallback, checked in order, only for `mode=show`/`update` on those targets:

1. **Explicit override** — `base_url=` passed on the call.
2. **Household cabinet setting** — `integrations_config.display.base_url`, a one-time setting.
3. **Live Supervisor-API probe** — if neither of the above is set, the tool asks the Supervisor API for this instance's real `ssl`/`port` and builds `https://homeassistant.local:<port>` or `http://homeassistant.local:<port>` accordingly. If the Supervisor is unreachable (non-Supervised/Core install), it falls back to a blind `https://homeassistant.local` — no port assumed, https chosen as the safer of the two blind guesses.

Only a call that resolves to an empty `base_url` after all three tiers (impossible in practice, since tier 3 always returns something) would be rejected with `base_url is required for <family> targets`.

---

## Content Fields (`show`/`update`)

`view_type` (message/room/status/media/camera/choices — `choices` renders read-only, no
interaction layer), `title`, `body_markdown`, `image_entity` (a `zen_dojotools_generate_image`
slot — reference, not a trigger, see below), `alert_severity`/`alert_text`, `progress` (0-100).
`update` uses patch semantics — only supplied fields override; omitted fields keep the drawer's
existing value.

### Image correlation

`zen_dojotools_display` never calls `zen_dojotools_generate_image` itself. Two-step flow for a
freshly-generated image: (1) `show`/`update` with `image_entity=<slot>` (starts
`image_bound=false`, the view renders a placeholder), (2) separately call
`zen_dojotools_generate_image` with `correlation_id=<the show/update response's session_id>` and
the same slot. A new automation in this file (`Zen Display Surface — Image Correlation`) listens
for `image_generated`, scans every `display_session_*` drawer for a `session_id` match, and flips
`image_bound` true only on a match — a late event for a session that's since been superseded
(different `session_id`) finds no match and is silently dropped.

---

## Button-Ack Flow (`response_type`/`ack_owner`/`ack_context`)

`show`/`update` accept `response_type` (`yes_no` | `yes_no_ignore` | `ok_cancel` | `acknowledge`), mirroring `zen_dojotools_postman`'s response_type vocabulary. Omit it for a read-only view with no button row (today's default). `ack_owner` and `ack_context` are required alongside `response_type`, matching Postman's fields of the same name — `ack_owner` is who should receive the resulting `postman_ack` event (e.g. `autovac`, `taskmaster`, your own script name), `ack_context` disambiguates which question this is when a caller might have more than one outstanding.

A tap on the target fires a separate, internal-only script (`script.zenos_display_respond_internal`, never itself a mode on this tool — an agent can never supply its own answer) that writes the response into the same alertmanager response cache a phone-push ack uses, then clears the session.

Don't call `response_type` directly for a "wait for a human's call" flow — use `zen_dojotools_identity mode=request_live_ack` with `ack_notify_target=display` instead; it calls this tool on your behalf and polls the same cache.

### Interaction Layer (`mode=discover`)

`mode=discover`'s response includes an `interaction_layer{}` block, independent of `target_count`/`targets`:

| Field | Meaning |
|---|---|
| `deployed` | `true` only if both the shared session sensor and the internal respond script exist on this install |
| `shared_sensor` | The `zen_display_surface`-labeled sensor (`sensor.zen_display_surface_state` by default) if one exists, else `none` |
| `respond_script` | `script.zenos_display_respond_internal` if it exists, else `none` |
| `note` | Explains that `deployed: false` means the `display_room`/`response_type`/`also_notify_buttons` features on `zen_dojotools_alertmanager`'s fire mode won't work on this install, even if `target_count` shows one or more real castable displays. Deploying this isn't something an agent can self-serve — the Lovelace view is a raw `.storage` edit, the same caution bar as a restart — so the household needs to authorize the one-time setup. |

A display can exist and be castable (`target_count > 0`) while the interaction layer is not deployed — the two are independent facts, and `discover` reports both.

---

## `with_audio` (`show`/`update`)

Delegates to `zen_dojotools_media_manager mode=prefs_apply` for the resolved room
(`area_name(area_id(target))`) — **never guesses a source itself**. `prefs_apply` only applies
what's already been taught via `prefs_set` for that room/home-mode; if nothing's been taught,
it returns `status: no_pref` and the cast still proceeds (`audio_status` in the response says so
— `none`/`no_room`/`no_pref`/whatever `prefs_apply` itself reports). Default `false`: zero
Media Manager calls, fully silent.

**Not yet built**: the reverse direction — Media Manager consulting this tool's `mode=status`
before resolving a watch/listen intent onto a display-capable screen. Design intent only.

---

## Cert: `zenos.actuation.display_control`

Level 1, no live-ack tier (info boards aren't physical-security risk the way exterior lock
unlock is). Gates `show`/`update`/`dismiss` only — `discover`/`status`/`help` stay open. Grant
via `persona_editor mode=cert_req_grant cert_component=zenos.actuation.display_control cert_level=1`.

---

## Entity/Area Registry Aside

`zen_dojotools_labels` gained `area_assign`/`area_remove` modes the same night (Spook's
`homeassistant.add_entity_to_area`/`remove_entity_from_area`) specifically to fix a display
target with no area assigned (`with_audio` couldn't resolve a room for it). See that tool's own
readme for details — not duplicated here since it's a general registry capability, not
Display-specific.
