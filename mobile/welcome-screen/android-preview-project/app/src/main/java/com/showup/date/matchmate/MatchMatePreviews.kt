/*
 * MatchMatePreviews.kt
 * ShowUp · the ice-breaker card at the narrowest phone (320) and a wide one (430), a short question and the
 * longest of the seed (SHOWUP-201). The longest at 320 is the case that grows the panel.
 */
package com.showup.date.matchmate

import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp

@Composable
private fun Frame(question: String) = MatchMateCard(question, onNext = {}, modifier = Modifier.padding(16.dp))

@Preview(name = "Match Mate · short · 320", widthDp = 320, heightDp = 360)
@Composable private fun PreviewShort320() = Frame(MatchMateSamples.SHORT.text)

@Preview(name = "Match Mate · short · 430", widthDp = 430, heightDp = 360)
@Composable private fun PreviewShort430() = Frame(MatchMateSamples.SHORT.text)

@Preview(name = "Match Mate · longest · 320", widthDp = 320, heightDp = 440)
@Composable private fun PreviewLongest320() = Frame(MatchMateSamples.LONGEST.text)

@Preview(name = "Match Mate · longest · 430", widthDp = 430, heightDp = 400)
@Composable private fun PreviewLongest430() = Frame(MatchMateSamples.LONGEST.text)
