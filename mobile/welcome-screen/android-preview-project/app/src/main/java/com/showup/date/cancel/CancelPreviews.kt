/*
 * CancelPreviews.kt
 * ShowUp · every frame of Date 07 (SHOWUP-214), A to H, at the narrowest phone (320 x 686) and the widest (430 x 932),
 * from [CancelSamples]. The fit sweep measures all the sizes between.
 */
package com.showup.date.cancel

import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview

@Preview(name = "Date 07 · A · Sheet, chat not open · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewA320() = CancelSamples.frame("A")

@Preview(name = "Date 07 · A · Sheet, chat not open · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewA430() = CancelSamples.frame("A")

@Preview(name = "Date 07 · B · Message written · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewB320() = CancelSamples.frame("B")

@Preview(name = "Date 07 · B · Message written · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewB430() = CancelSamples.frame("B")

@Preview(name = "Date 07 · C · Sheet, chat open · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewC320() = CancelSamples.frame("C")

@Preview(name = "Date 07 · C · Sheet, chat open · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewC430() = CancelSamples.frame("C")

@Preview(name = "Date 07 · D · From meet minus 0:45 · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewD320() = CancelSamples.frame("D")

@Preview(name = "Date 07 · D · From meet minus 0:45 · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewD430() = CancelSamples.frame("D")

@Preview(name = "Date 07 · E · Cancel didn't go through · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewE320() = CancelSamples.frame("E")

@Preview(name = "Date 07 · E · Cancel didn't go through · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewE430() = CancelSamples.frame("E")

@Preview(name = "Date 07 · F · You cancelled · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewF320() = CancelSamples.frame("F")

@Preview(name = "Date 07 · F · You cancelled · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewF430() = CancelSamples.frame("F")

@Preview(name = "Date 07 · G · What the match sees · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewG320() = CancelSamples.frame("G")

@Preview(name = "Date 07 · G · What the match sees · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewG430() = CancelSamples.frame("G")

@Preview(name = "Date 07 · H · What the match sees, I'm here tapped · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewH320() = CancelSamples.frame("H")

@Preview(name = "Date 07 · H · What the match sees, I'm here tapped · 430", widthDp = 430, heightDp = 932)
@Composable private fun PreviewH430() = CancelSamples.frame("H")
