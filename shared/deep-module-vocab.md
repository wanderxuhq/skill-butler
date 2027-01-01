# Deep module vocabulary

Shared reference for designing and reviewing module boundaries. Use these terms exactly; do not drift into "component", "service", "API", or "boundary".

- **Module**: anything with an interface and an implementation — function, class, package, or tier-spanning slice. _Avoid_: unit, component, service.
- **Interface**: everything a caller must know to use the module correctly: type signature, invariants, ordering constraints, error modes, required configuration, performance characteristics. _Avoid_: API, signature (too narrow).
- **Implementation**: what is inside a module. Distinct from **adapter**: a thing can be a small adapter with a large implementation, or a large adapter with a small implementation.
- **Depth**: leverage at the interface — how much behavior a caller or test can exercise per unit of interface learned. **Deep** = much behavior behind a small interface; **shallow** = interface nearly as complex as the implementation.
- **Seam** (Michael Feathers): a place where you can alter behavior without editing in that place; the location of a module's interface. Distinct from what sits behind it. _Avoid_: boundary (overloaded with DDD bounded context).
- **Adapter**: a concrete thing that satisfies an interface at a seam. Describes its role, not its substance.
- **Leverage**: what callers get from depth — more capability per unit of interface learned.
- **Locality**: what maintainers get — change, bugs, knowledge, and verification concentrate in one place; fix once, fixed everywhere.

## Principles

- **Depth is a property of the interface, not the implementation.** A deep module can be built internally from small, swappable parts; they are just not part of the interface. A module can have internal seams (used by its own tests) as well as the external seam at its interface.
- **The deletion test.** Imagine deleting the module. If complexity vanishes, it was a pass-through. If complexity reappears across N callers, it was earning its keep.
- **The interface is the test surface.** Callers and tests cross the same seam. If you want to test past the interface, the module is probably the wrong shape.
- **One adapter means a hypothetical seam; two adapters mean a real one.** Do not introduce a seam unless something actually varies across it.
- **Design for testability.** Accept dependencies instead of creating them; return results instead of producing side effects; keep the surface area small.
- When shaping an interface, ask: can I reduce the number of methods, simplify the parameters, and hide more complexity inside?

## Deepening clusters

Classify dependencies to choose how the deepened module is tested across its seam:

1. **In-process**: pure computation or in-memory state, no I/O. Merge modules and test through the new interface; no adapter needed.
2. **Local-substitutable**: a local test stand-in exists (PGLite for Postgres, in-memory filesystem). Deepen and test with the stand-in running in the suite; the seam is internal.
3. **Remote but owned** (ports & adapters): your own services across a network boundary. Define a port at the seam; production uses an HTTP/gRPC/queue adapter, tests use an in-memory adapter.
4. **True external** (mock): third-party services you do not control. The module takes the dependency as an injected port; tests provide a mock adapter.

Testing strategy: **replace, don't layer.** Old unit tests on shallow modules become waste once tests exist at the deepened module's interface; delete them. If a test must change when the implementation changes, it is testing past the interface.

## Design it twice

When the user wants to explore alternative interfaces for a chosen module:

1. **Frame the problem space** for the user first: the constraints any new interface must satisfy, the dependency category, and a rough illustrative code sketch (to ground constraints, not a proposal). Show it, then proceed while the user reads.
2. **Spawn 3+ parallel designers** with fresh contexts and separate technical briefs (file paths, coupling details, dependency category, what sits behind the seam). Include this vocabulary and the project `GLOSSARY.md` terms so names stay consistent. Give each a different constraint: minimize the interface (1–3 entry points max), maximize flexibility, optimize the most common caller, or design ports & adapters.
3. Each returns: interface (types, methods, params, invariants, ordering, error modes), usage example, what the implementation hides, dependency strategy and adapters, and trade-offs (where leverage is high or thin).
4. **Present designs sequentially**, then compare in prose by depth (leverage), locality (where change concentrates), and seam placement. Give an opinionated recommendation, or a strong hybrid.

## Rejected framings

- Depth as implementation-lines / interface-lines (rewards padding) — use depth-as-leverage.
- "Interface" as the TypeScript keyword or public methods — too narrow.
- "Boundary" — say seam or interface.
