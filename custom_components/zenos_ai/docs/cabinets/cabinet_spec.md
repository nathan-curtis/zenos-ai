# **ZenOS-AI Cabinet Specification (v2.0)**

*The structure and access rules of a Cabinet in ZenOS-AI.*

---

## **1. Overview**

A **Cabinet** is a structured data volume stored in a Home Assistant sensor. The sensor's
`attributes.variables` mapping holds the volume header and every drawer. It is the basic unit of storage in
ZenOS-AI. Read and write it through [FileCabinet](../scripts/zen_dojotools_filecabinet_readme.md); the admin
tools create and repair it.

```mermaid
flowchart TD
  Sensor["Cabinet sensor entity"]
  Variables["attributes.variables mapping"]
  VolumeInfo["AI_Cabinet_VolumeInfo.value"]
  Context["_context drawer"]
  LabelIndex["_label_index.value"]
  Drawers["Named drawers"]
  Identity["Identity/profile drawers"]
  Tools["FileCabinet, Identity, Profile Editor"]

  Sensor --> Variables
  Variables --> VolumeInfo
  Variables --> Context
  Variables --> LabelIndex
  Variables --> Drawers
  Drawers --> Identity
  Tools --> Variables
```

---

# **2. Top-Level Anatomy**

```
states(sensor_id).attributes.variables
```

| Key | What it holds |
|---|---|
| `AI_Cabinet_VolumeInfo` | The volume header: identity, class, flags, access list |
| `_label_index` | Which drawers carry which label |
| `_zen_relationships` | Mounts into and out of this cabinet |
| `meta` | Volume state such as mounted |
| any other key | A drawer |

The first four are protected: FileCabinet will not write, delete, move or copy them. Use the admin tools.
Other keys starting with `_` are reserved, and need `force_action`.

One cabinet holds at most 196,608 characters. A write that would pass that is refused and logged.

---

# **3. AI_Cabinet_VolumeInfo**

```yaml
AI_Cabinet_VolumeInfo:
  value:
    id: "<GUID>"                  # required, unique
    friendly_name: "Example Household"
    type: "Household Cabinet"
    class: household              # picks the default access rules
    schema_version: 1
    validation: "ALLYOURBASEAREBELONGTOUS"
    created: "<ISO 8601>"
    updated: "<ISO 8601>"
    flags:
      system: false
      hidden: false
      read_only: false
      secure_mode: false
      gc_eligible: false
    acls:
      v: 2
      owner: "<cabinet GUID>"
      prime: ""
      partners: []
      ops: {}                     # empty: class defaults apply
```

* `id` is the cabinet's identity. Access lists and membership refer to it.
* `class` is one of `system`, `vault`, `dojo`, `kata`, `history`, `household`, `family`, `user`, `ai_user`,
  `scratchpad`, or empty. It is stored in the header and never read from a label.
* `validation` is a signature string. The Index and Manifest treat a sensor as a cabinet only when it
  matches.
* An expansion cabinet also has `cabinet_class: expansion` and `hosted_by`. It takes its host's access list.

---

# **4. The Label Index (`_label_index`)**

```yaml
_label_index:
  value:
    label_slug:
      - drawer_name
      - another_drawer
```

FileCabinet keeps it as drawers are written and relabelled. Keys are label slugs, values are lists of drawer
keys in this cabinet.

---

# **5. Drawers**

A drawer is an envelope around a payload:

```json
{
  "value": {},
  "timestamp": "2026-05-23T12:00:00-05:00",
  "meta": {},
  "acl": {"ops": {}}
}
```

| Field | Notes |
|---|---|
| `value` | The payload: mapping, list, string, number, boolean or null. Profile and identity drawers have stricter shapes (section 8) |
| `timestamp` | Set when the write asks for one |
| `meta` | Drawer settings. `meta.ro` makes the drawer read-only |
| `acl` | Optional. Overrides the cabinet's rules for this drawer |

A drawer whose `value` is `{mount_point: true, target_entity_id: ...}` points into another cabinet. Reads and
writes follow it, along with every key beneath it; delete, move and copy act on the pointer itself.

---

# **6. Access Control (ACL v2)**

Each cabinet has one access record. **Principals are cabinet GUIDs**, not names or entity ids.

| Field | Meaning |
|---|---|
| `owner` | The one owning principal |
| `prime` | The prime AI for this cabinet; empty means the household's |
| `partners` | Delegated principals |
| `ops` | Rules that differ from the class default |

There are four operations: `r` read, `w` write, `d` delete, `a` administer. Each rule is
`{cert, ack, who}`: the certificate a caller must hold (`capability:level`), whether a live acknowledgement is
needed, and who may ask.

| `who` token | Matches |
|---|---|
| `*` | Any caller |
| `@internal` | ZenOS's own calls, not an agent's |
| `@tool:<script>` | That one tool, which then needs no cert or ack |
| `@owner` `@prime` `@partner` `@self` | The matching principal; `@self` is the cabinet's own GUID |
| *(empty list)* | Admin tools only |

## Class defaults

| Class | Read | Write | Delete | Administer |
|---|---|---|---|---|
| `system` | any | admin | admin | admin |
| `vault` | admin | Identity | Identity, ack | admin |
| `dojo` | any | internal | internal | admin |
| `kata` | any | owner, internal | internal | admin |
| `history` | owner, prime, internal | internal | internal, ack | admin |
| `household`, `family` | any | prime, internal | prime, ack | any with `cabinet_admin:1`, ack |
| `user` | self, partner, prime, internal | same | partner, prime, ack | owner with `cabinet_admin:1`, ack |
| `ai_user` | self, prime, internal | self, internal | self, ack | self with `acl_take_ownership:1`, ack |
| `scratchpad` | any | any | any | prime |
| *(none)* | any | prime, internal | prime | admin |

The mount, dismount and provisioning tools may administer every class except the vault.

## Which rule wins

For each operation: a built-in lock, else the drawer's `acl.ops`, else the cabinet's `acls.ops`, else the
class default. Built-in locks cannot be overridden. They keep `zen_ai_certs`, `integrations_config` and the
`alert_response_` drawers to ZenOS's own tools, and `fc_acl_mode` and `cert_admin_console_bypass` to the
admin tools.

## Audit and enforce

The system cabinet's `fc_acl_mode` drawer sets the FileCabinet gate. `{mode: enforce}` refuses; anything
else, or no drawer, only logs.

---

# **7. Flags**

The factory sets `flags` when it creates a cabinet. They are not the access list: who may do what is
section 6. The system cabinet is read-only to FileCabinet, and `gc_eligible` marks Kata cabinets for
cleanup.

---

# **8. Valid Identity Cabinet Shapes**

Identity cabinets are normal cabinets plus role-specific drawers and membership edges. These are the minimum shapes other tools expect.

## Valid Person/User Cabinet

| Requirement | Expected Shape |
|---|---|
| Type label | `zen_user` or `zen_user_cabinet` role label on the cabinet entity |
| VolumeInfo | `AI_Cabinet_VolumeInfo.value.id` non-empty; `flags.user: true` where present |
| Profile drawer | `_user_profile.value` mapping |
| Profile identity | At least one usable display field: `name`, `preferred_name`, or `first_name` |
| Membership | `AI_Cabinet_VolumeInfo.value.default_family_guid` when joined to a family |
| Presence consent | `_user_profile.value.tracking.gps_zone` / `.room` explicitly true before Identity returns those fields |

Minimal profile payload:

```json
{
  "_user_profile": {
    "value": {
      "name": "Alex Garcia",
      "preferred_name": "Alex",
      "role": "head_of_household",
      "tracking": {
        "gps_zone": false,
        "room": false
      }
    }
  }
}
```

## Valid Family Cabinet

| Requirement | Expected Shape |
|---|---|
| Type label | `zen_family` or family cabinet role label |
| VolumeInfo | Stable GUID, validation string, family flag where present |
| Profile drawer | `_family_profile.value` mapping when named metadata exists |
| Members drawer | `members.value` mapping with `users`, `ai_users`, and `families` lists |
| Principal slots | `AI_Cabinet_VolumeInfo.value.acls.owner` (primary user GUID) and optional `acls.prime` and `acls.partners` |
| Nesting | Sub-families may appear in `members.families`; security resolution follows depth 2 only |

Minimal members payload:

```json
{
  "members": {
    "value": {
      "users": [],
      "ai_users": [],
      "families": []
    }
  }
}
```

## Valid Household Cabinet

| Requirement | Expected Shape |
|---|---|
| Type label | `zen_household` plus `zen_default_household_cabinet` for the default |
| VolumeInfo | Stable GUID, validation string, household/system flags where present |
| Profile drawer | `_household_profile.value` mapping with household name/address fields as known |
| Members drawer | `members.value.users`, `.ai_users`, `.families` lists |
| Head of Household | `AI_Cabinet_VolumeInfo.value.acls.owner` holds the HoH user cabinet's GUID |
| Prime AI | `AI_Cabinet_VolumeInfo.value.acls.prime` holds the prime AI cabinet's GUID |
| Manifest | `zen_identity_manifest.value` is rebuilt after membership changes |

Minimal household profile:

```json
{
  "_household_profile": {
    "value": {
      "household_name": "Garcia House",
      "timezone": "America/Chicago"
    }
  },
  "members": {
    "value": {
      "users": [],
      "ai_users": [],
      "families": []
    }
  }
}
```

## Valid AI User Cabinet

| Requirement | Expected Shape |
|---|---|
| Type label | `zen_ai_user` or `zen_ai_user_cabinet` role label |
| VolumeInfo | Stable GUID, validation string, AI user flag where present |
| Essence drawer | `zenai_essence.value` in three-layer `core / jacket / companion` shape |
| Persona name | `zenai_essence.value.jacket.name` non-empty and not the placeholder |
| Prime/partner links | `AI_Cabinet_VolumeInfo.value.acls.partners` (GUIDs) for delegation links |

See [Profile Editor](../scripts/zen_dojotools_profile_readme.md) for the canonical writer and [Identity](../scripts/zen_dojotools_identity_readme.md) for membership rules.

---

# **9. What Makes a Cabinet Usable**

* `variables` is a mapping.
* `AI_Cabinet_VolumeInfo.value` is a mapping with a non-empty `id` and the validation string.
* `_label_index.value` is a mapping.

CabinetAdmin's health check reports cabinets that fall short, and `repair_volumeinfo` fixes a header stored
as a string.

---

# **10. Minimal Example**

```yaml
variables:
  AI_Cabinet_VolumeInfo:
    value:
      id: "cab-123"
      class: user
      schema_version: 1
      validation: "ALLYOURBASEAREBELONGTOUS"
      flags:
        read_only: false
      acls:
        v: 2
        owner: "cab-123"
        prime: ""
        partners: []
        ops: {}

  _label_index:
    value:
      preference:
        - user_prefs

  user_prefs:
    value:
      theme: dark
      notifications: true
```
