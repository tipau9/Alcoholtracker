package de.tipau.promille.ui.components
import androidx.compose.material3.Icon
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import de.tipau.promille.appSpec
import de.tipau.promille.AppColors
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Port of MixRatioSlider.swift.
 * Visual spirit/mixer ratio bar. spiritFraction is clamped to 0.01..0.99: nobody
 * pours 1 % or 99 %, but the app should not forbid it (iOS uses 0.10..0.75).
 */
@Composable
fun MixRatioSlider(
    spiritFraction: Double,
    onSpiritFractionChange: (Double) -> Unit,
    modifier: Modifier = Modifier
) {
    val haptics = rememberHapticManager()
    val minFraction = 0.01
    val maxFraction = 0.99

    val ratioPresets = listOf(
        "Leicht" to 0.10,
        "Standard" to 0.25,
        "Stark" to 0.33,
        "Doppelt" to 0.50
    )

    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        // Visual Slider Bar
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxWidth()
                .height(40.dp)
        ) {
            val totalWidthPx = constraints.maxWidth.toFloat()

            val animatedFraction by animateFloatAsState(
                targetValue = spiritFraction.toFloat(),
                animationSpec = appSpec(spring(
                    dampingRatio = Spring.DampingRatioNoBouncy,
                    stiffness = Spring.StiffnessMedium
                )),
                label = "spiritFractionAnim"
            )

            val thumbOffsetXDp = with(LocalDensity.current) {
                ((totalWidthPx * animatedFraction) - 13.dp.toPx()).coerceAtLeast(0f).toDp()
            }
            val spiritWidthDp = with(LocalDensity.current) {
                (totalWidthPx * animatedFraction).coerceAtLeast(0f).toDp()
            }

            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(10.dp))
                    .background(AppColors.card)
                    .border(0.5.dp, AppColors.border, RoundedCornerShape(10.dp))
                    .pointerInput(totalWidthPx) {
                        detectTapGestures { offset ->
                            if (totalWidthPx > 0) {
                                val raw = (offset.x / totalWidthPx).toDouble()
                                val clamped = raw.coerceIn(minFraction, maxFraction)
                                haptics.selection()
                                onSpiritFractionChange(clamped)
                            }
                        }
                    }
                    .pointerInput(totalWidthPx) {
                        detectDragGestures { change, _ ->
                            change.consume()
                            if (totalWidthPx > 0) {
                                val raw = (change.position.x / totalWidthPx).toDouble()
                                val clamped = raw.coerceIn(minFraction, maxFraction)
                                val oldPct = (spiritFraction * 100).toInt()
                                val newPct = (clamped * 100).toInt()
                                if (oldPct != newPct) {
                                    val isSnap = ratioPresets.any { abs(clamped - it.second) < 0.015 }
                                    if (isSnap || abs(oldPct - newPct) >= 2 || newPct % 5 == 0) {
                                        haptics.selection()
                                    }
                                }
                                onSpiritFractionChange(clamped)
                            }
                        }
                    }
            ) {
                // Spirit segment (accent fill from left)
                Box(
                    modifier = Modifier
                        .fillMaxHeight()
                        .width(spiritWidthDp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(AppColors.accent)
                )

                // Divider thumb
                Box(
                    modifier = Modifier
                        .offset(x = thumbOffsetXDp)
                        .size(26.dp)
                        .align(Alignment.CenterStart)
                        .shadow(4.dp, CircleShape)
                        .clip(CircleShape)
                        .background(AppColors.text)
                )
            }
        }

        // Percentage indicators
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            // Spirit side
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(7.dp)
                        .clip(CircleShape)
                        .background(AppColors.accent)
                )
                Text(
                    // iOS: .appCaption - was 12sp.
                    text = "Spirituose",
                    color = AppColors.textDim,
                    style = de.tipau.promille.AppText.caption
                )
                Text(
                    // iOS: .appCaptionBold (SemiBold, not Bold) - was 12sp Bold.
                    text = "${(spiritFraction * 100).roundToInt()}%",
                    color = AppColors.text,
                    style = de.tipau.promille.AppText.captionBold
                )
            }

            // Mixer side
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp)
            ) {
                Text(
                    // iOS: .appCaptionBold (SemiBold, not Bold) - was 12sp Bold.
                    text = "${100 - (spiritFraction * 100).roundToInt()}%",
                    color = AppColors.text,
                    style = de.tipau.promille.AppText.captionBold
                )
                Text(
                    // iOS: .appCaption - was 12sp.
                    text = "Mixer",
                    color = AppColors.textDim,
                    style = de.tipau.promille.AppText.caption
                )
                Box(
                    modifier = Modifier
                        .size(7.dp)
                        .clip(CircleShape)
                        .background(AppColors.card)
                        .border(1.dp, AppColors.border, CircleShape)
                )
            }
        }

        // Preset buttons
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            ratioPresets.forEach { preset ->
                val isActive = abs(spiritFraction - preset.second) < 0.03
                val presetBgColor by animateColorAsState(
                    targetValue = if (isActive) AppColors.accent.copy(alpha = 0.15f) else AppColors.card,
                    animationSpec = appSpec(tween(150)),
                    label = "presetBg"
                )
                val presetTextColor by animateColorAsState(
                    targetValue = if (isActive) AppColors.accent else AppColors.textDim,
                    animationSpec = appSpec(tween(150)),
                    label = "presetText"
                )
                val presetBorderColor = if (isActive) AppColors.accent else AppColors.border
                val presetBorderWidth = if (isActive) 1.dp else 0.5.dp

                Box(
                    modifier = Modifier
                        .weight(1f)
                        .clip(CircleShape)
                        .background(presetBgColor)
                        .border(presetBorderWidth, presetBorderColor, CircleShape)
                        .clickable {
                            haptics.selection()
                            onSpiritFractionChange(preset.second)
                        }
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = preset.first,
                        color = presetTextColor,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Medium
                    )
                }
            }
        }
    }
}
