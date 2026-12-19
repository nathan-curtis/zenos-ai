# Zen DojoTools Act Emitter — v1.0.0

> **2026.12.0 (new, internal).** The one place a background act is gated and sent. Not exposed to MCP.

**File:** `packages/zenos_ai/dojotools/dojotools_act_emitter.yaml`
**Script:** `zen_sutra_act` (parallel, max 10)
**Shared checks:** `custom_templates/zenos_ai/zen_act.jinja` (the macros the Ninja's act check uses)

---

## What it is

A background act is a tool call the house makes on its own: a summary suggests it, or an approved decision picks it. The act rail used to live inside the Ninja Summarizer. The emitter is that rail as its own script, so a summary-suggested act and a decision-picked act pass the same gates and write the same events. The Ninja asks it to send a direct tool act (Ninja 5.12.0). A Ninja-to-Ninja chain act, and a tool on the old act whitelist, keep the Ninja's own send; that bridge retires in 2027.

## The layers

The first layer that fails stops the act, and a `zen_event` and a log line (`zenos.act`) name the component, the tool, the layer and the reason.

| Layer | Check |
|---|---|
| 0 | The dispatcher and the tool router are denied. A summary cannot escalate into the routing layer (logged as critical). |
| 1 | The master kill switch `input_boolean.zen_action_emission_enabled` is on. Operator only; off on a fresh install. |
| 2 | The target tool declares an emit cert whose stages allow `e`, the household's responsible agent holds it at stage `e` (approved on a phone), and the tool declares an act `{mode, args}` that the proposed arguments fit. |

A life-safety summary skips layer 2, as it does in the Ninja.

## Sources

The emitter is never trusted by its caller. It takes a component key and a tool and works out the rest itself.

| Source | Needs |
|---|---|
| `summary` | The Ninja's own act. The urgency gate stays in the Ninja. |
| `decision` | The component's published definition is enabled and its recorded approval matches the current revision, its `decision.act` declares this tool, and the pick is under 10 minutes old. Without `meta.act_live` it is a preview. |

## Events

| Event | Meaning |
|---|---|
| `action_emission_blocked` | A layer refused (`infra_escalation_attempt` for layer 0) |
| `action_emission_preview` | Every layer passed and nothing was sent. The event carries the pick, what would have been sent and any blocked reason |
| `action_emission_fired`, `action_emission_success` | The act was sent, and its return arrived |
| `action_emission_failed`, `action_emission_timeout` | The sent act failed, or its return didn't arrive. The first failure is logged and the act is not retried |

## Declaring an act

A tool that a background act may start declares the act next to its emit cert in its `tool_manifest`:

```yaml
certs_required:
  - cert: zenos.autovac.act
    st_ok: e              # the stage a background act needs
act:
  mode: clean
  args:
    rooms: {required: true, enum: [kitchen, hall]}   # may be read live
```

See [Autovac](../components/autovac.md#decisions) for the first tool that declares one, and the [Monastery chapter](../architecture/14_the_monastery.md) for how a summary reaches the rail.

---

## Discovering acts

[`zen_dojotools_manifest mode=act_directory`](zen_dojotools_manifest_readme.md#act_directory) lists every act the house can be asked to take, with live argument options, and [Inspect](zen_dojotools_inspect_readme.md) shows the ones that apply to what you inspect. Discovery is not authority: a listed act still has to pass the layers above when it is emitted.

## Cross-References

- [Oracle: decision-picked acts](zen_dojotools_oracle_readme.md#decision-picked-acts)
- [Scribe: declared act](zen_dojotools_scribe_readme.md#declared-act-v5220)
- [Summarizers: the Ninja's act path](zen_dojotools_summarizers_readme.md)
