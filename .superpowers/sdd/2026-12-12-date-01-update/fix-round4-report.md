# SHOWUP-212 fix round 4

1. Fail-closed link-gone (behaviour, both apps)
   - Android: `date/DateRepository.kt` new `internal fun linkGone(gone, cause)` (end of file), used in the mapping (~199).
     iOS: `ActiveDate.swift` `CancelLinkGone.resolve(gone:cause:)` (~46), used in `DateRepository.swift` ~204.
   - Rule: false -> null; true + known cause -> that cause; true + unknown/null -> SuggestedTime.
   - Tests: Android `DateRepositoryTest` "the link is gone whenever the server says so..." (true/unknown, true/null, true/cant_make_it, false/cant_make_it, false/null, plus JSON true+null through the repo). iOS `testAGoneLinkWithAnUnnamedCauseStaysGoneAndAFalseOneNeverIs` (unrunnable here).
   - RED: with `linkGone = CancelLinkGone.fromWire(cause)` stub, `DateRepositoryTest` = 15 tests, 1 failed (the new one). GREEN with the rule: DateRepositoryTest passed.
   - Decoder note: the generated enum (`CancelLinkGoneCause`, kotlinx) and Swift OpenAPI enum throw on an unknown string, and ApiJson has no coerceInputValues, so an unknown non-null cause fails the whole date decode before the mapping on both apps. Only the null case is reachable end-to-end; the unknown-string case is covered at the mapping function. Not changed (a global decoder policy change is out of scope; flag for a decision).
2. Amber tokens: iOS `DateEndSheets.swift` local amberBorder/Icon/Title deleted, uses -> `.liqAmberBorder/.liqAmberIcon/.liqAmberBody`. Android `ChangeSheets.kt` NoteInk/NoteIcon/0xFFD97706 -> `AmberInk/AmberIcon/AmberBorder` (imports added).
3. `audit/PIXEL-212.md` ~69: states gate value (115, 106, 119) and measured Android (115, 107, 119), labelled.
4. `designsystem/ShowUpCount.kt`: BoxWithConstraints body indented (+4), no other change.
5. `date/end/DateEndSheets.kt`: orphan comment removed; `Color` still used in both files, no import became unused (PaddingValues/windowInsetsPadding in ChangeSheets were already unused before this round, left).

Verification (one Gradle, -Xmx1536m in-process, JAVA_HOME jbr-21): `:app:testDebugUnitTest --tests '*DateRepositoryTest*' '*DateScreenTest*' '*DateRulesTest*' '*Change*' '*DateEnd*' '*ShowUpCountTest*' :app:assembleDebug` -> BUILD SUCCESSFUL. XML after rm -rf: 21 files, 299 tests, 0 skipped, 0 failures/errors. Daemon stopped.
iOS: compile-by-reading only; `audit/verify-*.py` and `audit/check-*.py` all pass (no FAIL lines).
