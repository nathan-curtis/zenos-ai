# Machines: the running signal

The machine watcher (`ZenOS -- Plant Machine Watch`, needs Spook 6.2) tracks any machine from one entity that says whether it is running. Set a machine up with `zen_dojotools_plant mode=machine_setup`.

## Bring your own sensor

ZenOS supports any running sensor that provides:

| It must | Detail |
|---|---|
| be an entity with a state | a `binary_sensor`, `sensor`, `switch` or the appliance's own status entity |
| read `off`, `idle` or `error` when the machine is not running | any other word (`on`, `washing`, `drying`) means running |
| not be a number | a power reading is turned into a sensor first, below |

No attributes, no name and no entity ID convention. The watcher handles pauses and blips itself: 5 unbroken minutes confirms a start, 15 quiet minutes ends a run, and a run under 20 minutes is not counted.

## If you only have a power reading

A number is not a running signal. Make one of these from it, then run `machine_setup` with the new entity.

### Threshold helper (no YAML)

1. Settings, Devices & services, Helpers, Create helper, **Threshold**.
2. Input sensor: the machine's power sensor.
3. Upper limit: a little above what the machine draws when it is on but idle.
4. Hysteresis: a few watts, so it does not flap.

### Template binary sensor (odd power profiles)

```yaml
template:
  - binary_sensor:
      - name: "Dishwasher Running"
        unique_id: dishwasher_running
        device_class: running
        state: "{{ states('sensor.dishwasher_power') | float(0) > 5 }}"
        delay_off: "00:02:00"
        availability: "{{ has_value('sensor.dishwasher_power') }}"
```

Pick the number from the machine's own history: above its standby draw, below its lowest working draw.
