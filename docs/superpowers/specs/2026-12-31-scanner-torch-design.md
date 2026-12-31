# Barcode scanner flashlight (QoL for parties)

**Why:** The app is used at parties: dark, loud, one hand, often tipsy. In the
dark the barcode scanner cannot read a code, and it has no light. Quality of
life here means removing that obstacle in the moment it happens.

**Goal:** a flashlight toggle in the scanner. **Non-goals:** automatic light
on darkness detection (unreliable, can dazzle), restyling the scanner.
**Anti-goal:** a light that stays on after the scanner is gone.

**Approaches considered**
- Button in the SwiftUI overlay that toggles the torch of the capture device
  (picked: small, same device the session uses, no new state in the
  UIKit controller beyond turning it off).
- Auto torch from camera exposure/ISO: rejected, guesses wrong and blinds.
- Brightening the screen as fill light: rejected, does not light a barcode
  held away from the screen.

**Design (approved in conversation)**
- Torch button top left in the camera layer, mirroring the close button top
  right; `flashlight.off.fill` / `flashlight.on.fill`, light haptic on toggle.
- Hidden when the device has no torch (`hasTorch`).
- The torch turns off when a code is detected and when the scanner
  disappears (`viewWillDisappear`), whatever the button state.
- German accessibility label: "Taschenlampe an" / "Taschenlampe aus".

**Left to the builder:** exact padding and shadow to match the close button.
