# Workflow mode

Use the same relentless, frontier-round grilling discipline as `references/questioning.md`, aimed at specifying a recurring **workflow**. The only output is workflow specs (plus workspace notes).

## The loop lens

A **loop** is a recurring pattern in the user's life or work: a morning, a week, a repeated activity, a career. Seeing life as loops within loops reveals what is predictable enough to delegate. Use this lens to find loops worth specifying and propose ones the user has not noticed.

A **workflow** is the spec of one loop made real. Workflows live in `workflows/*.md` and are the source of truth; create, edit, and delete them as grilling resolves things.

## Vocabulary

Reach for these terms only when the workflow calls for them; mandate nothing structural. A workflow needs no AI, no checkpoint, and no schedule unless the grilling shows it does.

- **Trigger**: what fires each run — an **event** (new email, new issue) or a **schedule** (every morning). Event triggers are usually more efficient.
- **Checkpoint**: a human-in-the-loop point where the user verifies or decides. Some workflows have none and run autonomously; some use no AI at all.
- **Push right**: defer the checkpoint as far as it will go. Do maximal work before involving the human so they are asked once, late, with everything prepared.
- **Brief**: what a checkpoint presents — a tight, decision-ready summary (what was produced, why, and a link to the asset), never the raw output. The user reads a brief, not a draft. Speed of review is imperative.

## The workspace

- `workflows/*.md`: one spec per workflow. Include trigger, inputs, steps, outputs, checkpoints/briefs, failure cases, and done criteria as the grilling settles them.
- `NOTES.md`: raw notes on the user's world, tools, channels they process, and their own terminology. When it is empty or thin, interview them about their world before specifying anything. Sharpen fuzzy terms into canonical ones and record them there.

## Definition of done

A workflow spec is done when an implementer agent could build it without asking a single question. Grill until then; nothing is done while a question remains.
