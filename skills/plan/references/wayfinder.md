# Wayfinder mode

For work larger than one agent session can hold, wrapped in fog: the route from here to the **destination** is not visible yet. Wayfinding charts that route as a shared map and works its **decision tickets** one at a time; it is planning, not charging at the destination.

## Destination and map

- Name the destination first (with `clarify` + domain modeling): the spec, decision, or change this effort is finding its way to. It fixes scope and shapes every ticket.
- The map is an index, not a store. A decision lives in exactly one place — its ticket — and the map only gists it and links to it.
- Refer to maps and tickets by name in everything the user reads, never bare ids or slugs.
- Tracker vs local: if the repo uses an issue tracker, use a map issue labelled `wayfinder:map` with child decision tickets labelled `wayfinder:<type>` and native blocking. Those are the only labels a map and its tickets carry — never a triage label like `ready-for-agent`; wayfinder tickets are decisions, not implementation work. Otherwise keep a local map at `docs/wayfinder/<slug>.md` and one ticket file per decision under `docs/wayfinder/<slug>/<NN>-<slug>.md`, numbering blockers first.

Local map sections:

```markdown
## Destination
<what reaching the end looks like; one or two lines>

## Notes
<domain; skills every session should consult; standing preferences>

## Decisions so far
- [<closed ticket title>](link): one-line gist of the answer

## Not yet specified
<in-scope fog that cannot be phrased sharply yet>

## Out of scope
<work ruled beyond the destination; never graduates>

## Tickets
<list of live ticket links/titles>
```

Each ticket body is the question, sized to one agent session. Answer it in a resolution note/comment, close it, and add a context pointer under **Decisions so far**.

## Ticket types

Every ticket is a decision question, HITL (worked with a human who speaks for themselves) or AFK (agent alone). A HITL ticket only resolves through that live exchange; the agent never answers the human's side of it. One of:

- **research** (AFK): reading docs, APIs, or local knowledge to surface a fact a decision waits on. Resolve with direct investigation or `understand`; find facts with fresh-context subagents where useful. Record findings with a context pointer (a linked note or attachment on the ticket; locally, a linked file). Research is evidence for the decision, never a deliverable of its own.
- **grilling** (HITL): a decision conversation. Use `clarify` (with domain modeling) — the default type.
- **task** (HITL or AFK): manual work that must happen before a decision can be made (sign up for a service, provision access, move data so its shape can be seen). It earns its place by unblocking a decision, not by delivering the destination. The agent drives it alone where it can; otherwise hand the human a precise checklist. Record what was done and any resulting facts later tickets depend on.
- **prototype** (HITL): a rough exploration when "how should it look / behave" is the key question; link the artifact, then decide.

## Fog of war vs out of scope

- **Ticket** when the question is already sharp, even if it is blocked and cannot be acted on yet.
- **Not yet specified** when you can tell something is coming but cannot phrase it precisely yet. Do not pre-slice fog into ticket-sized pieces; it may graduate into several tickets or none.
- **Out of scope** is work ruled beyond the destination. It is not fog and never graduates; close any ticket later found past the destination and leave one line in Out of scope (not under Decisions so far — a scope boundary is not a step on the route).

## Working the map

**Chart the map** (user gives a loose idea):

1. Name the destination (with `clarify` + domain modeling).
2. Map the frontier breadth-first: fan out over the whole space, surfacing open decisions and first takeable steps. If no fog surfaces (the route is already clear, small enough for one session), stop and ask how to proceed.
3. Create the map with Destination and Notes, empty Decisions so far, and the fog sketched under Not yet specified.
4. Create the tickets you can specify now, then wire blocking edges in a second pass. Everything not yet sharp stays in the fog.
5. Resolve research tickets in parallel where possible. Charting is one session's work; it resolves nothing else.

**Work through the map** (user gives a map or ticket):

1. Load the map (not every ticket body).
2. Pick a ticket: the one the user named, else the first frontier ticket. The frontier is the open, unblocked, unclaimed tickets. Claim it before any work (on a tracker, assign it to yourself; an open unassigned ticket is unclaimed). If the frontier is empty but Not yet specified is not, ask how to turn the remaining fog into tickets; the map is not done while fog remains.
3. Resolve it according to its type; read the type label, not just the body. Zoom related/closed tickets on demand and consult the skills named in Notes. Default to `clarify` + domain modeling.
4. Record the resolution, close the ticket, add the index line under Decisions so far.
5. Create newly surfaced tickets (create, then wire edges); graduate any fog the answer made specifiable from Not yet specified. If the answer invalidates or re-scopes other tickets, update, close, or move them to Out of scope.

Never resolve more than one ticket per session, except research tickets. Others may work unblocked tickets in parallel, so expect concurrent edits to the map.
