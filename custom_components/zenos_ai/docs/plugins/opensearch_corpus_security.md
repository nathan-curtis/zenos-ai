# OpenSearch corpus security

What your OpenSearch server has to provide when it offers ZenOS a catalog of
searchable collections ("corpora"). The server sets up and enforces access. Home
Assistant shows what the server says and does not manage it.

This is optional. [Index works with OpenSearch](opensearch.md) without a catalog.

## The catalog

A read alias `zenos-manifest-read` on the same address and reader login, one
document per corpus, the document ID equal to `key`:

| Field | Meaning |
|---|---|
| `schema_version` | `1`. Other versions are ignored |
| `key` | short name: lowercase letters, digits, `_`, `-` |
| `title`, `description` | shown in the menu |
| `read_alias` | `zenos-<name>-read` |
| `audiences` | audience labels the corpus uses, empty when it uses none |
| `access_statement` | which login was given what access, in plain words |
| `security_reference` | where your server-side setup is documented |
| `recipient_check` | what still has to be checked before a result is shown to a person |
| `search_pipeline`, `min_score` | hybrid pipeline name and similarity floor; empty pipeline means words only |
| `updated_at` | when the row was published, not how fresh the data is |
| `lens` | optional, see [Collections that answer lookups](#collections-that-answer-lookups) |
| `requires_cert`, `requires_level` | optional, see [Collections that require a certificate](#collections-that-require-a-certificate) |

The catalog describes choices and grants nothing. ZenOS takes no address or
permission from it and turns nothing on because a row exists. No secrets,
hostnames or URLs belong in it.

```yaml
action: script.zen_dojotools_library
data:
  section: stacks
  stack: opensearch
  mode: configure
  input_json:
    action: corpus_list
```

## Mounting a corpus

A corpus your household has not set up yet is offered to the user: the agent
says what it is and who has access, and asks. An admin approves:

```yaml
input_json:
  action: mount      # unmount takes it out again
  key: paperless
```

Mounting and unmounting each need `zenos.system.home_config_write`, a
person's approval and `confirm_action: true`; without it you get a preview. A
mounted corpus is searched by plain Index searches and comes back as its own
group, `records.collections`, beside the usual results, which do not change.
The nightly OpenSearch run tells the agent once about a new one.

A mountable corpus has these fields: `title`, `body`, `native_id`,
`updated_at` and `audience` (keyword). With a `search_pipeline` it also needs
`passage_vector`. Its results are marked `agent_only`: the agent may find them,
and must not show them to a person until the check in `recipient_check` passes.

## Collections that require a certificate

A catalog row may name a certificate and level (`requires_cert`, `requires_level`). The mount approval says
which one, or that there is none. Without it, or in guest mode, the collection returns nothing, and no backup
search runs in its place. A stricter level, or a first requirement, applies at the next catalog check.
Loosening it or changing the certificate takes an unmount and a new mount.

## Collections that answer lookups

A catalog row may say its collection can also be asked through ZenOS's lookups:

```json
"lens": {
  "intended": true,
  "contract": 1,
  "consumes": ["document", "company"],
  "applies_to": {"document": "native_id", "company": "company_id"},
  "returns": ["corpus_evidence"],
  "indexes": "paperless_ngx"
}
```

`consumes` takes `label`, `area_id`, `zone`, `company`, `product`, `ticket`, `document`, `household`,
`concept`, `entity_id`, `location` and `transaction`. There is no person type. `applies_to` names the field
in your index that holds each one. A mounted lens also answers plain text, from `title` and `body`. It answers
nothing to a guest, or when the collection has no audience labels.

`indexes` is optional. It names the system the collection indexes, and its ids must be that system's ids. The
collection then answers that search first, and the system's own search is the backup. Paperless (`paperless_ngx`),
Radar (`radar`), Firefly III (`firefly_iii`) and the CRM (`crm`) have that backup today. Firefly answers up to 5
matches without amounts. A backup result is marked `source: builtin`. After a mount or an update, the
built-in providers pick up text search at the next start of Home Assistant or the nightly run.

An admin can turn the order round for one mounted collection, with the same certificate and approval as
mounting:

```yaml
input_json:
  action: prefer
  key: paperless
  prefer: builtin    # or index, the default
confirm_action: true
```

## What the server must enforce

- The reader login may search, not write.
- Restrict each alias to the records that reader is meant to see, and test it
  with made-up allowed, excluded and unlabeled records, including the backing
  index and any other alias that reaches it.
- Reapply document level security when an index is replaced, before switching
  the alias.

## What this does not cover

Home Assistant signs in as one reader, so server security limits what the agent
can see, not who the agent tells. Before anything is shown to a person, the
current source (Home Assistant, Wiki.js, Paperless) has to say that person may
see it. That includes counts, titles and links. When it cannot be checked, the
answer is no.

## Adding a corpus

Before publishing a row, settle: which system is the authority and how records
link to Home Assistant IDs, who owns it, what may be copied into the index, how
access is withdrawn and stale records removed, how it is recovered, and how it
is monitored. Publish the row last. To withdraw a corpus, remove the row **and**
revoke its grant; removing the row alone revokes nothing.
