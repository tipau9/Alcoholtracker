package de.tipau.promille.ui.screens.quickadd

import de.tipau.promille.bac.Profile
import kotlin.test.Test
import kotlin.test.assertNull
import kotlin.test.assertTrue

class AddedBacForTest {

    @Test
    fun noProfileHidesPreview() {
        assertNull(addedBacFor(500.0, 5.0, null))
    }

    // Charging elimination to the drink made these read +0,00 and the badge vanished.
    @Test
    fun smallAlcoholicDrinksStayVisible() {
        val p = Profile.DEFAULT
        for ((name, ml, abv) in listOf(Triple("Shot", 20.0, 40.0), Triple("Wein", 100.0, 12.0), Triple("kleines Bier", 330.0, 5.0))) {
            val bac = addedBacFor(ml, abv, p)!!
            assertTrue(bac > 0.05, "$name: $bac")
        }
    }

    @Test
    fun lighterBodyGetsMore() {
        val light = addedBacFor(500.0, 5.0, Profile.DEFAULT.copy(weightKg = 55.0))!!
        val heavy = addedBacFor(500.0, 5.0, Profile.DEFAULT.copy(weightKg = 110.0))!!
        assertTrue(light > heavy, "55 kg $light should exceed 110 kg $heavy")
    }
}
