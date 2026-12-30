# Zen DojoTools Oracle — v1.2.0

> **2027.1.0 (1.2.0):** `decide` and `ask` answer with a `run_id`. `mode=decision run_id=<id>` returns that run's receipt; the last 20 are kept. MCP clients need a reconnect to see the field.

> **2026.12.0 (0.18.0 to 1.0.1):** the decision service is feature complete for 2026.12. [Compose](#compose) short-circuits, a decision can take earlier decisions as [context](#decisions-as-context), a component you author can carry a [plan](#plan-templates) instead of questions and run it unattended, plans share one [hourly call budget](#the-call-budget), a choice can take its options from its host ([host options](#host-options)), and `mode=ports` lists what each template takes and gives ([ports](#ports)). The `zenos.oracle` counter line ends with `usage_basis`: `estimated` (the evaluator model answered and the token count is an estimate), `unknown` (the evaluator call was dispatched but gave no usable answer, so `tokens=0` is a placeholder, not a measurement) or `not_attempted` (no call was made: a switch, cert or config refusal before dispatch, or a deterministic or cached answer).

> **2026.12.0 (0.17.2):** `mode=help` lists `compose` with its grammar, the check-versus-execute split, the level 3 gate and the limits.

> **2026.12.0 (0.11.0 to 0.17.1):** a component you author with Scribe can carry a decision and becomes a host ([authored hosts](#authored-hosts)). `mode=compose` checks, costs and, at level 3, runs a plan of decisions in Index's own grammar ([compose](#compose)). A decision can hand its pick to the [act emitter](zen_dojotools_act_emitter_readme.md) ([decision-picked acts](#decision-picked-acts)): a preview unless you turn live acts on. The lens also answers to the tool that owns a component.

> **2026.12.0 (0.5.1 to 0.10.0):** certs and settings are read again right before the model call (`config_changed`). `mode=scheduled` is `decide` for unattended runs. A template can give several questions their own outcomes, and can let Oracle reuse an answer while the evidence is unchanged. Every call writes one log line. With decision mode on, a label lookup lists the questions you can ask.

> **2026.12.0 (0.5.0):** stricter contracts. A badly formed setting, question, policy or scope is refused before the host binds (`invalid_config`, `invalid_template`). What the host echoes back must be what was asked (`bind_mismatch`). Answers must match the declared questions exactly, with probabilities in range. A pinned evaluator is used or nothing is. Results say how the evaluator was chosen (`selection_basis`: `pinned` or `ha_preferred`).

> **2026.12.0 (0.1.0 to 0.4.0), prototype, off by default:** Oracle is the decision service (KF6.5). It asks a small, typed question through Home Assistant's `ai_task.evaluate` and returns a typed answer. It judges and never acts. Nothing turns it on but the operator's switch, and with the switch on, an agent can ask it and the Scheduler asks it before some background summaries ([the summary gate](#the-summary-gate)). Eight components are hosts, with 35 templates ([the hosts](#the-hosts)), and any component you author with a decision is one too. 0.3.0: a template names its own outcomes, and a `choice` question can be the outcome. 0.4.0: `subject=` for templates about one item, and `observed`, the raw state a judgment is about.

**File:** `packages/zenos_ai/dojotools/dojotools_oracle.yaml`
**Script:** `zen_dojotools_oracle` (parallel, max 10)
**Switch:** `input_boolean.zen_decision_enabled` (operator only, off on a new install)
**Needs:** Home Assistant 2026.11 or later, and an `ai_task` entity that supports evaluation (`AITaskEntityFeature.EVALUATE`).

---

## Overview

A background summary is expensive: the Ninja runs the component's seed and then a full model call, every time a trigger fires, whether anything changed or not. KF6.5 adds a cheaper step that can come first: a bounded question, *does this change matter enough to summarize?* Oracle is where that question is asked.

- **The host** (a component's tool, for example Room Manager) owns the question. It declares its decision templates: the questions, the policy thresholds and what a full summary would refresh. It also binds its own evidence.
- **Oracle** checks the gates, checks the size, calls `ai_task.evaluate` once, validates every answer and applies the host's policy. It returns a typed decision.
- **The consumer** (an agent, or the Scheduler) decides what to do with it. A decision never authorizes an action, and Oracle never requests or forces a summary itself. The one exception is a pick handed to the act emitter, which has its own gates and previews by default ([decision-picked acts](#decision-picked-acts)).

Evaluation is cheap. On the reference install one question over about 500 to 700 tokens of evidence took about 0.7 s. Most of a decision's time is the host's own seed, which a full summary would run anyway.

Evaluation and inference are separate branches. Oracle depends on none of the summarizer switches or certs, and holding a decision cert grants no inference.

---

## Gates

Every gate must pass, or nothing is sent to a model. A missing setting takes its default; a present but malformed one is refused. The switch is read again just before the evaluation is sent.

| Gate | What it checks | Who controls it |
|---|---|---|
| Decision switch | `input_boolean.zen_decision_enabled` is on | The operator only (below) |
| `zenos.decision.use` | The agent may use decisions: level 1 for `decide` and `scheduled`, level 2 for `ask`, level 3 for running a `compose` plan | Cert grant |
| `zenos.decision.component.<host>` | The agent may use this host's templates (`decide` and `scheduled`) | Cert grant |
| Readiness | An evaluation-capable `ai_task` entity is available | Install configuration |
| The host's seed cert | The agent may read the evidence (`decide` and `scheduled`; the host checks it when it binds) | Cert grant |
| Scheduler stage | `scheduled` only: those certs are granted to the household's responsible agent at stage `c`, and an evaluator is pinned | Cert grant, `zen_decision_config` |

**Health reports it.** Zen Flynn Health carries `decision_mode`: `on`, `disabled` (the normal default, never a degradation) or `not_installed`.

**The switch is the operator's.** It is defined in YAML like the summarizer kill switches, carries `zen_never_expose` (Flynn applies it, so Ectoplasm refuses to expose it), and no agent tool writes it. It keeps its setting across restarts. Turning it off stops decisions at once and changes no schedule. Configuring an evaluator, granting a cert or a host publishing templates never turns decisions on.

**Certs sit on one tree,** `zenos.decision`, beside the inference tree, `zenos.inference`. Prefix inheritance applies (see [dotted certification names](../getting_started/security_certification_manual.md)): granting `zenos.decision` covers use and every host's templates, while `zenos.decision.use` plus one `zenos.decision.component.<key>` covers a single host. The checks are independent: holding use grants no host's templates, and a host cert grants no use. A host must declare its cert as `zenos.decision.component.<its own key>`; Oracle refuses any other name.

---

## Modes

| Mode | What it does |
|---|---|
| `help` (default) | The reference, with the question structure and examples. A bare call never acts. |
| `tool_manifest` | Identity, the `zenos.decision.use` cert, and the inference declaration (`ai_task_type: evaluate`). |
| `templates` | Every host's decision templates (`host=` filters). Zero inference, schedules nothing. |
| `decide` | `host=<key> decision_template=<id> [area=<area>] [subject=<item>]`: one judgment over the host's evidence. |
| `scheduled` | `decide` for an unattended run: same fields and outcomes, with the [scheduler-stage gates](#gates). The host must support it. |
| `compose` | `plan={...}`: check and cost a plan of decisions and Index selectors, with no model call. `execute=true` runs it (decision switch and `zenos.decision.use` level 3). See [compose](#compose). |
| `ports` | (1.0.0) The typed ports of every decision template, with findings and compatible producers. A listing only. See [Ports](#ports). |
| `by_anchor` | Lens provider: for the given labels or tools, the questions every registered component offers and how to ask each. A listing only: no cert, no model call. `not_configured` while decision mode is off. |
| `register`, `unregister` | Add or remove Oracle in the lens registry. With decision mode on, boot registers it by itself. |
| `ask` | `questions={...} evidence={...} [task_name=...]`: the agent's own questions over evidence it supplies. Advisory only. |

### `decide`

1. **Switch and use cert** (`zenos.decision.use` level 1).
2. **Host and template.** The host is found through its Dojo drawer, and its templates through its `kfc_manifest` (`component.decision`). Unknown host: `host_not_found`. Unknown template: `unknown_template`. A template whose `policy.question` isn't one of its own `noul` or `choice` questions is `invalid_template`, refused before the host binds.
3. **Subject.** A template about one item (a ticket, a task) lists `subject` in `fields.required`: without `subject=` it is `needs_input`. A template that takes no subject refuses one with `unsupported_scope`. Both are checked before the host binds.
4. **Host cert** (`zenos.decision.component.<host>`, at the level the host declares).
5. **Bind.** Oracle calls the host with `mode=decision_bind decision_template=<id> area=<area> subject=<item>`. The host checks the template, the scope and its seed cert, runs its seed, and returns the evidence with an `evidence_revision` and `as_of`. An area the host doesn't know is `unsupported_scope`: a decision is never widened to the whole house.
6. **Deterministic first.** If the host can settle the case without a model (Room Manager: there is no prior summary to compare with), the answer is `basis: deterministic` and nothing is sent.
7. **Size.** The questions and evidence together are estimated at characters ÷ 4. Over `max_evaluation_tokens`, nothing is sent: `evaluation_context_overflow`, with the estimate, the cap and the three largest evidence keys. It never truncates.
8. **Evaluate once.** `ai_task.evaluate` with the template's questions and the bound evidence as `state`.
9. **Validate.** Every declared question must be answered with the right type: a `noul` between 0 and 1, a `choice` from the allowed options, a numeric `score`. Anything missing or malformed is `evaluator_error`, never a keep.
10. **Policy.** The template's policy reads one question and names the outcomes:
   - **A `noul` question:** at or above `yes_at` the outcome is `yes_outcome`; below `no_below` it is `no_outcome`; in between, or with no usable answer, it is `insufficient_evidence`, never a confident no. The defaults are `refresh` and `keep` at 0.6 and 0.35, and the older `refresh_at` / `keep_below` names still work.
   - **A `choice` question:** the chosen option is the outcome when its probability is at least `min_probability` (default 0.5); otherwise `insufficient_evidence`.

```yaml
decision:
  host: room_manager
  template: resummary_warranted
  template_version: 1
  outcome: refresh              # one of the template's outcomes, or insufficient_evidence
  basis: evaluated              # deterministic | cached | evaluated
  full_summary_required: true   # only on refresh, for a template with a summary_target
  evidence_revision: "..."
  as_of: "..."
  answers: {material_change: {noul: 0.82}}
  policy: {question: material_change, yes_outcome: refresh, no_outcome: keep, yes_at: 0.6, no_below: 0.35}
  subject: ""                   # the item, for a per-item template
  observed: null                # the raw state the judgment is about, when the host returns it
  tokens_est: 640
```

### Several answers, and saved answers

A template may give further questions their own outcomes (`question_policies`). One evaluation then answers several things: `decision.results` carries an outcome per question, and `decision.outcome` is still the main one. `only_when` limits a question to certain main outcomes; under any other it reads `not_applicable`.

A template may also allow reuse (`reuse: true`). While the evidence, template, tuning and evaluator are unchanged, Oracle answers from its saved answers: `basis: cached` with `answered_at`, and no model call. Every gate and the host's bind still run first. The template sets how long an answer lasts (`reuse_minutes`, 15 by default; Room Manager's room templates use 3).

`observed` is carried beside the judgment, unchanged: Room Manager's room templates return the room's own state there, so the agent can see what was judged and never has to take the judgment's word for it.

`full_summary_required` is set only on a completed `refresh` of a template that names a `summary_target`. A refusal or failure is its own answer and never reads as false.

### `ask`

The agent writes its own questions over evidence it supplies. It needs `zenos.decision.use` **level 2**, plus the switch and readiness; no host is involved.

- `questions`: 1 to 5, as `{question_id: {type, instructions, criteria}}`.
  - `noul`: `{type: noul, instructions}`. The answer is `noul`, the probability of yes.
  - `choice`: `{type: choice, instructions, criteria: {option: description, ...}}`, 2 or more options. The answer is `choice` plus `probabilities`.
  - `score`: `{type: score, instructions, criteria: [lowest, ..., highest]}`, 2 or more levels. The answer is `score` plus `probabilities`.
- `evidence`: an object with only the facts needed. It is all the model sees, and it counts against the size cap.

The structure is checked before anything is sent; a bad one is `invalid_questions` with a list of `problems`. The answer is advisory: the raw `answers`, never keep or refresh. It requests nothing, acts on nothing, and never overrides a deterministic or life-safety rule.

```yaml
mode: ask
task_name: laundry_urgency
questions:
  urgency:
    type: choice
    instructions: How soon should someone move the laundry?
    criteria:
      now: it will sour or wrinkle badly soon
      today: it can wait a few hours
      whenever: no harm in leaving it
evidence: {washer: done, minutes_since_done: 95, load: towels, outdoor_temp_f: 88}
```

`mode=help` carries a `noul`, a `choice` and a `score` example.

---

## Outcomes

| Outcome | Meaning |
|---|---|
| the template's outcomes (`keep` / `refresh`, `attention` / `nominal`, ...), `insufficient_evidence` | A completed `decide`; `mode=templates` lists each template's outcomes |
| answers, `advisory: true` | A completed `ask` |
| `decision_disabled` | The switch is off |
| `denied` | A cert gate failed; `gate` names which |
| `host_not_found`, `unknown_template` | No such host, or no such template (or a template with no questions) |
| `invalid_template` | The template's questions, policy or scope are badly formed; nothing was bound or sent |
| `invalid_config` | A `zen_decision_config` setting is present but malformed |
| `bind_failed`, `bind_mismatch` | The host couldn't bind, or what it echoed isn't what was asked (a scope never widens) |
| `needs_input`, `unsupported_scope` | A required `subject=` is missing, or one was given to a template that takes none (both before the bind); or the host refused the binding (an area it doesn't know, a closed ticket) |
| `invalid_questions` | An `ask` with a bad structure; nothing was sent |
| `config_changed` | The decision settings changed while the call ran; nothing was sent |
| `parked`, `not_approved`, `reapproval_needed` | An authored host that isn't enabled, was never approved, or was approved for an older definition or another agent. See [authored hosts](#authored-hosts) |
| `unsupported_stage` | The host doesn't support `scheduled` |
| `evaluation_context_overflow` | Over `max_evaluation_tokens`; nothing was sent |
| `evaluator_unavailable` | `reason: pinned_unavailable` (the pinned evaluator is missing, unavailable or can't evaluate) `selection_unresolved` (nothing is pinned and Home Assistant's default can't answer) or `pin_required` (`scheduled` with nothing pinned) |
| `evaluator_error` | No answers (a provider error or refusal), or answers that failed validation |

Every answer comes in the standard DojoTool envelope.

---

## Authored hosts

A component you author with [Scribe](zen_dojotools_scribe_readme.md#decision-v5170) can carry a decision. Oracle treats it as a host:

- `mode=templates` lists it (marked authored, with whether it is enabled), and `decide` binds the component's own seed as the evidence. An unattended run needs its read cert at stage `c`.
- **Parked until enabled.** A published component with a decision is saved off. Asking it answers `parked`.
- **Approval is part of enabling.** Enabling records the agent and a revision of the decision and the seed. A decision whose revision changed, or an unattended run by another agent, answers `reapproval_needed`; one never approved answers `not_approved`. Editing the decision turns the component off and revokes its cert.
- **One cert per host.** With decision mode on, the tool manifest declares `zenos.decision.component.<key>` for each authored host, so it can be requested and granted. The Scheduler's [decision gate](zen_dojotools_scheduler_readme.md#the-decision-gate) asks an authored component before its summary, because it is saved scheduled by default.

---

## Compose

`mode=compose` takes a plan in [Index](zen_dojotools_index_readme.md)'s own grammar and checks it with no model call: a composite is `{operator: AND|OR|XOR|NOT, index_1, index_2}` (`NOT` is `index_1` without whatever is in `index_2`), an Index leaf is `{label | domain | entity_ids | filter_json}`, and a decision leaf is `{decision: {host, template, area, subject}, expect: [outcomes], scope: <any node>, limit: n}`: the items of its scope whose outcome matches.

- **Limits:** depth 3, 8 model calls, 15 nodes, 60 seconds. A request may lower them with `limits`, never raise them.
- **The check** refuses unknown hosts, templates, areas, subjects and outcomes, and reports the worst-case calls and seconds.
- **`execute=true`** runs the checked plan. It needs decision mode on and `zenos.decision.use` at level 3. Index selectors read entities and ask no model. Each decision runs one `decide` per item, up to its limit, so every host and seed cert still applies. Set and flag algebra keeps unknown apart from no: an item the plan couldn't judge is never counted as a no, and an entity with no area is never asked by area (`reason: no_area`). A house-wide decision can gate a set with `AND` or be removed with `NOT`. No new model call starts after 50 seconds, and the answer carries receipts and usage.
- **Short circuit (0.18.0).** Between an operator's two sides the run checks the first. An `AND` whose first side is a definite no, an `OR` whose first side is a definite yes, or a `NOT` whose first side is a definite no skips the second side: no decision, no model call, no Index read. An unknown never settles anything, and `XOR` and set `OR` never skip. Put the cheap or decisive side first. Skipped nodes show in the receipts, and `usage` says how many short circuits happened and the most calls they avoided. The check still costs the worst case.
- **Not built:** conditionals.

### Decisions as context

(0.19.0) `decide` takes an optional `upstream`: the typed results of earlier decisions, handed to a parent as labelled context beside its own live evidence. Only a template that opts in with `consumes: [decision_results]` accepts it, and no stock template does, so nothing changes for them; any other is refused `upstream_not_accepted` before a bind or a model call. Items are reduced to a few short typed fields (never free text), at most 5, and reach the model marked as advisory inferences, not observed facts. Upstream is part of the saved-answer fingerprint and counts toward the size cap, and a deterministic answer ignores it. In a plan, a decision leaf may nest `inputs: [1 to 3 nodes]`, run first, whose results become the parent's upstream. Inputs count toward the depth, node and call limits.

### The call budget

(1.0.0) Every `compose execute=true`, interactive, stored or scheduled, draws on one house-wide budget: `zen_decision_config.compose_calls_per_hour` (default 60, `0` is no cap), counted over a rolling hour. A plan reserves its checked worst case before it starts and is refused `budget_exhausted` (with the numbers and when the hour turns over) if the hour can't take it. When it finishes, the reservation is settled to the calls it really made, so short circuits give calls back. It is an estimate of model calls, not provider cost, and best effort across runs in parallel. The one thing compose writes is that counter, in the scratch cabinet; nothing of the household's.

### Plan templates

(1.0.0) A component you author with [Scribe](zen_dojotools_scribe_readme.md#plan-templates-v5230) can carry a decision template that holds a `plan` (a compose plan) and a `policy {yes_outcome, no_outcome}` instead of questions. `decide` or `scheduled` on it runs the **stored, approved** plan; whatever plan the caller sends is ignored. The component must be authored, enabled and approved at its current revision, and a scheduled run must be by the same responsible agent that approved it.

- **Unattended runs** use the responsible agent's grants at the scheduler stage (`zenos.decision.use` level 3, the component's own decision cert, and each inner host's cert), the pinned evaluator only (no fallback), the same limits (depth 3, 8 model calls, 30 seconds a call, 60 seconds, no retries), and every inner decision as `scheduled`.
- **The result** maps to the template's outcomes: a flag true is `yes_outcome`, false is `no_outcome`, unknown is `insufficient_evidence`; a set with members is yes, an empty and fully known set is no, anything else is `insufficient_evidence`.
- **Then the usual handoff.** The outcome goes through the same [decision-picked act](#decision-picked-acts) path as any decision (kill switch, emit cert, approval, `act_live`; a preview unless scheduled with `act_live`). Oracle itself writes and acts on nothing.

### Host options

(1.0.0) A choice template may take its options from its host when it is asked: `options: {from: host, none_outcome: <outcome>, max: 2..12}`, with no criteria on the question. The host's bind returns the options as `{id: description}`; ids are lower-case slugs, descriptions at most 120 characters. No options answers `none_outcome` and one option answers that option, both without a model (`basis: deterministic`). Two or more are the choices of one model call, and the answer is the chosen id, or `insufficient_evidence` below the template's `min_probability`. The options are part of the saved-answer fingerprint, and a host can't invent an outcome: only its own ids, or `none_outcome`, can come back. No stock template uses this yet.

### Ports

`mode=ports` (1.0.0) is the directory of every decision template with its typed ports. No cert beyond the usual visibility, no model call, and it grants nothing: listing a port gives no use, seed, compose, standing or act authority.

- **A port** is `type`, `type@version` or `{type, version}`. Every template implicitly produces `decision_results@1`; declared `returns` add to that. `consumes` is what it accepts.
- **Findings:** `missing_binding`, `unsupported_version`, `reserved_type`, `duplicate_declaration`, `invalid_port`.
- **For a consumer** (`host` and `decision_template`), it lists the compatible producers for each port. `decision_results` is an open port: any decision result will do, so the planner chooses by meaning and nothing is guessed. An explicit type resolves only when exactly one producer matches; an ambiguous one lists them and never picks. A skeleton plan comes back only when every port resolves.

---

## Decision-picked acts

An authored decision may declare an `act`: a tool, its arguments and, for a choice, the argument the pick fills. Oracle hands the pick to the [act emitter](zen_dojotools_act_emitter_readme.md) and adds an `act` block to the answer (`status`, `tool`, `pick`, `layer`, `reason`, `would_send_args`, `sent`). A refusal never changes the decision.

- A go/no-go template acts on its yes outcome with the declared arguments. A choice template acts on the option chosen.
- **`decide` always previews.** Only a `scheduled` run, on a component with live acts turned on, can send.
- The emitter does the rest: kill switch, the tool's own emit cert at stage `e`, the declared act and arguments, the approval and a pick under 10 minutes old. See [the act emitter](zen_dojotools_act_emitter_readme.md).

---

## The summary gate

With decision mode on, a component that supports scheduled decisions, and has a template naming it as `summary_target`, is asked before a background summary. Only a `keep` skips the run. A stale summary and a targeted or forced request run without asking, and a refusal or error runs the summary. A room changing state also asks, and only `refresh` runs it. See [Scheduler](zen_dojotools_scheduler_readme.md#the-decision-gate). With decision mode off, the pipeline behaves as before.

---

## The log

Each `decide`, `scheduled` or `ask` call writes one info line to logger `zenos.oracle`: how it was answered (`rules`, `cached`, `model` or `refused:<outcome>`), mode, host, template, area, milliseconds and estimated tokens sent. The Scheduler's gate logs on `zenos.abbot`.

---

## Configuration

An optional `zen_decision_config` drawer in the household cabinet:

| Key | Default | Purpose |
|---|---|---|
| `max_evaluation_tokens` | `6000` | The size cap, estimated as characters ÷ 4, over questions and evidence |
| `evaluate_entity_id` | (none) | Pin the evaluation entity: that one or nothing. Without it, Home Assistant's default evaluation entity is used |
| `thresholds` | (none) | Per-template tuning, keyed `<host>.<template>`: `yes_at`, `no_below` or `min_probability` (`refresh_at` / `keep_below` still read), for example `{"room_manager.resummary_warranted": {"yes_at": 0.7, "no_below": 0.3}}`. A template's own policy is the default |
| `compose_calls_per_hour` | `60` | The shared [call budget](#the-call-budget) for `compose execute=true` over a rolling hour; `0` is no cap |
| `cache_max_entries` | `100` | Saved answers kept (0 to 500; 0 turns reuse off) |
| `cache_ttl_minutes` | (none) | When set, caps how long any saved answer lasts (0 to 10080; 0 turns reuse off) |

**Choosing the evaluator by label.** Create the label `zen_decision_evaluator` and put it on one `ai_task` entity. From the next call that entity is the pin, for interactive and scheduled decisions, and `evaluate_entity_id` is ignored. To switch, move the label. While the label exists, none, two, or an entity that cannot evaluate refuses the call; nothing falls back to another engine. To go back to the drawer pin or Home Assistant's default, delete the label. A provider that rejects the request shows as `evaluator_error` on the call.

The entity pin is temporary. It moves to the mechanism inference uses for engine selection once that is updated.

---

## Writing a host

A host is any component tool whose `kfc_manifest` component carries a `decision` block. The host always defines its templates; a caller only picks a template and an area.

```yaml
decision:
  requires: {cert: zenos.decision.component.room_manager, level: 1}
  templates:
    - id: resummary_warranted
      version: 1
      purpose: Does the house's room picture differ enough from the last room summary that a fresh one is warranted?
      scope: [house, area]
      fields: {required: [], optional: [area]}
      summary_target: room_manager
      outcomes: [keep, refresh, insufficient_evidence]
      questions:
        material_change: {type: noul, instructions: "..."}
      policy: {question: material_change, yes_outcome: refresh, no_outcome: keep, yes_at: 0.6, no_below: 0.35}
```

Never write bare `yes:` or `no:` keys in a template: YAML reads them as booleans. That's why the policy keys are `yes_outcome`, `no_outcome`, `yes_at` and `no_below`.

A template without a `summary_target` (Weather's `hazard_relevance`, for example) is a judgment only: its outcome never sets `full_summary_required`.

The host also:
- answers `mode=decision` with its templates (zero inference), and advertises `decision: true` in its `tool_manifest`, with the component cert in `certs_required`;
- answers `mode=decision_bind` for Oracle: it checks the template, the scope and its seed cert, and returns `status: ok` with `evidence`, `evidence_revision` and `as_of`, or `deterministic: keep|refresh` with a `reason` when no model is needed. A refusal returns `status: error` with an `outcome` and `message`.

What `decision_bind` must honor:
- **Its inputs.** Oracle always passes `decision_template`, `area`, `subject` and `caller_token`. `area` and `subject` may be empty strings: an empty `area` means the whole house, so treat it as house scope and never fail on it. A host that takes no area says `unsupported_scope` when one is given.
- **`observed` (optional).** Return the raw state the judgment is about, and Oracle carries it beside the decision, unchanged.
- **The caller's identity.** The bind runs as the asking agent, so the host's seed-cert check is against that agent, not the host.
- **Read only, no inference.** The bind changes nothing and calls no model. It returns only the evidence the template needs, because that evidence counts against `max_evaluation_tokens` (Room Manager's is about 540 to 740 tokens).
- **A stable `evidence_revision`.** The host defines it, and the same evidence must give the same revision. A saved answer is matched on it, so a template that allows reuse must cover everything the model sees. Room Manager fingerprints exactly the evidence it sends.

**The policy reads one question,** named by `policy.question`: a `noul` (with named yes and no outcomes) or a `choice` (each option an outcome; Weather's `outdoor_window`, Taskmaster's `interrupt_now` and Room Manager's `room_occupancy` use one). A template may declare other questions, including `score`: they are validated and returned in `answers`, but they don't drive the outcome.

A host must not call Oracle from inside itself: Oracle calls back into the host to bind, and a queued host would wait on itself. That is why Room Manager's `mode=decision` only lists templates.

A tool's decisions are found by `host=` whether or not its summary component is mounted, and Index lists them beside the tool.

### The hosts

Every host's rules come first: a case the rules can settle (no prior summary, no hazard, a reading out of range, a severe hazard) is answered without a model, and a life-safety or severe case is never judged away.

| Host (`host=`) | Tool | Templates | Docs |
|---|---|---|---|
| `room_manager` | Room Manager 5.31.0 | `resummary_warranted`, `room_occupancy`, `room_status`, `hold_review`, `disturbance`, `guest_ready`, `event_disposition` | [Decisions](../components/room_manager.md#decisions-kf65) |
| `weather` | Weather 1.4.0 | `forecast_changed`, `hazard_relevance`, `forecast_recheck`, `outdoor_window` (choice), `outdoor_task_reschedule` | [Decisions](zen_dojotools_weather_readme.md#decisions-kf65) |
| `spamaster` | SpaMaster 5.11.1 | `summary_refresh`, `chemistry_attention`, `maintenance_advance`, `sensor_trust`, `soak_ready` | [Decisions](../components/spamaster.md#decisions-kf65) |
| `servicedesk` | Service Desk 0.10.0 (Zammad) | `triage_needed`, `stalled_resurface`, `ready_to_close`, `human_decision`, `duplicate_check` | [Decisions](../plugins/zammad.md#decisions-kf65) |
| `taskmaster` | Taskmaster 1.2.1 | `overdue_relevance`, `interrupt_now` (choice), `task_grouping`, `reminder_moment`, `schedule_conflict` | [Decisions](../kung_fu/taskmaster.md#decisions-kf65) |
| `autovac` | Autovac 5.27.0 | `autovac_summary_refresh`, `room_candidate`, `route_disruption`, `window_fit` | [Decisions](../components/autovac.md#decisions) |
| `climate` | Climate 2.6.0 | `comfort_attention` | [Decisions](zen_dojotools_climate_readme.md#decisions-kf65) |
| `camera_manager` | Camera 5.8.0 | `cache_refresh_review`, `cached_scene_attention` | [Decisions](zen_dojotools_camera_readme.md#decisions-kf65) |
| `security_manager` | Security Manager 5.38.0 | `coverage_review`, `activity_digest_priority`, `summary_refresh` | [Decisions](../components/security_manager.md#decisions-kf65) |
| `print_shop` | Print Shop 1.4.0 | `job_attention`, `visual_refresh_review`, `filament_reconciliation_review` | [Decisions](zen_dojotools_print_readme.md#decisions-kf65) |
| `zen_system` | SystemTools 5.17.0 | `health_change_review`, `repair_review_priority` | [Decisions](../components/systemtools.md#decisions-kf65) |
| `water`, `electrical` | Plant 5.17.0 | `water_summary_refresh`, `water_attention`, `electrical_summary_refresh`, `load_attention` | [Decisions](../components/plant_manager.md#decisions-kf65) |

---

## Known limits

- **No component is labelled `zen_kfc_provider`.** `ports` and `templates` say so instead of listing nothing, and name the fix: run `zen_dojotools_manifest mode=bootstrap_kfc`. A reset or new install does this on its own now, so you only see it if the label was removed by hand.

- **A provider's error text stays in Home Assistant's log.** A script can't capture an action's exception, so a provider failure (a wrong model name, for example) answers `evaluator_error` with "no answers", and the reason is only in the log.
- **A host's seed sets the time.** A bind runs the host's own gathering first; the evaluation itself usually takes under a second.
- **New fields reach MCP clients only after a restart, then a client reconnect.** That applies to `ask`'s fields after an upgrade.

---

## Cross-References

- [KF6 and the Ninja](zen_dojotools_summarizers_readme.md): the summary pipeline a decision would sit in front of.
- [Scheduler: requesting a run](zen_dojotools_scheduler_readme.md#requesting-a-run): how a refresh is requested (never forced).
- [Security certification manual](../getting_started/security_certification_manual.md): granting certs, levels, prefix inheritance.
