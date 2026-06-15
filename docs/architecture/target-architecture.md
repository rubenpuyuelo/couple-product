# Target architecture

## Goals

- Support multiple isolated couples.
- Keep presentation independent from Supabase.
- Make important behavior testable without network access.
- Allow gradual migration of legacy modules.
- Preserve the existing visual identity.
- Avoid unnecessary architectural ceremony.
- Support Android and iOS from the same product domain.

## Top-level structure

```text
lib/
  app/
  core/
  shared/
  features/
```

## App

`app/` contains application-wide composition:

- Application bootstrap.
- Router.
- Theme.
- Dependency overrides.
- Application-level widgets.

## Core

`core/` contains infrastructure and utilities shared by several features:

- Configuration.
- Authentication session access.
- Database client configuration.
- Storage infrastructure.
- Notifications.
- Logging.
- Error mapping.
- Permissions.
- Generic utilities.

Feature-specific behavior must not be placed in `core/`.

## Shared

`shared/` contains reusable product-level components:

- Shared value objects.
- Shared presentation widgets.
- Common extensions.
- Common formatting utilities.

Code should only be placed here after it is genuinely shared.

## Feature structure

A substantial feature may contain:

```text
feature/
  data/
    datasources/
    models/
    repositories/

  domain/
    entities/
    repositories/
    services/

  presentation/
    controllers/
    pages/
    widgets/
```

Folders should only be created when they contain a real responsibility.

## Dependency direction

- Presentation may depend on domain.
- Data may depend on domain.
- Domain must not depend on Flutter widgets.
- Domain must not depend on Supabase.
- Domain must not depend on Firebase.
- Presentation must not execute Supabase queries directly.
- Infrastructure models must not leak into presentation.

## Domain layer

The domain layer contains:

- Product entities.
- Value objects.
- Repository contracts.
- Business rules.
- Domain failures.

It should be testable using plain Dart.

## Data layer

The data layer contains:

- Supabase DTOs.
- Serialization.
- Remote data sources.
- Storage implementations.
- Repository implementations.
- External API integrations.

Database column names and raw maps remain inside this layer.

## Presentation layer

The presentation layer contains:

- Pages.
- Feature widgets.
- Riverpod providers.
- Controllers.
- Loading, empty, data and error states.

Pages coordinate a screen but should not implement complete persistence
workflows.

## Multi-couple ownership

Shared data will be owned by a couple.

Important identifiers include:

- UserId.
- CoupleId.
- InviteId.

Every shared repository operation must operate within an authorized couple
scope.

Client-side filtering is not considered a security boundary. Membership must
also be validated by PostgreSQL RLS, storage policies and server-side
functions.

## File-size guidance

These are review signals rather than hard limits:

- Pages should normally remain below 500-800 lines.
- Reusable widgets should normally remain below 200-300 lines.
- Controllers should coordinate one feature state.
- Repositories should have one clear responsibility.
- Complex renderers may exceed these values when justified.

Files must be divided by responsibility, not merely by line count.

## Migration order

- Wishlist pilot.
- Countdown.
- Authentication.
- Pairing.
- Multi-couple schema and RLS.
- Calendar and memories.
- Private photo storage.
- Album and recap.
- Timeline and story map.
- Secure push.
- Advanced music compatibility.
- Advanced whiteboard.
- Android widgets.
- iOS adaptation.

## Definition of a migrated feature

A feature is considered migrated when:

- Its presentation does not import Supabase.
- Its domain does not depend on Flutter or infrastructure.
- Persistence is accessed through a repository contract.
- Loading, empty, data and error states are represented.
- Critical behavior has automated tests.
- Existing visible behavior remains functional.
