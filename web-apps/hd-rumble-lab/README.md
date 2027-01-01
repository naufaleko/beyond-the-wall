# Beyond the Wall - HD Rumble Lab

Lightweight localhost web app for testing combat, survival, and monster haptic presets on a Samsung Galaxy S10+ (direct touch on phone + live PC-to-phone WebSocket sync).

## Quick Start (PC)

```powershell
node web-apps/hd-rumble-lab/server.mjs
```

Or use the launcher script (auto-runs `adb reverse` if Samsung S10+ is connected via USB with USB Debugging enabled):

```powershell
powershell -ExecutionPolicy Bypass -File web-apps/hd-rumble-lab/start-lab.ps1
```

Open `http://localhost:4173` on your PC browser.

## Connect Samsung Galaxy S10+

### Option A: USB Cable (Recommended, Zero SSL Issues)
1. Enable USB Debugging on Samsung S10+ and connect to PC.
2. Run:
   ```powershell
   adb reverse tcp:4173 tcp:4173
   ```
3. Open Chrome on Samsung S10+ and navigate to `http://localhost:4173`.
4. Tap **Arm S10+ haptics** once so Chrome unlocks `navigator.vibrate()`.

### Option B: Same Wi-Fi LAN
1. Open the `LAN URL` printed in the terminal (for example `http://192.168.1.10:4173`) on Samsung S10+ Chrome.
2. Note: Some mobile browsers require a secure context (`localhost` or HTTPS) for `navigator.vibrate()`. If Wi-Fi HTTP does not vibrate, use Option A (`adb reverse`).

## Notes on Web Vibration API
Standard browser `navigator.vibrate()` supports millisecond on/off patterns rather than native Android amplitude envelopes. HD textures are simulated with PWM micro-pulses (for example `16ms on / 12ms off` bursts for metallic sword clash vs long `95-130ms` pulses for heavy impacts and monster roars).
