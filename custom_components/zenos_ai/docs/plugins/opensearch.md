# OpenSearch provider (optional)

Index's optional search provider (#101235). The scripts load without any setup and answer
`not_configured` until you do the three steps below. Nothing is exposed to agents yet.

## What it can do now

- `script.zen_codex_index_opensearch` `mode: probe`, `help` or `recall`
- `script.zen_root_opensearch` `probe` and `search` (internal; `search` applies consent and returns ids only)

Not built: semantic and hybrid recall, syncing ZenOS data into OpenSearch (#101236), and
the authorization that must exist before results reach an agent (#101240).

## Quick start: paste and replace

Replace everything in `<angle brackets>`.

**`secrets.yaml`**

```yaml
opensearch_authorization: "Basic <base64 of user:password>"   # see step 2
```

**Only if your server's certificate comes from your own CA.** Home Assistant will not
trust it on its own. Install the [Additional CA](https://github.com/Athozs/hass-additional-ca)
integration (HACS), put your root certificate in `/config/additional_ca/`, then add to
**`configuration.yaml`**. If you already have an `additional_ca:` block, add only the
indented line to it.

```yaml
additional_ca:
  opensearch_root: <your-root-ca>.crt
```

**Restart Home Assistant, then run** `script.zen_root_opensearch`:

```yaml
action_type: configure
url: https://<your-opensearch-host>:9200
aliases: zenos-hyperindex-read
```

The rest of this page explains each part.

## 1. In OpenSearch

Make a machine account for Home Assistant with read access to the ZenOS aliases only
(`indices:data/read/*` on those aliases). No cluster permission is needed: the probe is an empty
search on the first alias, so the alias must exist before configure. Use TLS; certificates are verified. A private CA needs the Additional CA block above.

## 2. In `secrets.yaml`

Add one line. The value is the whole `Authorization` header.

```yaml
# user and password (Basic)
opensearch_authorization: "Basic <base64 of user:password>"
```

If you are issued a token or API key instead, put it with its scheme, for example
`"Bearer <token>"` or `"ApiKey <key>"`, whichever your server expects.

To make the Basic value in PowerShell without putting the password in your history:

```powershell
$c = Get-Credential
"Basic " + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("$($c.UserName):$($c.GetNetworkCredential().Password)"))
```

## 3. Install and configure

1. Copy `plugins/opensearch/opensearch.yaml` in with your other plugins and restart Home
   Assistant. Add the secret first: Home Assistant will not load without the key.
2. Have your agent set it up: Library `mode: stacks_configure`, `stack: opensearch`, with `input_json`
   `{"action":"set","url":"https://your-opensearch-host","aliases":"zenos-hyperindex-read"}`. It needs
   the `zenos.knowledge.stacks_edit` certificate at level 2 and an `https` address. `action: inspect`
   reports the state. By hand, run `script.zen_root_opensearch` instead:

```yaml
action_type: configure
url: https://your-opensearch-host:9200
aliases: zenos-hyperindex-read
```

   The address is tested and stored only if it answers, under
   `integrations_config.opensearch` in the household cabinet.
3. Check later with `script.zen_codex_index_opensearch` `mode: probe`. `auth_refused`
   means the secret or account is wrong; `transport_unavailable_or_timeout` means the
   host is unreachable.

What ZenOS will write there: [graph projection contract](opensearch_graph_contract.md) (draft).

## Graph sync (not enabled for live data yet)

Needs a second `secrets.yaml` line with the **write** login, read only when a sync runs:

```yaml
opensearch_sync_authorization: "Basic <base64 of writer user:password>"
```

Copy `opensearch_push.sh` beside `opensearch.yaml` (the path is fixed:
`/config/packages/zenos_ai/plugins/opensearch/`), keep its Unix line endings, and restart. Through
Library `stacks_configure` `stack: opensearch`: `{"action":"preview"}` builds the graph records and
sends nothing; `{"action":"sync_test"}` writes made-up records and removes older ones. Loading your
own registries is refused in this version.

## Recall and consent (#101240)

`zen_codex_index_opensearch` `mode: recall` takes search text and/or `entity_ids`, `area_id`,
`label_id`. People and device trackers whose owner has not given `gps_zone` consent are left out
of the query before anything is searched, read from their profiles on every call. Only this
installation's `ha_registry` records are searched. The answer is looked up again in the live
registries, so deleted or hidden items are dropped. No stored document text, scores or totals are
returned. Index does not use it yet.

Every word must match first; if nothing has them all, results are ranked on any of them. Words with no
selected set answer with `result.records` alone. `ids_only` answers carry `records` too.

## Sync test

`stacks_configure` `{"action":"sync_test"}` writes three made-up records, writes two of them again
as a newer generation, checks that cleanup removes exactly the third, removes the other two and
counts zero. It also writes a made-up record owned by a person without location consent (only that
entity id is sent) and checks that the search leaves it out. `lifecycle_test` in the answer shows
each result.

## Live sync

Adding the writer line to `secrets.yaml` (`opensearch_sync_authorization`) is what turns upload on:
with an address stored and that line present, the full registry graph is sent at midnight, or now with
`stacks_configure` `{"action":"sync_now"}`. Entity, device, area, floor and label names and ids are
sent; no states or locations. People and device trackers without `gps_zone` consent are left out.
Without the writer line nothing is uploaded.

The writer needs a second account. Create the index and the `zenos-hyperindex-read` and
`zenos-hyperindex-write` aliases from [the graph contract](opensearch_graph_contract.md), and give
that account, on the write alias: index and bulk writes, `indices:data/write/delete/byquery`,
`indices:data/read/search` and `indices:data/read/scroll`. Put it in `secrets.yaml` as
`opensearch_sync_authorization`, then run `sync_test` before anything else.

