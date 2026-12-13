# Survival Phase 1 — Godot 4.3 Android Prototype

Phase 1 foundation for a 3D third-person survival game targeting Android (**Godot 4.3-stable**, Mobile renderer, Landscape orientation).  
This phase covers **only** the player controller, third-person camera, multitouch virtual controls, desktop test controls, and a primitive 3D test environment.

---

## Repository Structure

### 1. `godot_project/` — The Actual Godot 4.3 Game Project
```text
godot_project/
├── project.godot
├── export_presets.cfg
├── icon.svg
├── scenes/
│   ├── main/test_world.tscn
│   ├── player/player.tscn
│   ├── camera/third_person_camera.tscn
│   └── ui/touch_controls.tscn
├── scripts/
│   ├── main/test_world.gd
│   ├── player/player_controller.gd
│   ├── camera/third_person_camera.gd
│   └── ui/
│       ├── touch_controls.gd
│       └── virtual_joystick.gd
├── assets/.gitkeep
└── tests/.gitkeep
```

### 2. Root Android Studio / Kotlin Compose Files (`app/`, `build.gradle.kts`, `settings.gradle.kts`, etc.)
- The Gradle/Kotlin/Jetpack Compose project at the repository root is the **host AI Studio workspace template** ("Hello Android" stub).
- **It is NOT an Android build or wrapper of the Godot game.**
- Core workspace build files (`build.gradle.kts`, `app/build.gradle.kts`, `settings.gradle.kts`, `app/src/main/AndroidManifest.xml`, `debug.keystore.base64`, `metadata.json`) are retained solely for workspace compatibility; unused example test stubs were removed.

---

## Opening & Running in Godot Editor

1. Install **Godot 4.3-stable** (Standard / GDScript edition).
2. Open the **Godot Project Manager**, click **Import**, and select `godot_project/project.godot`.
3. Click **Import & Edit**, then press **F5** (Play) to run `res://scenes/main/test_world.tscn`.

### Desktop Test Controls
- **W / A / S / D**: Walk (`2.5` m/s) relative to the camera's horizontal direction.
- **Shift + W / A / S / D**: Run (`5.5` m/s).
- **Right Mouse Button + Drag**: Orbit the camera smoothly.

### Android Touch Controls
- **Left Half of Screen**: Floating virtual joystick appears at initial touch origin, tracks within `max_radius`, applies `dead_zone`, and scales speed smoothly from walk (`2.5` m/s) to run (`5.5` m/s).
- **Right Half of Screen**: Drag to orbit the camera.
- **Multitouch Isolation**: Tracked by `InputEventScreenTouch.index` and `InputEventScreenDrag.index`. Releasing one finger or dragging a finger across the center line does not affect or transfer the other finger's control.

---

## Configuring Android Export in Godot 4.3

The preset in `godot_project/export_presets.cfg` prepares the project-level Android options (`arm64-v8a`, immersive mode, `com.survivalphase1.prototype`) without machine-specific paths or private signing keys. Before exporting an APK/AAB locally, configure the following on your machine:

1. **Install Godot Export Templates:**
   - In Godot Editor: **Editor → Manage Export Templates → Download and Install** for **4.3-stable**.
2. **Install Java & Android SDK:**
   - Install **OpenJDK 17**.
   - Install **Android SDK** (Platform API 34+, Build-Tools, and Platform-Tools `adb`) via Android Studio SDK Manager or `sdkmanager`.
   - Ensure you have a local `debug.keystore` for debug builds.
3. **Set Machine-Specific Editor Paths:**
   - In Godot Editor: **Editor → Editor Settings → Export → Android**:
     - **Java SDK Path** → path to JDK 17.
     - **Android SDK Path** → path to your Android SDK folder.
     - **Debug Keystore** → path to your local `debug.keystore` (with user/password).
4. **Release Signing (for release builds):**
   - In **Project → Export → Android**, set your local **Keystore → Release**, **Release User**, and **Release Password** (do not commit credentials).

---

## Testing on a Physical Android Device

1. Enable **Developer Options** and **USB Debugging** on the Android device and connect it via USB (`adb devices` should show `device`).
2. Either click the **Android Deploy / Remote Debug** button in Godot Editor's top-right toolbar, or export a debug APK (**Project → Export → Android → Export Project...**) and install it with:
   ```bash
   adb install -r survival_phase1.apk
   ```

---

## Automated Cloud Build (GitHub Actions)

A workflow is included at `.github/workflows/build-godot-android-apk.yml` to build and verify a Debug APK using **Godot 4.3-stable**, **OpenJDK 17**, **Android SDK (API 34)**, and **Godot 4.3 Export Templates**:

1. Push/sync this repository to GitHub (`main` or `master`) or trigger **Actions → Build Godot 4.3 Android Debug APK → Run workflow**.
2. Once the workflow completes, download the `survival-phase1-debug-apk` artifact from the workflow run summary.
3. Extract `survival-phase1-debug.apk` and install it on your Android 10 device (`arm64-v8a`).

---

## Review vs. Engine Verification Status

- **Textual / static review only (human/agent code inspection):**
  - Reviewed file structure, GDScript 4.3 API usage, `.tscn` resource counts/node paths, `SpringArm3D` / `Camera3D` hierarchy, `CharacterBody3D` movement logic, multitouch index isolation, and Mobile renderer settings tuned for mid-range devices such as Samsung Galaxy A7 (2018) (`arm64-v8a`, `msaa_3d=0`, `directional_shadow/size=1024`).
- **Not verified by Godot Engine, GitHub Actions runner, or Android runtime:**
  - Godot 4.3 Editor / CLI, GitHub Actions, Android APK export, and physical Android 10 testing have **not** been executed in this environment (Godot Engine, Export Templates, outbound GitHub push, and an Android device/ADB are not present in this container).
