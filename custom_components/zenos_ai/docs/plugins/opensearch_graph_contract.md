# OpenSearch graph projection contract (schema 1, draft)

What ZenOS writes for the HyperIndex graph, and what the receiving side must provide. HyperIndex and
the Home Assistant registries stay the source; OpenSearch holds a copy that can be thrown away and
rebuilt. Nothing here is built yet.

## What is a record
One record for each floor, area, label, device and entity. A relationship is a field on the record:
an entity has at most one `device_id` and `area_id`, and any number of `label_ids`. There are no
separate edge records. An entity with no area of its own takes its device's area.

Not sent: states, history, attributes, cabinet drawers, secrets. Disabled and hidden entities are
left out, and so is a device with no entity. Membership is the current one; no history of the graph is kept.

## Identity
`record_id` = `<install_id>:<kind>:<native id>`, also used as the document `_id`. `install_id` is the
household's identifier. Floor, area, label and device ids survive a rename. An `entity_id` does not:
a renamed entity appears as a new record and the old one is removed by the cleanup below.

## Revisions and deletion
- `generation` is the export run's time in milliseconds, sent as an `external_gte` version: an older run
  cannot overwrite a newer one, and repeating a run is harmless.
- `content_hash` covers the record without `generation` and `observed_at`, so a change can be seen.
- Every run sends the whole graph. After a run with no item errors, records of this `install_id` with
  an older `generation` are deleted. A moved, renamed or deleted thing goes this way; there are no
  tombstone documents. A run with any error deletes nothing.
- One run a day meets the 24 hour deletion deadline, provided it succeeds; a failed run is reported.

## Privacy
`classification` is `household` or `personal`. Records for people and trackers are `personal`, name
their `subject_ids` and carry `consent_scope` `zone`. ZenOS filters on these before a search; the
reader login is not given to agents.

## Aliases, logins and requests
| Use | Alias | Login | Needs |
|---|---|---|---|
| Search | `zenos-hyperindex-read` | reader | search on the alias |
| Load | `zenos-hyperindex-write` | writer | bulk index on the alias |
| Cleanup | `zenos-hyperindex-write` | writer | delete by query on the alias |

The receiving side creates the templates, backing indices and aliases. Load requests are
`POST _bulk?require_alias=true`, `application/x-ndjson`, ending with a newline, at most about 90 KB
each. Every item's result is checked, also on HTTP 200.

## Mapping
```json
{
  "mappings": {
    "dynamic": "strict",
    "properties": {
      "schema_version": {
        "type": "integer"
      },
      "record_id": {
        "type": "keyword"
      },
      "kind": {
        "type": "keyword"
      },
      "install_id": {
        "type": "keyword"
      },
      "source": {
        "type": "keyword"
      },
      "source_ref": {
        "type": "keyword"
      },
      "entity_id": {
        "type": "keyword"
      },
      "device_id": {
        "type": "keyword"
      },
      "area_id": {
        "type": "keyword"
      },
      "floor_id": {
        "type": "keyword"
      },
      "label_ids": {
        "type": "keyword"
      },
      "person_ids": {
        "type": "keyword"
      },
      "domain": {
        "type": "keyword"
      },
      "device_class": {
        "type": "keyword"
      },
      "integration": {
        "type": "keyword"
      },
      "name": {
        "type": "text",
        "fields": {
          "raw": {
            "type": "keyword",
            "ignore_above": 256
          }
        }
      },
      "text": {
        "type": "text"
      },
      "classification": {
        "type": "keyword"
      },
      "consent_scope": {
        "type": "keyword"
      },
      "subject_ids": {
        "type": "keyword"
      },
      "content_hash": {
        "type": "keyword"
      },
      "generation": {
        "type": "long"
      },
      "observed_at": {
        "type": "date"
      }
    }
  }
}
```

## Sample load (made-up data)
```
{"index":{"_index":"zenos-hyperindex-write","_id":"demo-home:floor:ground","version":1798524000000,"version_type":"external_gte"}}
{"schema_version":1,"record_id":"demo-home:floor:ground","kind":"floor","install_id":"demo-home","source":"ha_registry","source_ref":"ground","name":"Ground Floor","floor_id":"ground","classification":"household","consent_scope":"none","subject_ids":[],"text":"Ground Floor","content_hash":"842d41d324d540e69cec10fd742fc9a8","generation":1798524000000,"observed_at":"2026-12-29T06:00:00+00:00"}
{"index":{"_index":"zenos-hyperindex-write","_id":"demo-home:area:kitchen","version":1798524000000,"version_type":"external_gte"}}
{"schema_version":1,"record_id":"demo-home:area:kitchen","kind":"area","install_id":"demo-home","source":"ha_registry","source_ref":"kitchen","name":"Kitchen","area_id":"kitchen","floor_id":"ground","classification":"household","consent_scope":"none","subject_ids":[],"text":"Kitchen kitchen","content_hash":"e518f0e3ed1dd96814adf02cce83cd30","generation":1798524000000,"observed_at":"2026-12-29T06:00:00+00:00"}
{"index":{"_index":"zenos-hyperindex-write","_id":"demo-home:label:laundry","version":1798524000000,"version_type":"external_gte"}}
{"schema_version":1,"record_id":"demo-home:label:laundry","kind":"label","install_id":"demo-home","source":"ha_registry","source_ref":"laundry","name":"Laundry","label_ids":["laundry"],"classification":"household","consent_scope":"none","subject_ids":[],"text":"Laundry laundry","content_hash":"fc29f2a3a4b2f3082ccd41c01127e361","generation":1798524000000,"observed_at":"2026-12-29T06:00:00+00:00"}
{"index":{"_index":"zenos-hyperindex-write","_id":"demo-home:device:0000demo0001","version":1798524000000,"version_type":"external_gte"}}
{"schema_version":1,"record_id":"demo-home:device:0000demo0001","kind":"device","install_id":"demo-home","source":"ha_registry","source_ref":"0000demo0001","name":"Demo Plug","device_id":"0000demo0001","area_id":"kitchen","floor_id":"ground","integration":"demo","classification":"household","consent_scope":"none","subject_ids":[],"text":"Demo Plug kitchen","content_hash":"d2c7acc26d46fbe419153d8273b717b4","generation":1798524000000,"observed_at":"2026-12-29T06:00:00+00:00"}
{"index":{"_index":"zenos-hyperindex-write","_id":"demo-home:entity:sensor.demo_plug_power","version":1798524000000,"version_type":"external_gte"}}
{"schema_version":1,"record_id":"demo-home:entity:sensor.demo_plug_power","kind":"entity","install_id":"demo-home","source":"ha_registry","source_ref":"sensor.demo_plug_power","name":"Demo Plug Power","entity_id":"sensor.demo_plug_power","device_id":"0000demo0001","area_id":"kitchen","floor_id":"ground","label_ids":["laundry"],"domain":"sensor","device_class":"power","integration":"demo","classification":"household","consent_scope":"none","subject_ids":[],"text":"Demo Plug Power kitchen power laundry","content_hash":"2596fb7f61b453b2dbdc146504260b56","generation":1798524000000,"observed_at":"2026-12-29T06:00:00+00:00"}
{"index":{"_index":"zenos-hyperindex-write","_id":"demo-home:entity:person.demo_resident","version":1798524000000,"version_type":"external_gte"}}
{"schema_version":1,"record_id":"demo-home:entity:person.demo_resident","kind":"entity","install_id":"demo-home","source":"ha_registry","source_ref":"person.demo_resident","name":"Demo Resident","entity_id":"person.demo_resident","person_ids":["person.demo_resident"],"domain":"person","integration":"person","classification":"personal","consent_scope":"zone","subject_ids":["person.demo_resident"],"text":"Demo Resident","content_hash":"3912d71e72f0eb7c8e29a2a78ade0f5c","generation":1798524000000,"observed_at":"2026-12-29T06:00:00+00:00"}
```

## Sample cleanup
`POST zenos-hyperindex-write/_delete_by_query`
```json
{
  "query": {
    "bool": {
      "filter": [
        {
          "term": {
            "install_id": "demo-home"
          }
        },
        {
          "range": {
            "generation": {
              "lt": 1798524000000
            }
          }
        }
      ]
    }
  }
}
```

## Tests for the receiving side
1. Load the sample twice: the second run changes nothing in count.
2. Load it with a lower `version`: every item is refused.
3. Raise `generation`, leave one record out, run the cleanup: that record is gone, the rest remain.
4. A record with an unknown field is refused.
5. The reader cannot write; the writer cannot touch an index outside its alias.

## Sharing the index

Wiki records and registry records can share the index and installation id. Each writer removes only its own
records: ZenOS cleanup deletes `source=ha_registry` only.
