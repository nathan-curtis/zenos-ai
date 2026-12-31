# Connecting a service

Grocy, Mealie, Firefly III, Twenty, Zammad, Paperless-ngx, Wiki.js,
OpenSearch and [Spoolman](spoolman.md) are all connected the same way (from 2027.1).

## Two steps

1. **A person adds the login** to `secrets.yaml` and restarts Home Assistant.
   Each plugin's own page says how to make it.
2. **Set the address.** The agent can do this for you:

```yaml
action: script.zen_dojotools_systemtools
data:
  mode: integration_configure
  integration: grocy
  input_json:
    action: set
    url: https://grocy.example.com
  confirm_action: true
```

The address is tested with your login and stored in the household drawer
`integrations_config`. Without `confirm_action: true` you get a preview, because
setting an address sends that service's login to it. A new address also
asks a person to approve it before anything is sent.

| `integration` | secret |
|---|---|
| `grocy` | `grocy_api_key` |
| `mealie` | `mealie_bearer` |
| `firefly` | `firefly_iii_bearer` |
| `twenty` | `twenty_bearer` |
| `zammad` | `zammad_token` |
| `paperless` | `paperless_ngx_token` |
| `wikijs` | `wikijs_token_bearer` |
| `opensearch` | `opensearch_authorization` |
| `portainer` | `portainer_token` |
| `spoolman` | none: Spoolman has no login |

- `mode: integration_configure` with nothing else lists every installed service:
  its address, where the address comes from, the last test result and the secret
  it needs.
- `input_json: {action: reset}` removes a stored address.
- The tools take the same `input_json` with `mode: configure`: Inventory,
  Kitchen, Finance, Rolodex and Service Desk. For Paperless, Wiki.js and
  OpenSearch use Library with `section: stacks` and `stack:`.
- Changing an address by any path needs `zenos.system.home_config_write` for an agent.

## Portainer

Connect it like the others, or from the IT console:

```yaml
action: script.zen_dojotools_infra
data:
  mode: configure
  input_json:
    module: portainer
    action: set
    url: https://portainer.example.com:9443
  confirm_action: true
```

Connecting does not allow container control. Which containers the agent may
control is the scope of its `zenos.infra.container_control` certificate.
`input_json: {action: containers}` lists every container your Portainer key can
see and each one's standing:

| Standing | Start, restart | Stop, remove |
|---|---|---|
| `none` (not listed) | refused | refused |
| `ask` | yes | asks you each time |
| `allow` | yes | no prompt |
| `deny` | refused | refused |

```yaml
action: script.zen_dojotools_infra
data:
  mode: configure
  input_json:
    action: containers
    allow: [grocy]
    disallow: [mealie]
  confirm_action: true
```

Names are exact. The change is a certificate request, so a person approves it.
`allow` here gives `ask`; an administrator sets `allow` or `deny` with certadmin.
Stop and remove also need the certificate at level 3 (the default minimum).
The older `controllable_containers` list is no longer read.

## Deprecated: the `input_text` helpers

`input_text.grocy_url`, `mealie_url`, `firefly_url` and `twenty_url` are
deprecated in 2027.1 and **removed in 2027.2**. Until then they keep working.

A few minutes after Home Assistant starts, ZenOS tests each one and, if the
server answers, stores it for you. It writes a warning to the log
(`zenos_ai.integrations`) and does not put anything on your dashboard.
`integration_configure` marks a service `deprecated` while its helper still has
a value. After the address is stored you no longer need the helper.
