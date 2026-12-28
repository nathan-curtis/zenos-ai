# 17. Context Construction

Everything in Parts II and IV comes together at one point: the moment an agent's prompt is built. This is where the graph, read through the ontology, becomes the twin the agent actually reasons over. It happens in one macro, `render_prompt()` in `custom_templates/zenos_ai/zen_os_1.jinja`, called by the conversation agent's prompt template on every turn.

It is worth stating precisely, because it is the idea the rest of the system turns on. Call the house's graph $G$ and the ontology $O$. The twin is neither of them. It is a resolution:

$$T_a(t) = R_a(G, O, t)$$

the view of $G$ that agent $a$ can assemble, read through $O$, at moment $t$. It is built from three things: summaries the Monastery maintained before anyone asked, live state read at that moment, and the identity and context of the agent it is for. One agent at two moments gets two twins. Two agents at the same moment get different twins once each caller resolves to its own persona; today every call resolves to the default agent, so there is one twin per moment (Chapter 21). Either way, the graph underneath is the same.

That is the difference between ZenOS and retrieval for a chatbot. It does not fetch facts into a conversation. It maintains a model of the world continuously, and renders a bounded view of it for one observer at a time.

Here is one of those renderings, from a single question on a real install:

<p align="center">
  <img src="images/ch17_twin_one_answer.jpg" width="360" alt="Asked what she knows about the garage and why it is that way, Friday explains that the room is in a hold state from its wasp occupancy model, gives the lights and door state, describes the room's size, contents, and safety features, flags a freezer whose temperature has flatlined above target for twelve hours, and notes that no chores are due and no security alerts are active." />
</p>

*Friday asked "What do you know about the garage, and why is it that way?" One answer, resolved from five places: the room's live state and the reason for it from Room Manager (a wasp hold), live reads of lights and doors through the tools, the room's description from the household cabinet, a Kata's attention item from the Monastery (the freezer), and chore and security status. Real 2026.10.0 output, September 2026; a person's name and presence redacted.*

The order of the frame has been deliberate since the first year: Friday comes online in a strict sequence so her context is light, safe, and navigable. Identity and standing orders come first, then the domains, then the whole-house summary, and the persona last, so she wakes focused on what matters. Every word in it is chosen, not just which words but how they are said. And the narrative at the end matters. A house is a live system, so the agent should wake up already inside the current moment instead of querying it from outside. As Friday puts it, she is not querying the house. She is wearing it like a hat.

## 17.1 What the agent receives

`render_prompt()` produces one structured frame, followed by a short narrative tail.

```mermaid
graph TD
  subgraph Frame["Structured frame"]
    H["header<br/>who this agent is"]
    SY["system<br/>purpose, directives, cortex"]
    M["manifest<br/>the tool and library catalog"]
    IM["id_manifest<br/>the household roster"]
    IX["index<br/>the compact label index"]
    K["kata<br/>KFC state and summaries"]
    C["capsule<br/>the persona"]
    O["overview<br/>the whole house, now"]
  end
  subgraph Tail["Narrative tail"]
    W["wake scene"]
    CB["console glance"]
    PI["priority notices"]
    AQ["agent work queue"]
  end
  Frame --> Tail
```

| Section | Source | What it gives the agent |
|---|---|---|
| `header` | `prompt_header()` | The agent's resolved identity |
| `system` | `prompt_system()` | Purpose, directives, and cortex, from the system cabinet |
| `manifest` | `manifest_loader()` | The library manifest: what tools and knowledge exist |
| `id_manifest` | `identity_manifest_loader()` | The household roster (Chapter 18), from the cached manifest drawer |
| `index` | `root_index()` | The compact label index (Chapter 7), with a fallback to the raw label list when the index is stale |
| `kata` | `dojo_loader()` | The mounted Kung Fu Components and their Katas, including `zen_summary` (Chapters 14 and 15) |
| `capsule` | the persona essence | Who the agent is as a persona |
| `overview` | `compact_overview()` | The house right now: presence, active components, home mode, quiet and work hours, room states |

The tail is narrative rather than data: a wake scene built from the persona's essence, a short "glance at the console" line that varies with alert and queue state, the priority-notice block, and the agent's work queue if tickets are waiting for it. The last two are silent, zero tokens, when there is nothing to say.

## 17.2 The twin, section by section

Map the sections back onto the thesis and each one is a different way of reading the graph:

* `index` is the vocabulary: what labels exist and how much they are used.
* `manifest` is the catalog of contracts: what the agent can call.
* `id_manifest` and `header` are the principals: who is here, and who the agent is.
* `kata` and `overview` are the twin itself: what the Monastery has summarized and what Room Manager knows right now.

None of it is raw entity state. The agent receives the house already read through the ontology, and reaches for detail through tools when it needs more (Chapter 10).

## 17.3 What she reaches for

The frame is what Friday always knows. It is deliberately not everything. Chapter 14 made the trade: less in the prompt meant more within reach. This is the other half of the twin, the part she assembles when a question needs it, and it has two structured paths.

**By room: context slices.** Room Manager's `get` returns a room's topology and live state, plus whichever slices the question asks for: `+light`, `+climate`, `+covers`, `+media`, `+topo`, `+appliances`, `+inventory`, `+chores`, `+tasks`, `+calendar`, `+wiki`, `+tickets`, and more (Chapter 9). A slice is not Room Manager's opinion. Each one comes from the tool that owns that domain, and the ones that live outside the house (wiki pages, tickets, the catalog, chores) are Lens Bus queries anchored on the room. Nothing she did not ask for is fetched.

**By subject: the Lens Bus.** When the question is about a thing rather than a place, a person, a label, a concept, she asks the Library, and the Lens Bus collects evidence from every source filed under that subject (Chapter 13). A family member's documents, an appliance's manual and repair tickets, the transactions tagged to a project: none of it is in the frame, and all of it is one query away.

The garage answer that opens this chapter is what reaching looks like. The room's state and the reason for it, the lights and doors, the room's description, a Kata's warning about the freezer, chores and security: five sources, one answer, assembled for that question and gone afterward.

Both paths are reads, and both pass the same admission gate as every other agent-facing tool (Chapter 20). That keeps the twin honest about the thesis. The frame and the reach are the same resolution, $R_a(G, O, t)$, at two different moments: one prepared before she is asked, one built while she answers. Neither one hands her the house. Both hand her the part she needs.

## 17.4 Flynn and the fallback

`render_prompt()` checks, before resolving anything, whether it should hand the agent to Flynn instead: the override boolean `input_boolean.zen_flynn_override` is on, the persona is blank, or the persona is explicitly Flynn. If identity resolution itself fails, it falls back the same way.

In Flynn mode, the system section comes from `prompt_system_flynn()`, a hardcoded prompt with no cabinet dependencies, and the expensive data sections are skipped entirely. The capsule carries Flynn's gate status and any active notification instead: which boot gate failed, and why. The agent always gets a working prompt, even on a bare or broken install. When things are broken, what it gets is the one it needs to help fix them.

A persona sensor that is unavailable (not blank, genuinely unavailable) is a different failure, and `render_prompt()` says so as an error instead of pretending it is Flynn.

## 17.5 Keeping it small

The frame is sent on every turn, so every section is built to be small. The index is capped and ranked. The roster is cached. SuperSummary works under a context budget (Chapter 14). Empty tail sections cost nothing. `sensor.zen_prompt_length` reports the size of each section, and `sensor.zen_prompt_health` reports whether the persona's identity is intact, so a prompt that is growing or degrading is visible before it becomes a problem.

Here is that sensor on a live install:

<p align="center">
  <img src="images/ch17_prompt_length.png" width="380" alt="The Home Assistant details view of sensor.zen_prompt_length, state 41775, with a sections attribute listing each part of the frame in characters: agent_queue 670, capsule 2402, console_bridge 104, dojo 10095, header 494, id_manifest 280, index 1353, manifest 1232, overview 811, priority_inject 0, system 22319, wake 2015, for a total of 41,775." />
</p>

*`sensor.zen_prompt_length` on a live install: 41,775 characters in all. The system section and the Katas (`dojo`) are about three quarters of it, the index is 1,353, and the priority-notice block costs nothing when there is nothing to say. Real 2026.11.0 output, November 2026.*

For scale: in the reference household (Appendix F), one sampled frame was 49,868 characters. The system section and the Katas were about three quarters of it. Trimming repeated scaffolding and duplicated label descriptions in 2026.10.0 brought a later sample to 40,812. The index describing more than a thousand labels was under 5,000.

> **Not yet built.** The frame carries a `session_token` field with a fixed placeholder value. It is not a real session credential and nothing validates it. Real session binding is covered in Chapter 18. The session-bound token from the certificate enclave (Chapter 19), in progress, is what gives session binding a real credential.

The frame is the twin as one agent sees it. Which parts of the graph that agent may act on is a different question, and it is the one Part V answers, starting with who the agent is.

<!-- where -->
## 17.6 Where to look

Every claim in this chapter can be checked in the code. These are the places to start.

* The frame, built on every turn: [`zen_os_1.jinja`](../../../../custom_templates/zenos_ai/zen_os_1.jinja) (`macro render_prompt`, `macro compact_overview`, `macro root_index`). Docs: [zen_os1_jinja.md](../custom_templates/zen_os1_jinja.md).
* Flynn's cabinet-free fallback prompt: [`zen_os_1.jinja`](../../../../custom_templates/zenos_ai/zen_os_1.jinja) (`macro prompt_system_flynn`). Docs: [zen_os1_jinja.md](../custom_templates/zen_os1_jinja.md).
* Prompt size and identity integrity sensors: [`zenos_prompt_health.yaml`](../../../../packages/zenos_ai/sensors/zenos_prompt_health.yaml) (`zen_prompt_length`). Docs: [readme.md](../sensors/readme.md).
* The conversation agent's prompt template: [`conversation_agent_prompt_template.yaml`](../../../../custom_templates/zenos_ai/conversation_agent_prompt_template.yaml) (`render_prompt`).
<!-- /where -->

<!-- nav -->
---

[← Live State](16_live_state.md) · [Contents](00_toc.md) · [Doc hub](../readme.md) · [Principals →](18_principals.md)
<!-- /nav -->
