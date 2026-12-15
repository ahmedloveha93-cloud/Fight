# Fight — Phase 3C Vertical Slice Asset Manifest

All 3D geometry, PBR materials, and surface decals in `vertical_slice_substation.tscn` and `vertical_slice_world.tscn` are real, commercial-safe **CC0 1.0 Universal** assets sourced from **Poly Haven** and **ambientCG** (plus metric-scaled architectural slabs/cables/tie-rods bound directly to those CC0 ambientCG PBR textures). Zero `PrimitiveMesh` placeholders are used.

---

## 1. Poly Haven 3D Models (33 Kits — All `CC0 1.0`)

| Kit Folder | Active `.gltf` Variants Used | Source URL | License |
|---|---|---|---|
| `Barrel_01` | `Barrel_01_1k.gltf` | https://polyhaven.com/a/Barrel_01 | CC0 1.0 |
| `barrel_03` | `barrel_03_1k.gltf` | https://polyhaven.com/a/barrel_03 | CC0 1.0 |
| `concrete_road_barrier` | `concrete_road_barrier_1k.gltf` | https://polyhaven.com/a/concrete_road_barrier | CC0 1.0 |
| `concrete_road_barrier_02` | `concrete_road_barrier_02_1k.gltf` | https://polyhaven.com/a/concrete_road_barrier_02 | CC0 1.0 |
| `covered_car` | `covered_car_1k.gltf` | https://polyhaven.com/a/covered_car | CC0 1.0 |
| `exterior_aircon_unit` | `exterior_aircon_unit_02.gltf` | https://polyhaven.com/a/exterior_aircon_unit | CC0 1.0 |
| `fire_hydrant` | `fire_hydrant_aged.gltf` | https://polyhaven.com/a/fire_hydrant | CC0 1.0 |
| `flood_lights` | `floodlight_double_stand.gltf`, `floodlight_single_stand.gltf`, `floodlight_wall_mount.gltf` | https://polyhaven.com/a/flood_lights | CC0 1.0 |
| `hand_truck` *(NEW)* | `hand_truck_1k.gltf` | https://polyhaven.com/a/hand_truck | CC0 1.0 |
| `industrial_caged_sconce` *(NEW)* | `industrial_caged_sconce_a.gltf` | https://polyhaven.com/a/industrial_caged_sconce | CC0 1.0 |
| `korean_fire_extinguisher_01` *(NEW)* | `korean_fire_extinguisher_01_1k.gltf` | https://polyhaven.com/a/korean_fire_extinguisher_01 | CC0 1.0 |
| `metal_jerrycan_green` | `metal_jerrycan_green_1k.gltf` | https://polyhaven.com/a/metal_jerrycan_green | CC0 1.0 |
| `modular_airduct_rectangular_01` | `airduct_drop.gltf`, `airduct_roof_bent.gltf`, `airduct_straight_2m.gltf` | https://polyhaven.com/a/modular_airduct_rectangular_01 | CC0 1.0 |
| `modular_chainlink_fence` | `fence_corner.gltf`, `fence_gate.gltf`, `fence_panel_double.gltf`, `fence_post.gltf` | https://polyhaven.com/a/modular_chainlink_fence | CC0 1.0 |
| `modular_electricity_poles` | `power_pole_b.gltf`, `power_pole_transformer_a.gltf`, `power_pole_transformer_b.gltf` | https://polyhaven.com/a/modular_electricity_poles | CC0 1.0 |
| `modular_factory_facade` | `facade_wall_door.gltf`, `facade_wall_garage.gltf`, `facade_wall_plain_3m.gltf`, `facade_wall_plain_8m.gltf`, `facade_wall_window.gltf` | https://polyhaven.com/a/modular_factory_facade | CC0 1.0 |
| `modular_fire_escape` | `fire_escape_ladder.gltf` | https://polyhaven.com/a/modular_fire_escape | CC0 1.0 |
| `modular_industrial_pipes_01` | `pipe_bend_90.gltf`, `pipe_straight_2m.gltf`, `pipe_tee.gltf` | https://polyhaven.com/a/modular_industrial_pipes_01 | CC0 1.0 |
| `old_military_compressor` | `old_military_compressor_1k.gltf` | https://polyhaven.com/a/old_military_compressor | CC0 1.0 |
| `old_tyre` | `old_tyre_1k.gltf` | https://polyhaven.com/a/old_tyre | CC0 1.0 |
| `portable_generator` | `portable_generator_1k.gltf` | https://polyhaven.com/a/portable_generator | CC0 1.0 |
| `power_box_01` | `power_box_01_1k.gltf` | https://polyhaven.com/a/power_box_01 | CC0 1.0 |
| `propane_tank` | `propane_tank_1k.gltf` | https://polyhaven.com/a/propane_tank | CC0 1.0 |
| `rollershutter_window_01` | `rollershutter_window_01_1k.gltf` | https://polyhaven.com/a/rollershutter_window_01 | CC0 1.0 |
| `security_camera_01` | `security_camera_01_1k.gltf` | https://polyhaven.com/a/security_camera_01 | CC0 1.0 |
| `security_light` | `security_light_1k.gltf` | https://polyhaven.com/a/security_light | CC0 1.0 |
| `street_lamp_01` | `street_lamp_01_1k.gltf` | https://polyhaven.com/a/street_lamp_01 | CC0 1.0 |
| `trashbag` | `trashbag_1k.gltf` | https://polyhaven.com/a/trashbag | CC0 1.0 |
| `utility_box_01` | `utility_box_01_1k.gltf` | https://polyhaven.com/a/utility_box_01 | CC0 1.0 |
| `utility_box_02` | `utility_box_02_1k.gltf` | https://polyhaven.com/a/utility_box_02 | CC0 1.0 |
| `water_manhole_cover` | `water_manhole_cover_1k.gltf` | https://polyhaven.com/a/water_manhole_cover | CC0 1.0 |
| `weed_plant_02` *(NEW)* | `weed_clump_b.gltf`, `weed_clump_c.gltf` | https://polyhaven.com/a/weed_plant_02 | CC0 1.0 |
| `wooden_military_crate` | `wooden_military_crate.gltf` | https://polyhaven.com/a/wooden_military_crate | CC0 1.0 |

### Optimization & Cleanup Notes
- Multi-node Poly Haven glTFs (`power_pole_*`, `fire_hydrant_aged`, `wooden_military_crate`, `floodlight_*`, `facade_wall_{garage,door}`) were consolidated by material into single-node glTFs with `0.00000m` bounding-box drift.
- Over-tessellated LOD0 Poly Haven props (chainlink fence posts/corners/gate, compressor, concrete barriers, fire hydrant, crates, street lamps, generator, power poles, small clutter) were optimized via UV/seam-preserving Quadric Error Metric (QEM) simplification, cutting total scene triangle load from `~1.37M` down to `~694K` while preserving silhouettes, UVs, and surface materials.
- Multi-piece `.bin` files were cleanly re-packed to strip `~9.7 MB` of unreferenced sub-mesh bytes, and small clutter prop textures (`< 0.8m` footprint) were capped at `512x512` for Mali-G71 VRAM headroom while preserving `1024x1024` for all architectural, road, terrain, vehicle, and decal textures.
- Major floor/terrain/apron surfaces (`ground_terrain_36m`, `asphalt_road_36m`, `concrete_pad_*`, `substation_roof_deck`, `concrete_curb_long`) include baked `COLOR_0` spatial weathering gradients to break UV grid repetition without extra shader passes.
- Zero unreferenced `.gltf`, `.bin`, or texture files remain on disk.

---

## 2. ambientCG PBR & Decal Texture Sets (10 Sets — All `CC0 1.0`)

### Structural & Terrain PBR Sets (`godot_project/assets/textures/pbr/`)
| Material ID | Maps Used | Target Surfaces | Source URL | License |
|---|---|---|---|---|
| `Concrete034` | Color + ARM + NormalGL | Concrete plinths & road curbs (`concrete_pad_equipment`, `concrete_curb_long`) | https://ambientcg.com/view?id=Concrete034 | CC0 1.0 |
| `Concrete046` | Color + ARM + NormalGL | Substation apron slab (`concrete_pad_substation`) | https://ambientcg.com/view?id=Concrete046 | CC0 1.0 |
| `CorrugatedSteel005` | Color + ARM + NormalGL | Front garage canopy awning (`steel_canopy_awning`) | https://ambientcg.com/view?id=CorrugatedSteel005 | CC0 1.0 |
| `Ground108` | Color + ARM + NormalGL | Outer dirt/gravel compound terrain (`ground_terrain_36m`) | https://ambientcg.com/view?id=Ground108 | CC0 1.0 |
| `Metal064` | Color + ARM + NormalGL | Roof deck, tie-rods, pipe stanchions (`substation_roof_deck`, `canopy_tie_rod`, `pipe_stanchion_support`) | https://ambientcg.com/view?id=Metal064 | CC0 1.0 |
| `Road012A` | Color + ARM + NormalGL | Main 36m industrial asphalt road (`asphalt_road_36m`) | https://ambientcg.com/view?id=Road012A | CC0 1.0 |

### Surface Decal Sets (`godot_project/assets/textures/decals/` — NEW)
| Decal ID | Maps Used | Target Decal glTFs | Source URL | License |
|---|---|---|---|---|
| `AsphaltDamage001` | RGBA (Color+Opacity) + NormalGL | `decal_asphalt_crack_patch.gltf` | https://ambientcg.com/view?id=AsphaltDamage001 | CC0 1.0 |
| `Leaking013C` | RGBA + NormalGL | `decal_wall_leak_stain.gltf`, `decal_ground_oil_stain.gltf` | https://ambientcg.com/view?id=Leaking013C | CC0 1.0 |
| `RoadLines029C` | RGBA (Color+Opacity) + NormalGL | `decal_road_hazard_stripe.gltf` | https://ambientcg.com/view?id=RoadLines029C | CC0 1.0 |
| `TireTracks001` | RGBA (Color+AO) + NormalGL | `decal_tire_tracks_long.gltf` | https://ambientcg.com/view?id=TireTracks001 | CC0 1.0 |

---

## 3. Metric Architectural & Surface glTF Assets (Zero `PrimitiveMesh`)

- **Ground & Structural Slabs (`godot_project/assets/models/surfaces/`):**
  - `ground_terrain_36m.gltf`, `asphalt_road_36m.gltf`, `concrete_pad_substation.gltf`, `concrete_pad_equipment.gltf`, `concrete_curb_long.gltf`, `substation_roof_deck.gltf`, `steel_canopy_awning.gltf`
- **Structural Connectors & Cables (`godot_project/assets/models/surfaces/` — NEW):**
  - `canopy_tie_rod.gltf` — Diagonal steel tie-rods anchoring `FrontGarageCanopy` to wall fascia below roof cornice (`Y=+0.50m`)
  - `pipe_stanchion_support.gltf` — Pedestal steel saddle (`0.86m` tall) supporting `PipeRunA`
  - `cable_catenary_5m.gltf`, `cable_catenary_15m.gltf` — Three-conductor sagging overhead catenary spans linking `PowerPoleRoadside -> PowerPoleTransformerA -> PowerPoleTransformerB`
  - `field_power_cable_run.gltf` — Continuous ground cable linking `PortableGenerator` through the yard gate to `WorkFloodlightDouble`
- **Surface Decal Meshes (`godot_project/assets/models/decals/` — NEW):**
  - `decal_tire_tracks_long.gltf`, `decal_asphalt_crack_patch.gltf`, `decal_road_hazard_stripe.gltf`, `decal_wall_leak_stain.gltf`, `decal_ground_oil_stain.gltf`
