# Round-2 iOS report (SHOWUP-212)
Branch: worktree-agent-abf63e0dba2243303 (commits 915a31f + amber follow-up). iOS build/test NOT RUN (CI after merge).

1. ShowUpCountCopy: ShowUpCount.swift (enum ShowUpCountCopy { new, confirmedOf }, used by showUpPillDescription and the New label); removed from DateCopy.swift. Android: ShowUpCountCopy in ShowUpCount.kt. verify-date.py: 199 checks pass.
2. ChangeSuggestionCard.swift:173 .white -> .liqElevated (what Keep/Agree use). DateEndSheets.swift:53 amber literal -> new Color.liqAmber (DesignSystem.swift; liqAmberWash now derives from it, same values). liqAmberWash itself is .09 but that sheet uses .16/.07, so a base token was needed.
3. EvidenceShots.swift: ios-D-full height = contentHeight(of:on:) (lays out in a 4000-pt window, reads date:content maxY + bottom inset, ceil; re-measures at the result and asserts it agrees). Android twin: probe of ScrollState.maxValue.
4. DateScreen / CoordinateModule / CallOffCoordinate / CallOffButtons / CancelLink take (() -> Void)? = nil; Button(action: { cb?() }) + .disabled(cb == nil) (PressScale and the label colours read no enabled state, so no restyle). Host ShowUpWelcomeApp passes onCancel: nil (SHOWUP-214) and onKeepDate/onAgreeCallOff: nil (SHOWUP-215), in declaration order. Tests in ImHereDateScreenTests: nil -> .notEnabled trait; non-nil -> enabled, fires once; F3 test untouched.

Checkers: check-swift-arg-order/concurrency/structure, check-pbxproj, check-ios-availability, check-analytics-parity, verify-date all ok.
Unverified: compile, VoiceOver trait on a disabled SwiftUI Button, Agree's accessibility label in the test, D-full inset arithmetic (only CI will show).
