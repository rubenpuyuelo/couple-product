# 0001: Separate private and product repositories

## Status

Accepted.

## Context

The original application contains personal assets, couple-specific language,
private configuration and an architecture designed for two known users.

The independent product must support external users without exposing personal
history or disrupting the private application still used by the original
couple.

## Decision

The private application and Couple Product use separate:

- Git repositories.
- Git histories.
- Package identifiers.
- Backend projects.
- Firebase projects.
- Signing configuration.
- Assets and demo data.

The product repository starts from a sanitized snapshot without the private
repository history.

## Consequences

### Positive

- Personal data cannot leak through the product history.
- The private application remains stable and recoverable.
- Product architecture can evolve independently.
- The public-facing codebase has a clean history.

### Negative

- Changes are not automatically synchronized.
- Generic fixes may need to be applied to both applications.
- A future private version may require migration onto the product foundation.