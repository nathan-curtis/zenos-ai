# Spoolman: filament spools (optional)

With [Spoolman](https://github.com/Donkie/Spoolman), Print Shop keeps track of each physical spool. Spoolman
is the record of the spool; Grocy stays with buying and restocking. New in 2027.1.

## Install

Copy the `packages/zenos_ai/plugins/spoolman/` folder in with your other plugins (two files) and restart Home
Assistant. You need your own Spoolman server; it has no login.

```yaml
action: script.zen_dojotools_systemtools
data:
  mode: integration_configure
  integration: spoolman
  input_json:
    action: set
    url: http://spoolman.example.com:7912
  confirm_action: true
```

Setting the address needs `zenos.system.home_config_write` for an agent, and a person approves a new one.
See [Connecting a service](connecting_services.md).

## Modes

All are modes of `zen_dojotools_print_shop`. Reading is open. A confirmed write needs
`zenos.media.print_control`, and every write previews first.

| Mode | What it does |
|---|---|
| `spool_list`, `spool_get` | Spools, filaments or vendors (`record`). The list pages with `limit` and `offset` |
| `spool_intake` | Add up to 10 lines (20 spools) from their labels. The preview returns a `batch_id`; repeat with it and `confirm_action: true` |
| `spool_update`, `spool_use`, `spool_weigh` | Change a spool, record grams used, or set what is left from a scale reading with the reel |
| `spool_archive` | Put away a finished spool. Nothing is deleted |
| `spool_unmatched` | Loaded AMS trays with no spool on file, each with a ready intake line |
| `spool_log_job` | After a finished print, take each tray's grams off the spool filed there, once per job. A tray that reads empty is not charged |
| `spool_set_tray` | Set an AMS tray on the printer to match the spool filed there. Not for RFID trays or during a print. Needs a printer Home Assistant can control |

The last three need a Bambu Lab printer with AMS trays, from the `ha-bambulab` integration.

**Empty trays.** The printer files all of a job's grams under the tray it started on. If that tray now reads
empty, the spool may have run out and the AMS switched to another, or it was unloaded. `spool_log_job`
leaves it out, lists it in `tray_empty` and does not charge it. Say what happened, then log each spool with
`spool_use`.

**Read-only printers.** A Bambu with MQTT encryption on and Developer LAN mode off can be read but not set.
`spool_set_tray` sends nothing and returns `would_set`, the values to enter on the printer or in Bambu
Studio. `status`, `readiness` and `brief` say which you have in `access`. Spool tracking works either way.

## Telling ZenOS which spool is in which tray

A spool's `location` names its tray: `AMS 1 slot 3`, or the name of the Grocy location whose
`homeassistant_entity_id` userfield is that tray's sensor.

## Proven, and not

Adding spools and listing unmatched trays have run live, and `spool_log_job` has read a real print's grams per tray in preview.
Confirming that charge, the empty-tray warning, filling a spool from an RFID tag and sending a tray to a
printer have not.
