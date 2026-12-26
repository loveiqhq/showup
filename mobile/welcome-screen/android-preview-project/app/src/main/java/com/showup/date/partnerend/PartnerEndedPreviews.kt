/*
 * PartnerEndedPreviews.kt
 * ShowUp · Date 08's frames A to E at the narrowest phone (320 x 686) and the widest (430 x 932), from
 * [PartnerEndedSamples], in the variant that ships (flow 10 not built: `Find your next date`) and, for C, D and E,
 * the one flow 10 turns on (`Proceed to review`). The fit sweep measures all the sizes between.
 */
package com.showup.date.partnerend

import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview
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

@Preview(name = "Date 09 · timed out · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewTimedOut320() = PartnerEndedSamples.frame(PartnerScreen.DateTimedOut)

@Preview(name = "Date 09 · timed out · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewTimedOut430() = PartnerEndedSamples.frame(PartnerScreen.DateTimedOut)
