package de.tipau.promille.ui.viewmodels

import de.tipau.promille.bac.Drink
import de.tipau.promille.bac.DrinkCategory
import de.tipau.promille.bac.Profile
import java.time.LocalDate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class DayStatsPeakTest {

    private val day = DayStats(
        date = LocalDate.of(2026, 12, 19),
        drinks = listOf(
            Drink(name = "Bier", volumeML = 500.0, abv = 5.0, category = DrinkCategory.BEER, timestampEpochSeconds = 1_800_000_000L),
            Drink(name = "Bier", volumeML = 500.0, abv = 5.0, category = DrinkCategory.BEER, timestampEpochSeconds = 1_800_002_400L)
        )
    )

    // History used to fall back to an invented 75 kg body here.
    @Test
    fun noProfileGivesNoPeak() {
        assertEquals(0.0, day.peakBAC(null))
    }

    @Test
    fun peakFollowsTheUsersBody() {
        val light = day.peakBAC(Profile.DEFAULT.copy(weightKg = 55.0))
        val heavy = day.peakBAC(Profile.DEFAULT.copy(weightKg = 110.0))
        assertTrue(heavy > 0.0)
        assertTrue(light > heavy, "55 kg $light should exceed 110 kg $heavy")
    }
}
