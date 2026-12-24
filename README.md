# Roblox FPS Optimizer

Client-side Luau visual optimizer intended for Roblox on Android.

## Current version

- Source: [src/RobloxFPSOptimizer.client.lua](src/RobloxFPSOptimizer.client.lua)
- Version: V10 — Delta / Android client-side optimizer
- Target: Android; compatibility with third-party executors is not guaranteed.

## V10 features

- Live FPS, average FPS, frame-time, memory, and ping display where supported.
- Adaptive mode that reduces visual load when measured FPS is low.
- Manual EXTREME / BALANCED / QUALITY tiers.
- Batched Workspace scanning to reduce startup spikes.
- Optional client-side reduction of shadows, particles, trails, beams, post effects, textures, and material detail.
- Terrain decoration and water-effect reductions where the corresponding properties are supported.
- Applied-change and scanned-object counters to show whether optimization settings took effect.
- Mobile-friendly panel with boost, auto, and graphics-mode controls.
- Cleanup routine that attempts to restore modified local visual properties.

## Run with Delta

If you choose to use a third-party executor, the raw source URL is:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/src/RobloxFPSOptimizer.client.lua"))()
```

Run only in experiences where custom client scripts are permitted.

## Limitations

This is a client-side visual optimizer. It cannot overclock the Android CPU/GPU, cool the device, fix server-side lag, improve network routing, or guarantee a specific FPS. Some Roblox properties, statistics, and graphics-quality APIs may be unavailable, restricted, or changed by Roblox or the executor. The script uses protected property access for optional settings, but this is not a guarantee of executor compatibility.

Reducing textures and material detail can noticeably change the game's appearance. Turn Boost off to attempt to restore the original local visual properties.

## Safety

Delta is an unofficial third-party executor. Use it at your own risk and consider Roblox's rules and account-policy implications. This project does not provide anti-cheat bypasses or server-side exploits.
