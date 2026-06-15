# 0003: Isolate shared data by couple

## Status

Accepted.

## Context

The original private application assumed one global couple.

A product used by external users must ensure that no user can read, modify,
delete or receive notifications relating to another couple.

## Decision

Shared records will be associated with a `CoupleId`.

Membership will be validated through:

- PostgreSQL Row Level Security.
- Private storage policies.
- Server-side functions.
- Couple-scoped notification routing.

Client-side filtering will not be treated as authorization.

Repository operations will explicitly operate within a couple scope.

## Consequences

### Positive

- Couple ownership becomes explicit in the domain.
- Security policies can be tested systematically.
- Queries and storage paths can be indexed and organized by couple.
- Notification routing can be isolated correctly.

### Negative

- Existing tables and queries must be migrated.
- Storage paths must be redesigned.
- Tests require multiple users and multiple couples.
- Disconnection and account deletion require clear ownership rules.