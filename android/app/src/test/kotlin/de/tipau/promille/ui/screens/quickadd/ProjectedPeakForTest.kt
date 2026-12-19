package de.tipau.promille.ui.screens.quickadd

import de.tipau.promille.bac.DrinkCategory
import de.tipau.promille.bac.Profile
import kotlin.test.Test
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ProjectedPeakForTest {

    @Test
    fun noProfileHidesPreview() {
        assertNull(projectedPeakFor(500.0, 5.0, DrinkCategory.BEER, null))
    }

    // Quick-add rows pass no duration (0 = auto). The engine requires a positive
    // span, so this used to throw during composition.
    @Test
    fun autoDurationDoesNotThrow() {
        assertNotNull(projectedPeakFor(500.0, 5.0, DrinkCategory.BEER, Profile.DEFAULT))
    }

    @Test
    fun lighterBodyGetsHigherPeak() {
        val light = projectedPeakFor(500.0, 5.0, DrinkCategory.BEER, Profile.DEFAULT.copy(weightKg = 55.0))!!
        val heavy = projectedPeakFor(500.0, 5.0, DrinkCategory.BEER, Profile.DEFAULT.copy(weightKg = 110.0))!!
        assertTrue(light > heavy, "55 kg $light should exceed 110 kg $heavy")
    }
}
