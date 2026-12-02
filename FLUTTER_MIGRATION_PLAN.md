# Flutter Migration Plan

Repwise staff app: setState → Bloc/Cubit, full feature parity with the web app, same backend. This is multi-session work; this file plus FLUTTER_FEATURE_TRACKER.md / FLUTTER_BUG_TRACKER.md / FLUTTER_TEST_CASES.md are the continuity mechanism — read them first in any new session before doing more work here.

## Existing architecture (as of this audit)

- `lib/screens/staff/<module>/` — one `StatefulWidget` screen per module, `setState`-driven. 43 of 47 staff screens follow this pattern.
- `lib/staff_api_client.dart` — a single Dio-based client, bearer-token auth (`Authorization: Bearer <token>`, not a cookie jar — see its own doc comment for why), with a request interceptor injecting the token and the selected branch (`X-Branch-Id`).
- `lib/core/api_error.dart` — `guardDio()` wraps every Dio call, converting both HTTP-level errors (api returns 4xx/5xx JSON with a message) and transport-level `DioException` (timeouts, no connection) into one `ApiError(code, message)` exception type. Screens catch `on ApiError catch (e)`.
- `lib/widgets/common.dart` — shared widgets: `StatusBadge`, `EmptyRow`, `GradientHeroCard`, `MetricTile`, `PillTabs`, `DateRangeButton`, `InitialsAvatar`, etc. Already reused across modules — keep extending this file for new shared UI rather than duplicating.
- `lib/theme.dart` — light/dark `RepwiseColorSet`, `RepwiseGradients`, `RepwiseRadius`/`RepwiseShadows`.

## Reference project decision (excel-app)

Inspected both folders:
- `C:\Users\Admin\Documents\flutter_project\excel-app\lib\utility\network` (`client.dart`, `http_client.dart`, `http_failure.dart`)
- `C:\Users\Admin\Documents\flutter_project\excel-app\lib\utility` (helpers, model, enums, responsive, pagination_mixin)

**Decision: do not port the reference's networking layer.** Its `HttpClient` is built around `package:http` + `fpdart`'s `Either<HttpFailure, T>` and a custom backend envelope (`{status: '1'|'2'|'3', message, ...}` on every response, success/failure distinguished by that `status` string regardless of HTTP status code). Repwise's actual backend (`apps/api`) is a plain REST API — real HTTP status codes, no such envelope — already correctly handled by `StaffApiClient` + `guardDio` + `ApiError`. Swapping to the reference's client would mean rewriting every single API call site in the app (40+ screens) to unwrap `Either` instead of `try/catch`, for a backend protocol that doesn't match what the reference expects, and zero behavioral benefit. This would violate "preserve existing API contracts" and "don't duplicate networking logic" simultaneously if done as a literal copy.

**What was adapted (the legitimate reuse):** the general shape — one `Client`-style abstraction per concern (get/post/multipart/file download), centralized header injection, centralized response-code branching, structured failure type instead of raw strings — is exactly what `StaffApiClient` + `ApiError` already does. No code changes needed there; it already satisfies the architecture mandate ("UI → Bloc/Cubit → Repository → Data source → Network layer → existing backend") once Bloc/Cubit and a Repository layer are added on top of it.

`lib/utility/helpers/` and `lib/utility/model/` in the reference were spot-checked and contain nothing Repwise-specific or reusable beyond what `lib/format.dart` already covers (date/currency formatting) — no action needed.

## Target architecture (incremental, not a big-bang rewrite)

Per the "keep changes incremental and reviewable" / "don't modify unrelated modules unnecessarily" rules, this is **not** a full `lib/` directory restructure into a separate `features/` tree. Existing screen locations stay put. Per module, add two new files alongside the existing screen folder:

```
lib/screens/staff/<module>/
  <module>_cubit.dart      <- Cubit + immutable State (Equatable), owns an instance of the repository
  <module>_repository.dart <- wraps StaffApiClient calls for this module, returns plain models/maps, throws ApiError
  <module>_screen.dart     <- existing file, rewritten: BlocProvider + BlocBuilder/BlocConsumer, no setState, no API calls
```

Rules enforced during each module's conversion:
- No `setState()` anywhere in the screen file after conversion.
- No direct `StaffApiClient` calls inside the screen — only inside `<module>_repository.dart`.
- Cubit states are immutable (`Equatable`), one state class per module (e.g. `EquipmentState` with `status` enum `initial/loading/loadingMore/loaded/error`, plus the data fields), not a sprawl of booleans re-litigated each `copyWith`.
- `BlocProvider` is created once per screen instance (e.g. in the pushed route), not recreated on every rebuild.
- Existing shared widgets (`EmptyRow`, `DateRangeButton`, `StatusBadge`, etc.) are reused as-is — only the state-holding layer changes, not the visual layer. This keeps the conversion diff reviewable: UI output should be pixel-identical before/after for a given module, only how state flows in/out changes.
- Every converted module gets: a Cubit test file (`test/features/<module>/...` or co-located — see below), and its block added to `FLUTTER_TEST_CASES.md`.

### Test file layout

Given the "alongside the screen" choice above (not a separate `features/` tree), tests mirror that: `test/screens/staff/<module>/<module>_cubit_test.dart`, `test/screens/staff/<module>/<module>_repository_test.dart`. `mocktail` mocks `StaffApiClient`; `bloc_test`'s `blocTest()` drives the Cubit and asserts the state sequence.

## Module conversion order

See FLUTTER_FEATURE_TRACKER.md "Next actions" — Equipment first (reference pattern, already well-understood from this session's earlier bug-fixing work), then the two verification/gap items, then the 6 missing modules (Care Plans/Payroll/Wallet), then the remaining already-built modules top to bottom.

## Why Equipment first

It already has: pagination, two independent filter dimensions (category + status), search, a summary endpoint separate from the list endpoint, and a recently-fixed `_firstLoad` pattern — i.e. it exercises every state-shape complexity (loading/loading-more/error-on-first-load/error-on-later-load/empty) that every other module will also need. Getting the Cubit state shape right here means copy-adapting it elsewhere is mechanical, not a fresh design problem each time.

## Known open items carried into this phase

- FLUTTER_BUG_TRACKER.md B-007: Expenses screen reported fully blank by the user, not yet reproduced live. Needs a fresh screenshot + a `debugDumpRenderTree` capture while the user is still on the screen (the VM service HTTP RPC trick used earlier this session — `ext.flutter.debugDumpRenderTree` over the Dart VM service's HTTP interface — works and is cheap; just needs to be fired while the screen is actually showing, not after the user has already navigated away).
- Payments/Collections verification (web route exists, Flutter equivalent unconfirmed).
- WhatsApp settings tab's actual backend endpoint not yet located.

## Non-goals / explicit exclusions carried from earlier sessions

- "Set up your gym" (public self-signup) — deliberately excluded; `platformGyms.ts` confirms public gym signup doesn't exist server-side, web has no such page either.
