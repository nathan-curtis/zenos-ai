# 7. Labels and the Hypergraph

Chapter 11 describes labels as vocabulary. This chapter describes them as structure: how labels turn Home Assistant's flat list of entities into a graph that tools can query, and why that graph is a hypergraph rather than an ordinary one.

Labels were the first discovery of the whole project. In the first week, exposing Home Assistant's labels to the model instead of hiding them made a night-and-day difference in how well it understood the house. The hypergraph came nine months later and changed my direction overnight. Once labels were treated as hyperedges, Home Assistant stopped looking like a flat pile of entities and started looking like a connected world, and the hand-built commands I had been writing to assemble context stopped being necessary. Relationships tell as much of the story as the things.

## 7.1 Why a hypergraph

In an ordinary graph an edge connects exactly two nodes. You could model the house that way: the kitchen light is in the kitchen, the kitchen motion sensor is in the kitchen, the kitchen light is a main light. Every fact is a pair.

The trouble is that the useful facts are not pairs. "Main light" is one fact about a set of entities spread across every room. "Kitchen" is one fact about a set of entities of every kind. To say it with pairwise edges you need one edge per member, and a question like "the main lights in rooms that are occupied" becomes a traversal across thousands of edges.

A label is a single edge that connects every entity carrying it, however many there are. That is a hyperedge, and a graph built from hyperedges is a hypergraph.

```mermaid
graph LR
  subgraph Labels["Labels (hyperedges)"]
    K([kitchen])
    LR([living_room])
    MAIN([zen_lm_main])
    MOT([motion])
  end
  subgraph Entities["Entities (nodes)"]
    KL[light.kitchen_ceiling]
    KM[binary_sensor.kitchen_motion]
    LL[light.living_room_ceiling]
    LM[binary_sensor.living_room_motion]
    LA[light.living_room_strip]
  end
  K --- KL
  K --- KM
  LR --- LL
  LR --- LM
  LR --- LA
  MAIN --- KL
  MAIN --- LL
  MOT --- KM
  MOT --- LM
```

Four labels describe five entities, and every entity sits in more than one hyperedge. Each label is one fact, not one fact per member.

The payoff is that questions become set algebra. "The main light in the kitchen" is the intersection of two hyperedges. "Every motion sensor not in the kitchen" is a difference. Home Assistant's `label_entities()` returns a hyperedge as a set, and Jinja's `intersect`, `difference`, and `symmetric_difference` filters combine them.

```mermaid
graph LR
  A(["label_entities('kitchen')"]) --> I{{intersect}}
  B(["label_entities('zen_lm_main')"]) --> I
  I --> R[light.kitchen_ceiling]
```

## 7.2 Three tools over the graph

Three DojoTools read the graph, and all three live in `dojotools_index.yaml`. They share one file and one version, 5.1.0.

| Tool | Question it answers |
|---|---|
| `zen_dojotools_index` | Which entities does this combination of labels reach, and what surrounds them? |
| `zen_dojotools_query` (ZQ-1) | Which entities match these deterministic filters? |
| `zen_dojotools_inspect` | What exactly is this entity, area, floor, or device, right now? |

### Index

Index is the hypergraph reasoner. It takes two operands, each a label (`label_1`, `label_2`) or an explicit entity list (`entities_1`), and an `operator`: `AND`, `OR`, `NOT`, or `XOR`. It resolves each operand to a set, applies the operator, and returns the result along with its adjacency: the other labels that co-occur on the result. Adjacency is what makes Index a reasoner and not just a filter. Asking for the kitchen's entities also tells you what roles, signals, and systems live there.

With no operands, Index returns the whole label topology, a view of the graph itself. With `expand_entities: true`, it calls Inspect on the result for full detail.

Index protects the agent's context budget. Any call with no explicit `limit` that resolves more than 50 entities is capped at 50 and told to page with `limit` and `offset`. `dry_run` returns the count first, so an agent can size a query before running it. A request for recorder history without a `limit` is a hard error.

Index also reports the one blind spot of label resolution: a label applied to an area but not to any entity in it resolves to nothing, because Home Assistant does not propagate area labels to entities. Index says so instead of returning an empty set that looks like "nobody uses this label."

`mode=build_compact_index` writes `_compact_index`, a capped, ranked summary of the label registry, into the household cabinet. The prompt uses it as Friday's index of what labels exist (Chapter 17). It is rebuilt whenever labels change and on a schedule.

### Query (ZQ-1)

ZQ-1 is the deterministic selector underneath targeting. It takes explicit `target_entities`, or a domain, plus a `filter_json` of conditions (state, attributes, device class, labels, area) that combine with logical AND. The same input always selects the same entities. An unrecognized filter key is ignored by design, and ZQ-1 reports it, so a typo like `domains` for `domain` surfaces as a warning rather than a silent empty result.

### Inspect

Inspect turns identifiers into safe, complete records. For an entity it returns state, timestamps, friendly name, domain, labels, a sanitized attribute map (values reduced to scalars, mappings, or sequences, with stringified structures rehydrated), and whether the entity is eligible for long-term statistics. It also answers area, floor, device, person, and integration questions directly.

When the entity is a cabinet, Inspect returns only the cabinet's header: GUID, version, type flags, validation signature. Drawer contents stay behind FileCabinet (Chapter 8). Reading a cabinet's identity is harmless. Reading its memory is FileCabinet's job.

Here is a question no single sensor can answer, asked of Friday:

<p align="center">
  <img src="images/ch07_whats_open.png" width="420" alt="Asked what is open right now, Friday lists the open doors room by room: the studio's main and closet doors, the guest room door and closet doors, and doors in the laundry room, master bedroom, office and powder room. She gives the garage entry door lock's state, and says no garage doors or shades are open." />
</p>

*Friday asked what is open right now. The answer crosses door contacts in every room, a lock, the garage doors and the shades, and groups them by room. No single sensor or group holds that list; it comes from labels and rooms. Real 2026.11.0 output, November 2026; the lock state blurred.*

## 7.3 Resolution rules

Every tool that acts on the house follows the same order to find its targets:

1. An explicit entity ID from the caller, used as given. If it does not exist, the call fails with `not_found`. It is never silently replaced.
2. A role label intersected with a room label (Chapter 11).
3. A tool's own documented fallback chain, where it has one, for example ZenLux's role order within a room.

A tool never guesses an entity ID from a naming convention. The one entity every tool is most tempted to guess, a room's state sensor, is found by intersecting `zen_room_state` with the room's label.

Labels describe the house. What ZenOS itself knows and remembers lives somewhere else: the cabinets, the other half of the graph.

<!-- where -->
## 7.4 Where to look

Every claim in this chapter can be checked in the code. These are the places to start.

* Label set logic and the hypergraph: [`dojotools_index.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_index.yaml) (`hypergraph`, `label_entities`). Docs: [zen_dojotools_index_readme.md](../scripts/zen_dojotools_index_readme.md).
* The ZQ-1 query filter: [`zen_query.jinja`](../../../../custom_templates/zenos_ai/zen_query.jinja) (`macro`). Docs: [zen_query_jinja.md](../custom_templates/zen_query_jinja.md).
* Reporting a label applied only to an area, instead of an empty result: [`dojotools_index.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_index.yaml) (`area-only label mismatch`). Docs: [zen_dojotools_index_readme.md](../scripts/zen_dojotools_index_readme.md).
<!-- /where -->

<!-- nav -->
---

[← Home Assistant as Substrate](06_home_assistant_substrate.md) · [Contents](00_toc.md) · [Doc hub](../readme.md) · [Cabinets as Graph →](08_cabinets_as_graph.md)
<!-- /nav -->
