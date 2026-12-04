package com.insightpuzzle.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ShowcaseTest {
    @Test fun captionsFollowTheClipsInOrder() {
        assertEquals("Join the community of\npuzzle designers", showcaseCaption(0))
        assertEquals("Share and follow", showcaseCaption(showcaseCues[1].first))
        assertEquals("Like and bookmark", showcaseCaption(showcaseCues[2].first))
        assertEquals("Endless puzzles", showcaseCaption(showcaseCues[3].first + 1))
        assertEquals("Join the community of\npuzzle designers", showcaseCaption(showcaseCues[1].first - 1))
        assertTrue(showcaseCues.all { showcaseCaption(it.first) in Translations.keys })
    }
    @Test fun cuesStartAtZeroAndRise() {
        assertEquals(0L, showcaseCues.first().first)
        assertTrue(showcaseCues.zipWithNext().all { (a, b) -> a.first < b.first })
    }
    /** Five 2.5 s clips, clip 6 cut to 82 frames on the Bookmarked tap, then clip 7 from frame 832: each caption changes exactly on a clip boundary. */
    @Test fun cuesFallOnClipBoundaries() {
        assertEquals(listOf(0L, 5_000L, 10_000L, 13_867L), showcaseCues.map { it.first })
    }
    @Test fun everyShowcaseVariantIsShipped() {
        for (theme in listOf("dark", "light")) for (lite in listOf(false, true))
            assertTrue("$theme lite=$lite", java.io.File("src/main/assets/" + showcaseUri(theme, lite).removePrefix("asset:///")).isFile)
    }
    @Test fun thePriceIsShownInWholeAndMinorUnits() {
        assertEquals("2.99", priceText(OFFER_CENTS)); assertEquals("4.99", priceText(LIST_CENTS)); assertEquals("0.05", priceText(5)); assertEquals("10.00", priceText(1_000))
        assertTrue(OFFER_CENTS < LIST_CENTS)
    }
    @Test fun thePreviewHasItsOwnMusicAndTheGameAndCreatorHaveNone() {
        assertEquals(Track.WORLDS, musicTrack(Route.WorldsPreview))
        assertEquals(Track.MENU, musicTrack(Route.Home)); assertEquals(Track.MENU, musicTrack(Route.Purchase))
        for (route in listOf(Route.Game, Route.Win, Route.Create)) assertEquals(null, musicTrack(route))
    }
    @Test fun aPositionBeforeTheStartShowsTheFirstCaption() {
        assertEquals("Join the community of\npuzzle designers", showcaseCaption(-50))
    }
    @Test fun captionLeavesBeforeTheCutAndNeverLingers() {
        val first = "Join the community of\npuzzle designers"
        assertEquals(first, showcaseCaption(5_000 - CAPTION_LEAD_MS - 1, CAPTION_LEAD_MS))
        assertEquals("Share and follow", showcaseCaption(5_000 - CAPTION_LEAD_MS, CAPTION_LEAD_MS))
        assertEquals(first, showcaseCaption(0, CAPTION_LEAD_MS))
        assertEquals(first, showcaseCaption(SHOWCASE_LOOP_MS - CAPTION_LEAD_MS, CAPTION_LEAD_MS))
        assertEquals("Endless puzzles", showcaseCaption(SHOWCASE_LOOP_MS - CAPTION_LEAD_MS - 1, CAPTION_LEAD_MS))
    }
    @Test fun captionTimerWakesAtTheNextChange() {
        assertEquals(4_800L, showcaseCaptionIn(0, 200))
        assertEquals(5_000L, showcaseCaptionIn(4_800, 200))
        assertEquals(4_850L, showcaseCaptionIn(SHOWCASE_LOOP_MS - 50, 200))
    }
    @Test fun narrowScreensGetTheSmallCopy() {
        assertTrue(liteFor(720, true)); assertTrue(liteFor(800, true))
        assertTrue(!liteFor(1080, true)); assertTrue(liteFor(1080, false))
    }
    @Test fun theButtonSaysSignInComesFirst() {
        assertEquals("Log in and purchase", previewButtonLabel(signedIn = false))
        assertEquals("Purchase", previewButtonLabel(signedIn = true))
        assertTrue("Log in and purchase" in Translations.keys)
        assertTrue("One-time purchase" in Translations.keys)
    }
}
