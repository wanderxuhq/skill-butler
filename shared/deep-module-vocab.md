# Deep module vocabulary

Shared terms for designing and reviewing module boundaries.

- **Module**: anything with an interface and an implementation — function, class, package, service.
- **Interface**: everything a caller must know to use the module: signatures, types, errors, invariants, side effects, ordering.
- **Implementation**: the hidden internals behind the interface.
- **Deep module**: a lot of behaviour behind a small interface. Prefer deep modules over shallow wrappers.
- **Shallow module**: an interface nearly as complex as its implementation, or a wrapper that only forwards calls.
- **Seam**: a place where you can change behaviour without editing the code at the call site — useful for tests and extension.
- **Leverage**: how much behaviour a small interface unlocks.
- **Locality**: keeping related knowledge and changes together so a change touches one place.

Use it to:

- Find deepening opportunities: pass-through layers, leaky types, scattered rules, hard-to-test seams.
- Choose where a seam belongs: usually at an existing boundary, not a new layer.
- Make code easier for humans and agents to navigate: hide detail behind a clear entry point.

For domain words, invariants, and ADRs, see `domain-modeling.md`.
