# Flutter Test Cases

Template + running log. One row per test case. `Pass/Fail` reflects the last actual run, not intent — never mark Pass without having executed it (`flutter test` for unit/bloc/widget, a real device/emulator pass for manual UI cases).

Columns: **ID** · **Module** · **Feature** · **Scenario** · **Preconditions** · **Input** · **Expected** · **Actual** · **Pass/Fail** · **Bug ref**

## How test cases map to automated suites

- **Cubit/Bloc tests** (`bloc_test` package): `test/features/<module>/cubit/<module>_cubit_test.dart` — one group per Cubit, covering initial state, loading→success, loading→failure, and each event/method's state transition. Mock the repository with `mocktail`.
- **Repository tests**: `test/features/<module>/data/<module>_repository_test.dart` — mock `StaffApiClient` (or wrap it behind a thin interface per module so it can be faked), assert correct endpoint/query params sent and correct model mapping of the response.
- **Widget tests**: `test/features/<module>/presentation/<module>_screen_test.dart` — pump the screen with a fake Cubit via `BlocProvider.value`, verify loading/empty/error/success states render the right widgets.
- **Manual device test cases** below: anything that needs a real backend round-trip, real device chrome (keyboard, gestures), or cross-module navigation — these are logged here with Pass/Fail per manual run, not automated yet.

## Equipment (reference module — first Bloc conversion)

| ID | Feature | Scenario | Preconditions | Input | Expected | Actual | Pass/Fail | Bug ref |
|---|---|---|---|---|---|---|---|---|
| T-EQ-001 | List load | First open shows full-page spinner only until first response | Fresh navigation to Equipment | — | Spinner, then list/empty-state, no flash of wrong content | | | |
| T-EQ-002 | Category filter | Switching chips re-queries, shows thin progress bar not full blank | List loaded | Tap "Strength" chip | Thin top progress bar only; previous list stays until new data arrives | | | |
| T-EQ-003 | Status filter | Switching status chip re-queries correctly | List loaded | Tap "Under repair" | Only matching-status items shown | | | |
| T-EQ-004 | Zero-result filter | Filter combo with no matches shows empty state, not blank/spinner | — | Category+status combo with 0 items | "No equipment found." centered text | | | |
| T-EQ-005 | Search | Typing in search re-queries by name/tag/serial | — | Type a known asset tag | Matching item(s) only | | | |
| T-EQ-006 | Pagination | Scrolling near bottom loads next page | >20 items exist | Scroll to bottom | Next 20 items appended, small inline spinner while loading | | | |
| T-EQ-007 | Summary header | Header count/value always gym-wide regardless of active filter | Filter to near-empty category | — | Header still shows true total count + value, not 0 | | | |
| T-EQ-008 | Add equipment | FAB opens add form, success reloads list | — | Fill required fields, save | New item appears in list | | | |
| T-EQ-009 | Network error (first load) | Backend unreachable on first open | API down | — | Centered error message, no crash | | | |
| T-EQ-010 | Network error (later load) | Backend unreachable on a filter switch after first success | List loaded, then API down | Switch filter | Snackbar error, previous list stays visible (not wiped) | | | |

## Cross-cutting (apply this template per module as it's migrated)

| ID | Feature | Scenario | Preconditions | Input | Expected | Actual | Pass/Fail | Bug ref |
|---|---|---|---|---|---|---|---|---|
| T-XX-001 | Auth | Expired/invalid token on any screen | Token cleared server-side | Any API call | Redirected to login, session cleared client-side | | | |
| T-XX-002 | Permission | User without required perm opens a gated screen/action | Role lacking e.g. `members.delete` | Attempt the gated action | Action hidden or server 403 surfaced as a message, no crash | | | |
| T-XX-003 | Offline | Wi-Fi off mid-session | — | Any API call | Friendly "check your connection" message, not a hang or raw exception | | | |
| T-XX-004 | Rapid double-tap | Submit button tapped twice fast | A save/submit button | Double-tap | Only one request sent (button disabled/loading during submit), no duplicate record | | | |
| T-XX-005 | Rotation/resize (tablet) | Screen shown at tablet width | ≥700px width | — | Wide layout variant renders correctly, no overflow | | | |

Add one block like "Equipment" per module as it's converted; don't let this file grow unbounded with untested placeholder rows — only add cases for a module once its Bloc conversion for that module has actually started.
