package de.tipau.promille.ui.screens.quickadd

import de.tipau.promille.bac.BacProjectionInput
import de.tipau.promille.bac.Drink
import de.tipau.promille.bac.DrinkCategory

/**
 * "+x ‰" next to a drink: how much higher the BAC peak gets because of it, on
 * the same curve Home and History draw. Neither the raw dose (ignores the
 * elimination during absorption, so one 0,33 l beer read +0,21 while the
 * curve peaked at 0,10) nor a sober single-drink peak (ignores the session).
 *
 * [session] is the user's live session: body, stomach, vomits, meals and the
 * drinks so far. The baseline is computed once per instance, so build one per
 * session snapshot and call [ofNewDrink] per row.
 */
class PeakRise(
    private val session: BacProjectionInput,
    private val nowEpochSeconds: Long = System.currentTimeMillis() / 1000
) {
    private val baseline = futurePeak(session)

    /** A drink started now; durationMinutes 0 = auto-estimate, as for a logged drink. */
    fun ofNewDrink(
        volumeML: Double,
        abv: Double,
        category: DrinkCategory,
        durationMinutes: Double = 0.0
    ): Double? = withDrink(volumeML, abv, category, durationMinutes)
        ?.let { (futurePeak(it) - baseline).coerceAtLeast(0.0) }

    /**
     * Highest BAC of the whole session once this drink is in: the number History
     * shows for the day afterwards (an earlier, higher peak tonight included).
     */
    fun sessionPeakWith(
        volumeML: Double,
        abv: Double,
        category: DrinkCategory,
        durationMinutes: Double = 0.0
    ): Double? = withDrink(volumeML, abv, category, durationMinutes)?.peakBac()

    private fun withDrink(volumeML: Double, abv: Double, category: DrinkCategory, durationMinutes: Double): BacProjectionInput? {
        if (volumeML <= 0.0 || abv <= 0.0) return null
        val drink = Drink(
            name = "preview",
            volumeML = volumeML,
            abv = abv,
            category = category,
            timestampEpochSeconds = nowEpochSeconds,
            drinkDurationMinutes = durationMinutes
        )
        return session.copy(drinks = session.drinks + drink)
    }

    // Only the peak still ahead counts: a higher one earlier tonight is history.
    // ponytail: 8 h horizon at 5 min steps, widen if a single drink ever peaks later.
    private fun futurePeak(p: BacProjectionInput): Double =
        if (p.drinks.isEmpty()) 0.0
        else p.curve(nowEpochSeconds, 8.0, 5.0).maxOfOrNull { it.bac } ?: 0.0

    companion object {
        /**
         * An already logged drink, as edited: how much higher the day's peak is
         * with it than without it. [context] holds the drinks it belongs to.
         */
        fun ofExisting(context: BacProjectionInput, original: Drink, edited: Drink): Double {
            val others = context.drinks.filter { it.id != original.id }
            val with = context.copy(drinks = others + edited).peakBac()
            val without = if (others.isEmpty()) 0.0 else context.copy(drinks = others).peakBac()
            return (with - without).coerceAtLeast(0.0)
        }
    }
}
