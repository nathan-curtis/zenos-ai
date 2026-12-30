# OpenSearch for Index

Optional. With it, `zen_dojotools_index` takes plain `text` and answers with ranked `result.records`
(floors, areas, labels, devices, entities and, if you have a wiki alias, wiki pages). Without it,
Index works as before and `records.status` says `not_installed` or `unavailable`.

## What your OpenSearch server needs

| Need | For |
|---|---|
| HTTPS with a certificate Home Assistant trusts | every call |
| A graph read alias and a graph write alias (`zenos-hyperindex-read`, `zenos-hyperindex-write`) | your devices and entities |
| Optional wiki read alias (`zenos-wiki-read`), filled by your own indexer | wiki pages. Its name must contain `wiki` |
| A reader login: search on the read aliases | searching |
| A writer login, on the write alias: index and bulk writes, `indices:data/write/delete/byquery`, `indices:data/read/search`, `indices:data/read/scroll` | loading and removing stale records |
| The same writer: `indices:data/read/mget*`, `indices:data/write/update` | sending only what changed. Without them every record is sent whole each time |

One account can be both reader and writer: give it both sets of permissions and use its header in both
`secrets.yaml` lines. Two accounts are safer. The writer line is what turns upload on.

Meaning search is optional on top. It needs:

- an embedding model deployed on the server (BGE small, 384 dimensions, is what the similarity floors were tuned for);
- a default ingest pipeline that embeds `semantic_text` into `passage_vector`, falling back to `text`;
- a search pipeline named `zenos-hybrid-v1` that combines the two scores and supplies the default model.

## Set up

1. Add to `secrets.yaml`, each as the whole header value, and restart Home Assistant:

   ```yaml
   opensearch_authorization: "Basic <base64 of reader:password>"
   opensearch_sync_authorization: "Basic <base64 of writer:password>"
   ```

2. Store the address. This needs certificate `zenos.system.home_config_write`, and a person approves a new address.

   ```
   zen_dojotools_library  section=stacks  stack=opensearch  mode=stacks_configure
     input_json={"action":"set","url":"https://search.example.lan","aliases":"zenos-hyperindex-read,zenos-wiki-read"}
   ```

   The answer says `semantic: on` or `words only`. The address is stored only if it answered.

3. Check what would be sent, then load:

   ```
   input_json={"action":"preview"}     builds every record, sends nothing
   input_json={"action":"sync_test"}   writes made-up records, then removes them
   input_json={"action":"sync_now"}    full load; takes minutes
   ```

## Running it

- A full load runs nightly from Housekeeping, and after registry changes at most every four hours.
- Only new and changed records are sent whole. The log line is `OpenSearch full sync complete; accepted N of about M (U unchanged), ...`.
- People and trackers without location consent are never sent, and are left out again at search time.
  Anything deleted or hidden since the last load is dropped from results.
- `audiences=` (default `zen.agent,zen.household`) limits wiki pages. In guest mode only `zen.guest` is searched.

## Settings

In the household setting `integrations_config.opensearch`:

| Key | Meaning | Default |
|---|---|---|
| `model_id` | `off` turns meaning search off | empty: the search pipeline supplies the model |
| `min_score` | similarity floor for devices and entities | 0.88 |
| `wiki_min_score` | similarity floor for wiki pages | 0.83 |

The floors depend on the model and on the record text. With another model, check that nonsense words
return nothing and that ordinary requests still find their thing.

## Using the results

- `limit=` sets the page size (most 25). `records.next_offset`, when present, is the `offset=` for the
  next page. Wiki pages come on the first page only. There is no total: ranking covers the best 100.
- `diagnostics=true` adds rank, score, matched fields and query time.
- Records are references. Read live state with Inspect or the matching tool.

## When something is wrong

| You see | Meaning |
|---|---|
| `records.status: not_installed` | the provider file is not loaded |
| `unavailable`, reason `no_url_or_aliases` or `not_configured` | step 2 has not been done |
| `unavailable`, reason `auth_refused` | wrong reader login, or it may not search that alias |
| `unavailable`, reason `transport_unavailable_or_timeout` | server unreachable or certificate not trusted |
| `records.wiki.status: error` | the wiki alias could not be searched; devices and entities still answer |
| Sync log `items_refused` | the writer login lacks a permission in the table above |
