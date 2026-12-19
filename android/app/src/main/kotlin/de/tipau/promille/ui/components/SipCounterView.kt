package de.tipau.promille.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import de.tipau.promille.AppColors
import de.tipau.promille.AppSerif
import de.tipau.promille.fixedSp
import androidx.compose.ui.window.Popup
import java.util.Locale
import kotlin.math.roundToInt

/**
 * 1:1 Port of SipCounterView.swift.
 * Floating overlay card replacing bottom controls while sip counting.
 */
@Composable
fun SipCounterView(
    drinkName: String,
    drinkAbv: Double,
    sipCount: Int,
    sipTotalML: Int,
    sipPromille: Double,
    currentSipVolume: Int,
    onAddSip: () -> Unit,
    onRemoveSip: () -> Unit,
    onSipVolumeChange: (Int) -> Unit,
    onCommit: () -> Unit,
    onCancel: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(AppColors.card)
            .border(1.dp, AppColors.border, RoundedCornerShape(20.dp))
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        // Header
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Text(
                    // iOS: .appBodyBold (17sp SemiBold) - was 16sp Bold.
                    text = "Schluck-Zähler",
                    style = de.tipau.promille.AppText.bodyBold,
                    color = AppColors.text
                )
                Text(
                    // iOS: .appCaption - was 12sp.
                    text = "${drinkName}  ${String.format(Locale.GERMANY, "%.1f", drinkAbv)}% vol",
                    style = de.tipau.promille.AppText.caption,
                    color = AppColors.textDim,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }

            AppIconCloseButton(onDismiss = onCancel)
        }

        // Counter
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 8.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(
                text = "$sipCount",
                fontSize = fixedSp(72f),
                fontWeight = FontWeight.ExtraLight,
                fontFamily = AppSerif,
                color = AppColors.text
            )

            Text(
                // iOS: .appCaption - was 12sp.
                text = if (sipCount == 1) "Schluck" else "Schlucke",
                style = de.tipau.promille.AppText.caption,
                color = AppColors.textMuted
            )

            Text(
                text = "${sipTotalML} ml    +${String.format(Locale.GERMANY, "%.2f", sipPromille)} Promille",
                fontSize = 12.sp,
                fontFamily = AppSerif,
                color = AppColors.accent
            )
        }

        // Control Row
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically
        ) {
            // Minus button
            Box(
                modifier = Modifier
                    .size(56.dp)
                    .pressable(scale = 0.92f, onClick = onRemoveSip)
                    .background(AppColors.card, CircleShape)
                    .border(0.5.dp, AppColors.border, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    painter = AppIcons.Minus,
                    contentDescription = "Minus",
                    modifier = Modifier.size(22.dp),
                    tint = AppColors.textDim
                )
            }

            Spacer(modifier = Modifier.width(20.dp))

            // Big tap button
            Box(
                modifier = Modifier
                    .size(90.dp)
                    .pressable(scale = 0.94f, onClick = onAddSip)
                    .background(AppColors.accent, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Filled.Add,
                    contentDescription = "Plus",
                    modifier = Modifier.size(34.dp),
                    tint = Color.White
                )
            }

            Spacer(modifier = Modifier.width(20.dp))

            // Sip size: hold, then slide sideways to change it, like the keyboard's
            // accent picker. 1 ml per 6 dp, 1..100 ml, released value sticks.
            SipVolumeBadge(currentSipVolume = currentSipVolume, onSipVolumeChange = onSipVolumeChange)
        }

        // Commit button
        val commitText = if (sipCount > 0) {
            if (sipCount == 1) "Fertig, 1 Schluck hinzufügen" else "Fertig, $sipCount Schlucke hinzufügen"
        } else {
            "Noch keine Schlucke"
        }

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(14.dp))
                .background(if (sipCount > 0) AppColors.accent else AppColors.background)
                .clickable(
                    enabled = sipCount > 0,
                    onClick = onCommit
                )
                .padding(vertical = 13.dp),
            contentAlignment = Alignment.Center
        ) {
            Text(
                // iOS: .appBodyBold (17sp SemiBold) - was 16sp Bold.
                text = commitText,
                style = de.tipau.promille.AppText.bodyBold,
                color = if (sipCount > 0) Color.White else AppColors.textMuted
            )
        }
    }
}

@Composable
private fun SipVolumeBadge(currentSipVolume: Int, onSipVolumeChange: (Int) -> Unit) {
    val haptics = rememberHapticManager()
    val stepPx = with(LocalDensity.current) { 6.dp.toPx() }
    val popupLiftPx = with(LocalDensity.current) { 68.dp.roundToPx() }
    val latestVolume by rememberUpdatedState(currentSipVolume)
    var adjusting by remember { mutableStateOf(false) }
    var startVolume by remember { mutableIntStateOf(currentSipVolume) }
    var dragX by remember { mutableFloatStateOf(0f) }

    Box {
        Column(
            modifier = Modifier
                .size(56.dp)
                .clip(CircleShape)
                .background(if (adjusting) AppColors.accent.copy(alpha = 0.15f) else AppColors.background)
                .border(1.dp, if (adjusting) AppColors.accent else AppColors.border, CircleShape)
                .pointerInput(Unit) {
                    detectDragGesturesAfterLongPress(
                        onDragStart = {
                            haptics.light()
                            startVolume = latestVolume
                            dragX = 0f
                            adjusting = true
                        },
                        onDrag = { change, amount ->
                            change.consume()
                            dragX += amount.x
                            val v = (startVolume + (dragX / stepPx).roundToInt()).coerceIn(1, 100)
                            if (v != latestVolume) {
                                haptics.selection()
                                onSipVolumeChange(v)
                            }
                        },
                        onDragEnd = { adjusting = false },
                        onDragCancel = { adjusting = false }
                    )
                }
                .semantics { contentDescription = "Schluckgröße $currentSipVolume ml, gedrückt halten und wischen zum Ändern" },
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Text(
                text = "$currentSipVolume",
                fontSize = 16.sp,
                fontWeight = FontWeight.SemiBold,
                fontFamily = AppSerif,
                color = if (adjusting) AppColors.accent else AppColors.textDim
            )
            Text(
                text = "ml",
                fontSize = 10.sp,
                color = AppColors.textMuted
            )
        }

        // Anchored to the badge's right edge so it never runs off screen.
        if (adjusting) {
            Popup(alignment = Alignment.BottomEnd, offset = IntOffset(0, -popupLiftPx)) {
                Column(
                    modifier = Modifier
                        .width(168.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(AppColors.card)
                        .border(0.5.dp, AppColors.border, RoundedCornerShape(14.dp))
                        .padding(horizontal = 14.dp, vertical = 10.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(painter = AppIcons.ChevronLeft, contentDescription = null, tint = AppColors.textMuted, modifier = Modifier.size(12.dp))
                        Text(
                            text = "$currentSipVolume ml",
                            fontSize = 20.sp,
                            fontWeight = FontWeight.SemiBold,
                            fontFamily = AppSerif,
                            color = AppColors.text,
                            modifier = Modifier.padding(horizontal = 10.dp)
                        )
                        Icon(painter = AppIcons.ChevronRight, contentDescription = null, tint = AppColors.textMuted, modifier = Modifier.size(12.dp))
                    }
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(4.dp)
                            .clip(CircleShape)
                            .background(AppColors.border)
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth((currentSipVolume - 1) / 99f)
                                .height(4.dp)
                                .background(AppColors.accent)
                        )
                    }
                }
            }
        }
    }
}
