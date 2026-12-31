# Barcode Scanner Flashlight Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A flashlight toggle in the barcode scanner so codes can be scanned in the dark.

**Architecture:** The SwiftUI overlay of `BarcodeScannerView` gets a torch button that sets `torchMode` on `AVCaptureDevice.default(for: .video)`, the same device the capture session uses. The UIKit controller turns the torch off on detection and on disappear.

**Tech Stack:** SwiftUI, AVFoundation (iOS 18).

**Spec:** `docs/superpowers/specs/2026-12-31-scanner-torch-design.md`

## Global Constraints

- German UI strings; no em-dashes; theme tokens for colors where the scanner does not already use plain white on camera.
- No XCTest target exists; verification is `swift -frontend -parse` locally, then the `build-ipa.yml` CI build (compile + selfcheck).
- Keep line endings of the file (LF in the index).

## Review Focus

- Device without torch (iPad, simulator): no button, no crash on `lockForConfiguration`.
- Torch on, code detected: light goes off before the product sheet appears.
- Torch on, scanner closed with X or swipe-down: light goes off.
- Camera access denied: denied layer shows no torch button.
- Rapid double tap: state and hardware stay in step (toggle reads the device, not only the flag).

---

### Task 1: Torch toggle in BarcodeScannerView

**Files:**
- Modify: `Alcoholtracker/Views/QuickAdd/BarcodeScannerView.swift`

**Interfaces:**
- Produces: `nonisolated enum ScannerTorch { static var isAvailable: Bool; static func set(_ on: Bool) }` (file-private helper is fine), `@State private var torchOn = false` in `BarcodeScannerView`.

- [ ] **Step 1: Add `ScannerTorch` helper** wrapping `AVCaptureDevice.default(for: .video)`: `isAvailable` = `hasTorch && isTorchAvailable`; `set(_:)` locks configuration and sets `.on`/`.off`, no-op without torch.
- [ ] **Step 2: Camera layer top bar** becomes `HStack { torchButton (if ScannerTorch.isAvailable); Spacer(); closeButton }`. `torchButton` image `flashlight.on.fill` / `flashlight.off.fill`, same 28 pt / white / shadow / 20 pt padding as `closeButton`, `.sensoryFeedback(.selection, trigger: torchOn)`, accessibility label "Taschenlampe an" / "Taschenlampe aus".
- [ ] **Step 3: Turn off** in `BarcodeScannerViewController.metadataOutput` before `onBarcodeDetected` and in `viewWillDisappear` (`ScannerTorch.set(false)`), and reset `torchOn` in the SwiftUI view's `.onDisappear`.
- [ ] **Step 4: Verify**
  Run: `swift -frontend -parse Alcoholtracker/Views/QuickAdd/BarcodeScannerView.swift`
  Expected: no output, exit 0. Then `git ls-files --eol` shows `i/lf` for the file.
- [ ] **Step 5: Commit** `feat(ios): flashlight toggle in the barcode scanner`.
