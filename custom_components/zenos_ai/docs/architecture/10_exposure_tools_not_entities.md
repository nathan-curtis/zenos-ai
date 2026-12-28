# 10. Exposure: Tools, Not Entities

Everything in Part II describes the graph. This chapter is about how much of it an agent sees directly, and the answer I recommend is: none of it. Expose the tools. Expose zero entities. Let the tools read the house.

That reverses what Volume 1 said. Volume 1 assumed Friday receives the full live state of every entity on every turn, and treated that as a correctness guarantee. In practice it was the most expensive and least safe way to give an agent a house.

I learned this the expensive way. Early on I deliberately exposed far more of the house than anyone should, to find the limits, and paid for it in the monthly bill and in behavior. Somewhere past a thousand entities with heavy context, the model started losing the basic intents first: it would try to turn on a light, believe it had, and no tool would fire. It took a year and a half, and a lot of work on the tools themselves, before the obvious conclusion could run for real. In September 2026 Friday ran with zero entities exposed and only the tools, and it was noticeably faster immediately.

Here is what that configuration looks like, and what it can still do:

<p align="center">
  <img src="images/ch10_expose_tools_only.png" width="300" alt="Home Assistant's Expose list for the conversation agent, grouped by domain: 63 entities, all in the Script group, every one a ZenOS tool in the AI Toolbox area, from Zen DojoTools Alarm Panel through ZenOS IT Console. No device, sensor, light or media player is exposed. The middle of the list is cut down to a note reading 49 more, every one a ZenOS tool." />
</p>

<p align="center">
  <img src="images/ch10_tv_off.jpg" width="420" alt="Asked whether she knows how to turn off the living room TV, Friday answers: Done, the living room TV is off." />
</p>

*Above: everything this agent is shown. Sixty-three entries, every one a ZenOS tool script, and not a single device; the middle of the list is cut down here. Below: Friday asked to turn off the living room TV, which is not on that list. She does it anyway, through Media Manager, behind its certification. Real 2026.11.0 output, November 2026.*

## 10.1 Two ways to reach the house

Home Assistant lets a conversation agent reach the house two ways. It can be shown entities directly, through Assist's entity exposure, and act on them with Home Assistant's built-in intents. Or it can be given tools, scripts exposed over MCP or as agent tools, and reach the house only through them.

```mermaid
graph TB
  subgraph Before["Entity exposure"]
    A1[Agent] --> E1[every exposed entity<br/>in context every turn]
    A1 --> I1[built-in intents<br/>act on entities directly]
  end
  subgraph After["Tool exposure"]
    A2[Agent] --> T[DojoTools]
    T --> IDX[Index / Query / Inspect<br/>find what matters]
    T --> GATE[resolve targets, check certs,<br/>preview, confirm]
    GATE --> H[the house]
  end
```

With entity exposure, the agent carries the house in its context on every turn, and it can act on anything it can see, bypassing whatever rules a tool would have enforced. With tool exposure, the agent asks for what it needs when it needs it, and every action passes through a tool that resolves targets, checks certification, and returns a consistent answer.

## 10.2 Why tools win

**Context.** Every exposed tool's description is resent on every turn, and so is every exposed entity. A hundred tools at around 1,024 characters of description each is roughly 25,600 tokens before the conversation starts. The 2026.10.0 description pass cut agent-facing descriptions to a quarter to a third of their previous size, bringing that to roughly 16,000, by moving detail into `mode=help` (Chapter 12). Removing entity exposure removes another large block entirely. The result is a direct cut to time-to-first-token on every request.

**Safety.** Certification (Chapter 19) only governs actions that go through a gated tool. An entity exposed directly to a built-in intent can be acted on without any certification check at all. An exterior lock exposed as an entity is an exterior lock with no live acknowledgement in front of it. Exposing zero entities is what makes the certification model complete.

**Meaning.** A raw entity list tells the agent that `binary_sensor.kitchen_motion` is `on`. A tool tells it that the kitchen is occupied, which light is the main light, that the room is paused, and that the door is open. The tool reads the graph through the ontology. Raw exposure hands the agent the graph without the ontology and leaves it to guess.

## 10.3 How an agent works with zero entities

The pattern is the same for every task: use Index or Query to find the thing, use Inspect when you need detail, use the domain tool to act on it.

* "Is anyone in the office?" Room Manager `mode=get` for the office.
* "Turn off the lights downstairs." ZenLux, which resolves the downstairs rooms and their lights itself.
* "What's the battery on the back door lock?" Index or Inspect on the lock.

At no point does the agent need an entity exposed. The tools resolve every target from labels (Chapter 7).

## 10.4 What to expose

| Expose | Do not expose |
|---|---|
| Agent-facing `zen_dojotools_*` tools | Entities (none) |
| | AdminTools, Roots, Sutras, Stacks, Codices |
| | Maintenance scripts |

AdminTools stay off the agent surface (Chapter 20). Each tool's manifest declares whether it is meant to be exposed (`mcp_exposed`), and the getting-started guide carries the current exposure list.

Since 2026.11.0 that is enforced, not just advised. Flynn's admin plane guard unexposes every `zen_admintools_*` script from every voice assistant (Assist, and so MCP; Alexa; Google) at start, every hour, and whenever a tool asks. `prompt_loader`, which holds the lock switches and the cortex, and anything labeled `zen_never_expose` are always unexposed. Unexposing only tightens, so it asks no one. Ectoplasm's `entity_expose` refuses the admin plane whatever certification the caller holds, and `mcp_sync` flags an exposed admin tool as critical. A test server that needs admin tools on the agent surface sets the system cabinet's `admin_plane_guard` drawer to `listed`, which unexposes only the entities it names.

Not exposing an entity does not make it disappear. Exposure decides how an agent reaches a thing, not whether the thing exists. An entity that is enabled in Home Assistant but not exposed is still real and current, and the Index and the tools still find it. Cortex 44, 'Open Door', says so to the agent in as many words, because an agent that reads an unexposed entity as missing will tell you your house has less in it than it does.

> **Not yet built.** Even with trimmed descriptions, the full tool surface is sent every turn. A tool-search layer that sends a small set of core tools and lets the agent discover the rest on demand would cut this further. That depends on what Home Assistant's own agent integration supports, and it is likely to be the recommended configuration if it becomes available.

Showing the agent no entities only works if it can make sense of what the tools hand back. A graph an agent cannot interpret is still grandma's box. What makes it readable is an ontology, and that is Part III.

<!-- where -->
## 10.5 Where to look

Every claim in this chapter can be checked in the code. These are the places to start.

* The directive that overrides Home Assistant's instruction to call GetLiveContext: [`dojotools_admintools_prompt_loader.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_admintools_prompt_loader.yaml) (`INSTALLATION OVERRIDE`). Docs: [zen_dojotools_admintools_readme.md](../scripts/zen_dojotools_admintools_readme.md).
* Whether a tool is exposed to agents is declared in its manifest: [`zenos_manifest.jinja`](../../../../custom_templates/zenos_ai/zenos_manifest.jinja) (`mcp_exposed`). Docs: [zenos_manifest_jinja.md](../custom_templates/zenos_manifest_jinja.md).
* Index as the way in when nothing is exposed: [`dojotools_index.yaml`](../../../../packages/zenos_ai/dojotools/dojotools_index.yaml) (`hypergraph`). Docs: [zen_dojotools_index_readme.md](../scripts/zen_dojotools_index_readme.md).
<!-- /where -->

<!-- nav -->
---

[← Spatial Topology](09_spatial_topology.md) · [Contents](00_toc.md) · [Doc hub](../readme.md) · [Vocabulary →](11_vocabulary.md)
<!-- /nav -->
