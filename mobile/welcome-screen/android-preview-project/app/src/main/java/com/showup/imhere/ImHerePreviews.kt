/*
 * ImHerePreviews.kt
 * ShowUp · Date 03's bars, sheets and scanner at the narrowest phone (320) and a wide one (430) (SHOWUP-211). The
 * frames A to Q on the Date screen itself are the debug States page's (Task 5); these are the parts, nothing wired.
 */
package com.showup.imhere

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import com.showup.date.DateSamples
import com.showup.designsystem.Cream
import androidx.compose.foundation.background

@Composable
private fun Footer(content: @Composable () -> Unit) =
    Box(Modifier.fillMaxSize().background(Cream), contentAlignment = Alignment.BottomCenter) { content() }

@Composable
private fun Sheet(popup: ImHerePopup, partnerHere: Boolean = false, code: QrCode = QrCode.Ready(ImHereSamples.TOKEN), question: String? = ImHereSamples.QUESTION) =
    ImHereSamples.over(ImHereSamples.ui(popup, partnerHere = partnerHere, code = code), question) {
        Box(Modifier.fillMaxSize().background(Cream))
    }

@Preview(name = "A · bar open · 320", widthDp = 320, heightDp = 240)
@Composable private fun PreviewBarOpen320() = Footer { ImHereSamples.bar(ImHereSamples.OPEN_NOW) }

@Preview(name = "B · bar before · 430", widthDp = 430, heightDp = 240)
@Composable private fun PreviewBarBefore430() = Footer { ImHereSamples.bar(DateSamples.B_NOW) }

@Preview(name = "C · bar closed · 320", widthDp = 320, heightDp = 280)
@Composable private fun PreviewBarClosed320() = Footer { ImHereSamples.bar(ImHereSamples.CLOSED_NOW) }

@Preview(name = "K · status bar · 320", widthDp = 320, heightDp = 200)
@Composable private fun PreviewStatusK320() = Footer { ImHereSamples.statusBar() }

@Preview(name = "M · status bar · 430", widthDp = 430, heightDp = 200)
@Composable private fun PreviewStatusM430() = Footer { ImHereSamples.statusBar(both = true) }

@Preview(name = "D · checking · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewLocating320() = Sheet(ImHerePopup.Locating)

@Preview(name = "E · no fix · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewNoFix430() = Sheet(ImHerePopup.NoFix)

@Preview(name = "F · not saved · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewNotSaved320() = Sheet(ImHerePopup.NotSaved)

@Preview(name = "G · too far, Leonie here · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewTooFar320() = Sheet(ImHerePopup.TooFar, partnerHere = true)

@Preview(name = "H · your code · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewQrFirst320() = Sheet(ImHerePopup.QrFirst)

@Preview(name = "H · code loading · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewQrLoading430() = Sheet(ImHerePopup.QrFirst, code = QrCode.Loading)

@Preview(name = "I · show your code instead · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewQrFallback430() = Sheet(ImHerePopup.QrFallback)

@Preview(name = "L · let Leonie scan · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewQrArrived320() = Sheet(ImHerePopup.QrArrived)

@Preview(name = "J · Leonie is here guard · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewGuard320() = Sheet(ImHerePopup.PartnerGuard)

@Preview(name = "O · scanner · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewScanner320() = Sheet(ImHerePopup.Scanner)

@Preview(name = "P · scan failed · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewScanFailed430() = Sheet(ImHerePopup.ScanFailed)

@Preview(name = "Q · both here · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewBoth320() = Sheet(ImHerePopup.BothHere)

@Preview(name = "Q · no list, no card · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewBothNoList430() = Sheet(ImHerePopup.BothHere, question = null)

@Preview(name = "Report · Tap I'm here first · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewFirst320() = ImHereFirstSheet(window = ImHereWindow.Open, opens = ImHereSamples.OPENS, onImHere = {}, onNotNow = {})

@Preview(name = "Report · before the window · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewFirstClosed430() = ImHereFirstSheet(window = ImHereWindow.Before, opens = ImHereSamples.OPENS, onImHere = {}, onNotNow = {})

// ── the Date 03 addendum (SHOWUP-216): the sheet with both secondaries, the closed card, the location step with its fourth row ──

@Preview(name = "216A · Precise off, Show your code · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewApprox320() = Sheet(ImHerePopup.Approx)

@Preview(name = "216A · Precise off, Show your code · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewApprox430() = Sheet(ImHerePopup.Approx)

@Preview(name = "216A · Precise off, Scan Leonie's code · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewApproxPartner320() = Sheet(ImHerePopup.Approx, partnerHere = true)

@Preview(name = "216A · Precise off, Scan Leonie's code · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewApproxPartner430() = Sheet(ImHerePopup.Approx, partnerHere = true)

@Preview(name = "216B · closed card, Leonie is here · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewClosedCard320() = ImHereSamples.addendum("B")

@Preview(name = "216B · closed card, Leonie is here · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewClosedCard430() = ImHereSamples.addendum("B")

@Preview(name = "216C · location step, four rows · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewLocationStep320() = ImHereSamples.addendum("C")

@Preview(name = "216C · location step, four rows · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewLocationStep430() = ImHereSamples.addendum("C")

@Preview(name = "216D · after meet + 30, nobody here · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewBarBothWays320() = ImHereSamples.addendum("D")

@Preview(name = "216D · after meet + 30, nobody here · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewBarBothWays430() = ImHereSamples.addendum("D")

@Preview(name = "216E · Show my code · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewShowMyCode320() = ImHereSamples.addendum("E")

@Preview(name = "216E · Show my code · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewShowMyCode430() = ImHereSamples.addendum("E")
