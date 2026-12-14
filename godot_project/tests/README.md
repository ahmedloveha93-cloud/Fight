# Godot 4.3 Automated Test & Performance System

Zero paid plugins, pure GDScript (`Godot 4.3-stable`).

## 1. Run Unit & Integration Tests Locally (One Command)

From the repository root:

```bash
godot --headless --path godot_project -s res://tests/run_tests.gd
```

- Exits with `0` when all automated checks pass, or non-zero (`1`) if any test fails.
- Writes reports to:
  - `godot_project/tests/reports/test_report.txt` (human-readable summary + details)
  - `godot_project/tests/reports/test_report.json` (structured report)

## 2. Run Standalone Performance Benchmark

Headless CI/CPU check (3 seconds, auto-quit):

```bash
godot --headless --path godot_project res://tests/performance/perf_benchmark.tscn -- --duration=3 --auto-quit
```

Visual benchmark on desktop/device (10 seconds):

```bash
godot --path godot_project res://tests/performance/perf_benchmark.tscn -- --duration=10 --auto-quit
```

- Measures average FPS, min FPS, average frame time, max frame time, frames exceeding `33.33 ms` (30 FPS target), and stalls (`> 250 ms`).
- Writes reports to:
  - `godot_project/tests/reports/perf_report.txt`
  - `godot_project/tests/reports/perf_report.json`

## 3. Clear Separation of Verification Tiers

1. **Code & Scene Integrity:** GDScript syntax/resource loading and `.tscn` validity.
2. **Headless 3D Simulation:** `CharacterBody3D` gravity, walk/run speed curve, `WallNorth` collision, `SpringArm3D` retraction, and multitouch index ownership.
3. **Android APK Build & Signing:** Godot `--export-debug "Android"`, internal asset checks, and `apksigner verify`.
4. **Physical Android Device Only (Cannot be verified in CI):** Real Mali-G71 MP2 GPU rendering/smoothness, thermal throttling, battery drain, physical multitouch ergonomics, and 5–10 minute sustained stability.

## 4. Strict Failure Rules & Headless `mesh_get_surface_count` Note

- Only explicit `PASSED` results with valid names count as passed; empty dictionaries, `null`, `UNKNOWN`, or any non-`PASSED` status immediately fail the test suite with exit code `1`.
- Godot 4.3 `--headless` uses the Dummy rendering server (`servers/rendering/dummy/storage/mesh_storage.h`), which can log `ERROR: Parameter "m" is null. at: mesh_get_surface_count` when tearing down `MeshInstance3D` nodes.
- All scene `MeshInstance3D` and `Material` resources in `player.tscn` and `test_world.tscn` are explicitly validated as non-null by `run_tests.gd`, and CI only isolates that exact Dummy-driver message while failing on all other `ERROR:` lines.
