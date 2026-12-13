---
name: android-game-specialist
description: Build and review Godot games for Android. Use when implementing touch input, responsive layouts, lifecycle handling, performance work, APK/AAB exports, or device compatibility checks.
---

# Android Game Specialist

- Design for touch first: use device-aware thresholds, large enough targets, visible focus states, and alternate actions for essential operations.
- Respect portrait and landscape safe areas, cutouts, navigation bars, keyboard/IME changes, and the project’s logical viewport. Test narrow and tall aspect ratios.
- Handle pause/resume, focus loss, window close, process suspension, and restoration of active local state through the project’s persistence layer.
- Keep rules independent from collision/rendering code. Avoid per-frame allocations and unbounded node creation; profile before optimizing.
- Verify the installed Godot version, export templates, Android SDK platform/build-tools, Java/JDK, ADB, and export presets before making mobile claims.
- Use the project’s debug APK preset for installation testing and the release AAB preset only with external signing material. Never put keystore paths or passwords in source or chat.
- Report desktop, emulator, and physical-device results separately. Do not claim stable FPS, TalkBack support, battery behavior, or Play readiness without the corresponding test.
