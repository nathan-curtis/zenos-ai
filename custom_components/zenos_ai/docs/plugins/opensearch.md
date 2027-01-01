# OpenSearch provider (optional)

Optional. With it, `zen_dojotools_index` takes plain `text` and answers with ranked
`result.records`: floors, areas, labels, devices, entities and, if you have a wiki alias, wiki pages.
Without it Index works as before and `records.status` says `not_installed` or `unavailable`.
Permissions, settings and a failure table for operators are in the
[provider README](../../../../packages/zenos_ai/plugins/opensearch/README.md).

## What you need before you connect

ZenOS connects to an OpenSearch server you already run. It does not install one, and it does not create indices,
aliases, accounts or pipelines. Set those up first.

**On the server**

| Need | Notes |
|---|---|
| HTTPS that Home Assistant can reach | the certificate must be trusted; a private CA needs the Additional CA step below. Plain `http` is refused |
| The backing index, its mapping, and the `zenos-hyperindex-read` and `zenos-hyperindex-write` aliases | from the [graph contract](opensearch_graph_contract.md). The read alias must exist before you configure |
| A reader account | `indices:data/read/*` on the read aliases. No cluster permission |
| A writer account, only to load your devices and entities | on the write alias: index and bulk writes, `indices:data/write/update`, `indices:data/write/delete/byquery`, `indices:data/read/search`, `indices:data/read/scroll`, `indices:data/read/mget*` |

**One account or two?** One account works: give it both sets of permissions and put its header in both
`secrets.yaml` lines. Two is safer: searching uses its password constantly, and a read-only account cannot
change or delete what your agent reads. Either way the writer line is the upload switch: leave it out and
ZenOS only reads.

**In Home Assistant**

| Need | Notes |
|---|---|
| `opensearch_authorization` in `secrets.yaml` | the reader's header. Add it before the package: Home Assistant will not load without it |
| `opensearch_sync_authorization` in `secrets.yaml` | the writer's header. Without it nothing is uploaded, and searching finds only what something else put there |
| `opensearch.yaml` and `opensearch_push.sh` in `/config/packages/zenos_ai/plugins/opensearch/` | the script keeps its Unix line endings |
| An agent holding `zenos.system.home_config_write` (plus a person's approval for a new address) | to store the address through Library. You can run the script by hand instead |

**Optional**

- Wiki pages in results: a read alias with `wiki` in its name, filled by your own indexer. ZenOS does not fill it.
- Ranking by meaning: an embedding model, an ingest pipeline and a search pipeline ([below](#meaning-search-optional)).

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
   the `zenos.system.home_config_write` certificate, a person's approval for a new address, and an `https` address. `action: inspect`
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

What ZenOS will write there: [graph projection contract](opensearch_graph_contract.md).

## Searching

Give Index `text`, alone or with a seed (area, label, entities), to search within it.

- Every word must match first. If nothing has them all, looser matches (any word, word beginnings) are tried.
- `limit=` sets the page size (most 25). `records.next_offset`, when present, is the `offset=` for the next
  page. Wiki pages come on the first page only. There is no total: ranking covers the best 100.
- `diagnostics=true` adds rank, score, matched fields and query time.
- A real device ranks ahead of its own sensors and of dashboard cards.
- Records are references. Read live state with Inspect or the matching tool.
- A limited answer says so in `records.redaction` (`redacted`, `reasons`, `note`): `guest_mode`, where the wiki
  is limited to guest-visible pages and mounted collections are not searched, or `cert_required`, which names
  the collection and the cert. It gives no counts or hidden names. **An empty result with a redaction note does
  not mean nothing exists.** Consent exclusions apply to every search and are not flagged.

### Wiki pages

An alias with `wiki` in its name (for example `zenos-wiki-read`) is searched when you give words only. ZenOS
does not fill it; your own indexer does. A page is shown only if the wiki, asked at that moment, still has it
published at the same path. `audiences=` (default `zen.agent,zen.household`) limits what is searched; in guest
mode only `zen.guest` is.

### Meaning search (optional)

Needs an embedding model on the server, an ingest pipeline that embeds `semantic_text`, and a search pipeline
named `zenos-hybrid-v1`. The [provider README](../../../../packages/zenos_ai/plugins/opensearch/README.md)
lists them. Setup turns it on by itself when the server has these, and answers `semantic: on` or `words only`.
Set `model_id` to `off` to turn it off.

## Privacy

People and device trackers whose owner has not given `gps_zone` consent are never uploaded, and are left out
of every search, read from their profiles on each call. Only this installation's records are searched, and each
answer is checked against the live registries, so deleted or hidden items are dropped.

## Sync test

`stacks_configure` `{"action":"sync_test"}` writes made-up records, checks that cleanup removes exactly the
stale one, removes them and counts zero. It also checks that a person without location consent is left out of
search. `lifecycle_test` in the answer shows each result. `{"action":"preview"}` builds the real records and
sends nothing.

## Live sync

Adding the writer line to `secrets.yaml` turns upload on. With an address stored and that line present, the
registry graph is loaded nightly, after registry changes (15 minutes after the first one, at most every four
hours), or now with `stacks_configure` `{"action":"sync_now"}`. Entity, device, area, floor and label names,
ids, types, maker, model and label descriptions are sent; no states or locations. Only new and changed records
are sent whole. Cleanup removes only ZenOS's own registry records, so another writer's documents in the same
index are left alone. Without the writer line nothing is uploaded.

Uploading needs write permissions, on the same account or a separate writer (safer). Create the index and the `zenos-hyperindex-read` and
`zenos-hyperindex-write` aliases from [the graph contract](opensearch_graph_contract.md), and give the
writing account, on the write alias: index and bulk writes, `indices:data/write/delete/byquery`,
`indices:data/write/update`, `indices:data/read/search`, `indices:data/read/scroll` and
`indices:data/read/mget*`. Put it in `secrets.yaml` as `opensearch_sync_authorization`:

```yaml
opensearch_sync_authorization: "Basic <base64 of writer user:password>"
```

Keep `opensearch_push.sh` beside `opensearch.yaml` in `/config/packages/zenos_ai/plugins/opensearch/`, with
its Unix line endings, then run `preview` and `sync_test` before anything else.

## Corpus catalog

A server can also offer a menu of corpora. A mounted one can answer a system's search first, with that
system's own search as the backup. See [OpenSearch corpus security](opensearch_corpus_security.md).
