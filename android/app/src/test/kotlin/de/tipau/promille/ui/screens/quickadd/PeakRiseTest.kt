package de.tipau.promille.ui.screens.quickadd

import de.tipau.promille.bac.BacProjectionInput
import de.tipau.promille.bac.Drink
import de.tipau.promille.bac.DrinkCategory
import de.tipau.promille.bac.Gender
import de.tipau.promille.bac.Profile
import de.tipau.promille.bac.StomachStatus
import de.tipau.promille.ui.viewmodels.DayStats
import java.time.LocalDate
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertTrue

class PeakRiseTest {
    private val now = 1_800_000_000L
    private val body = Profile(
        weightKg = 87.0, heightCm = 195.0, age = 18, gender = Gender.MALE,
        conservativeEverywhere = true, defaultStomachStatus = StomachStatus.LIGHT
    )
    private fun session(vararg drinks: Drink) =
        BacProjectionInput(drinks.toList(), body, StomachStatus.LIGHT, body.conservativeForApp)
    private fun amstel(at: Long) =
        Drink(id = "a$at", name = "Amstel", volumeML = 330.0, abv = 5.0, category = DrinkCategory.BEER, timestampEpochSeconds = at)

    // Reported: preview said +0,21 for one Amstel, History then showed 0,10.
    @Test
    fun soberPreviewMatchesHistoryPeak() {
        val preview = PeakRise(session(), now).ofNewDrink(330.0, 5.0, DrinkCategory.BEER)!!
        val history = DayStats(LocalDate.now(), listOf(amstel(now))).peakBAC(body)
        assertTrue(abs(preview - history) < 0.01, "preview $preview vs history $history")
    }

    @Test
    fun soberShotIsStillVisible() {
        val shot = PeakRise(session(), now).ofNewDrink(20.0, 40.0, DrinkCategory.SHOT)!!
        assertTrue(shot > 0.005, "shot $shot")
    }

    @Test
    fun midSessionRiseIsRealButBelowTheDose() {
        val s = session(amstel(now - 3600), amstel(now - 1800))
        val rise = PeakRise(s, now).ofNewDrink(330.0, 5.0, DrinkCategory.BEER)!!
        assertTrue(rise > 0.05 && rise < 0.21, "rise $rise")
    }

    // Quick Mix: 200 ml at 25 % vodka (40 %) = 10 % vol, logged as MIXED.
    @Test
    fun mixPeakIsWhatHistoryShows() {
        val pr = PeakRise(session(), now)
        val peak = pr.sessionPeakWith(200.0, 10.0, DrinkCategory.MIXED)!!
        val logged = Drink(id = "mix", name = "Vodka + Cola", volumeML = 200.0, abv = 10.0, category = DrinkCategory.MIXED, timestampEpochSeconds = now)
        val history = DayStats(LocalDate.now(), listOf(logged)).peakBAC(body)
        assertTrue(abs(peak - history) < 1e-9, "peak $peak vs history $history")
        assertTrue(abs(pr.ofNewDrink(200.0, 10.0, DrinkCategory.MIXED)!! - peak) < 0.01)
    }

    @Test
    fun earlierHigherPeakStaysInSessionPeak() {
        val early = (0 until 4).map { amstel(now - 4 * 3600 + it * 900L) }.toTypedArray()
        val s = session(*early)
        val peak = PeakRise(s, now).sessionPeakWith(200.0, 10.0, DrinkCategory.MIXED)!!
        assertTrue(peak >= s.peakBac(), "peak $peak below earlier ${s.peakBac()}")
    }

    // Reported: 12 ml sips at 37,5 % read 0 for three sips, then 0,04, 0,09.
    @Test
    fun everySipShows() {
        val pr = PeakRise(session(), now)
        var last = 0.0
        for (sips in 1..5) {
            val v = pr.ofNewDrink(sips * 12.0, 37.5, DrinkCategory.SPIRITS, 1.0)!!
            assertTrue(v >= 0.005 && v > last, "$sips sips: $v (before $last)")
            last = v
        }
    }

    @Test
    fun editedDrinkMatchesItsOwnPeak() {
        val d = amstel(now)
        val rise = PeakRise.ofExisting(session(d), d, d)
        val history = DayStats(LocalDate.now(), listOf(d)).peakBAC(body)
        assertTrue(abs(rise - history) < 1e-9, "rise $rise vs history $history")
    }

    @Test
    fun settingSwitchesPreviewBetweenRiseAndPeakAfter() {
        val s = session(amstel(now - 3600))
        val rise = PeakRise(s, now).preview(330.0, 5.0, DrinkCategory.BEER)!!
        val after = PeakRise(s, now, showPeakAfter = true).preview(330.0, 5.0, DrinkCategory.BEER)!!
        assertTrue(abs(rise - PeakRise(s, now).ofNewDrink(330.0, 5.0, DrinkCategory.BEER)!!) < 1e-12)
        assertTrue(abs(after - PeakRise(s, now).sessionPeakWith(330.0, 5.0, DrinkCategory.BEER)!!) < 1e-12)
        assertTrue(after > rise, "after $after vs rise $rise")
        assertTrue(PeakRise(s, now).format(0.03) == "+0,03 ‰")
        assertTrue(PeakRise(s, now, showPeakAfter = true).format(1.03) == "1,03 ‰")
    }
}
