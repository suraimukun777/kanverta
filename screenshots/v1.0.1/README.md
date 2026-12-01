# App Store screenshots — 1.0.1

`iphone-ja` / `iphone-en` (1320×2868, 6.9") and `ipad-ja` / `ipad-en` (2064×2752, 13").
The camera slide (01) is drawn, not captured (the simulator has no camera): `tools/make_scan.py` draws a price card scene with the overlay of `CameraFullScreenView`, and `tools/compose_scan.py` puts it on the slide with the result bubble (€4.80 → ¥834 / $5.23, rates of 2026-12-01).

Recreate:
1. `tools/capture.sh <sim id> <ja|en> 0 <raw dir>` — app screens via `ScreenshotUITests.testCaptureStoreScreenshots`
2. `tools/capw.sh <sim id> <ja|en> <dir>` — widget previews cropped from the widget gallery (`testCaptureWidgets`)
3. `python3 tools/make_scan.py <shot png> <ja|en> <WxH> <scale 3|2>` then `tools/compose_scan.py <shot png> <out png> <ja|en> <WxH> <result>`
4. `python3 tools/compose.py <raw dir> <out dir> <ja|en> <WxH>` and `tools/compose_widgets.py <widget dir> <out png> <ja|en> <WxH>`

The scripts were written for a scratch directory; adjust the paths at the top before reuse.
Simulators: iPhone 16 Pro Max (iOS 18.6) and iPad Pro 13-inch M4 (iOS 18.6).
