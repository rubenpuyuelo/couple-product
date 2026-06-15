# 0002: Use feature-first layered architecture

## Status

Accepted.

## Context

Several current screens mix rendering, state, business rules, dialogs,
transformations and Supabase operations inside files containing thousands of
lines.

A complete rewrite would create excessive risk and delay delivery of the
multi-couple product.

## Decision

The application will use a feature-first structure with data, domain and
presentation responsibilities.

Migration will happen incrementally, one feature at a time.

Architecture rules will be applied pragmatically rather than reproducing every
Clean Architecture abstraction.

## Consequences

### Positive

- Existing features can continue working during migration.
- Business behavior becomes easier to test.
- Supabase can be replaced or mocked behind repository contracts.
- Features become easier to understand and maintain.

### Negative

- Legacy and migrated code will coexist temporarily.
- Some duplication may appear during transition.
- Consistency will improve progressively rather than immediately.