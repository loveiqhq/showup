/*
 * PartnerEndedPreviews.kt
 * ShowUp · Date 08's frames A to E, Date 09's five cases and Date 12's three at the narrowest phone (320 x 686) and the widest (430 x 932), from
 * [PartnerEndedSamples], in the variant that ships (flow 10 not built: `Find your next date`) and, for C, D and E,
 * the one flow 10 turns on (`Proceed to review`). The fit sweep measures all the sizes between.
 */
package com.showup.date.partnerend

import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview
import com.showup.date.EndCase
import com.showup.date.PartnerScreen

@Preview(name = "Date 08 · A not confirmed · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewA320() = PartnerEndedSamples.frame(PartnerScreen.EndedNotConfirmed, reviews = false)

@Preview(name = "Date 08 · A not confirmed · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewA430() = PartnerEndedSamples.frame(PartnerScreen.EndedNotConfirmed, reviews = false)

@Preview(name = "Date 08 · B didn't find each other · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewB430() = PartnerEndedSamples.frame(PartnerScreen.EndedDidntFind, reviews = false)

@Preview(name = "Date 08 · C met · shipped · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewC320() = PartnerEndedSamples.frame(PartnerScreen.EndedMet, reviews = false)

@Preview(name = "Date 08 · C met · with reviews · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewC430Reviews() = PartnerEndedSamples.frame(PartnerScreen.EndedMet, reviews = true)

@Preview(name = "Date 08 · D confirmed you · shipped · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewD430() = PartnerEndedSamples.frame(PartnerScreen.ConfirmedYou, reviews = false)

@Preview(name = "Date 08 · D confirmed you · with reviews · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewD320Reviews() = PartnerEndedSamples.frame(PartnerScreen.ConfirmedYou, reviews = true)

@Preview(name = "Date 08 · E uncomfortable · shipped · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewE320() = PartnerEndedSamples.frame(PartnerScreen.EndedUncomfortable, reviews = false)

@Preview(name = "Date 08 · E uncomfortable · with reviews · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewE430Reviews() = PartnerEndedSamples.frame(PartnerScreen.EndedUncomfortable, reviews = true)

@Preview(name = "Date 09 A met · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewMet320() = PartnerEndedSamples.closed(EndCase.Met, reviews = false)

@Preview(name = "Date 09 A met · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewMet430() = PartnerEndedSamples.closed(EndCase.Met, reviews = false)

@Preview(name = "Date 09 A met · with reviews · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewMet320Reviews() = PartnerEndedSamples.closed(EndCase.Met, reviews = true)

@Preview(name = "Date 09 B both tapped · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewBoth320() = PartnerEndedSamples.closed(EndCase.Both, reviews = false)

@Preview(name = "Date 09 B both tapped · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewBoth430() = PartnerEndedSamples.closed(EndCase.Both, reviews = false)

@Preview(name = "Date 09 B both tapped · with reviews · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewBoth320Reviews() = PartnerEndedSamples.closed(EndCase.Both, reviews = true)

@Preview(name = "Date 09 C only you · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewYou320() = PartnerEndedSamples.closed(EndCase.You, reviews = false)

@Preview(name = "Date 09 C only you · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewYou430() = PartnerEndedSamples.closed(EndCase.You, reviews = false)

@Preview(name = "Date 09 C only you · with reviews · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewYou320Reviews() = PartnerEndedSamples.closed(EndCase.You, reviews = true)

@Preview(name = "Date 09 D only the other person · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewOther320() = PartnerEndedSamples.closed(EndCase.Other, reviews = false)

@Preview(name = "Date 09 D only the other person · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewOther430() = PartnerEndedSamples.closed(EndCase.Other, reviews = false)

@Preview(name = "Date 09 E nobody · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewNone320() = PartnerEndedSamples.closed(EndCase.None, reviews = false)

@Preview(name = "Date 09 E nobody · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewNone430() = PartnerEndedSamples.closed(EndCase.None, reviews = false)

@Preview(name = "Date 12 A before the meet time · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewGoneBeforeMeet320() = PartnerEndedSamples.closed(EndCase.GoneBeforeMeet, reviews = false)

@Preview(name = "Date 12 A before the meet time · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewGoneBeforeMeet430() = PartnerEndedSamples.closed(EndCase.GoneBeforeMeet, reviews = false)

@Preview(name = "Date 12 B you had tapped · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewGoneHere320() = PartnerEndedSamples.closed(EndCase.GoneHere, reviews = false)

@Preview(name = "Date 12 B you had tapped · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewGoneHere430() = PartnerEndedSamples.closed(EndCase.GoneHere, reviews = false)

@Preview(name = "Date 12 C you had not · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewGoneNotHere320() = PartnerEndedSamples.closed(EndCase.GoneNotHere, reviews = false)

@Preview(name = "Date 12 C you had not · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewGoneNotHere430() = PartnerEndedSamples.closed(EndCase.GoneNotHere, reviews = false)
