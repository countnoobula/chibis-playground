# Scene Builder collections

## First Steps palette

The checked-in Scene Builder palette lists First Steps scenery in these collections:

- **Stones & Moss** contains the three approved Moss Boulder and three Moss Mound variants.
- **Flowers** contains 14 imported bloom and petal scenes from Valley Flora, Valley Understory, Valley Lotus, and the woodland forest kit.
- **Plants & Leaves** contains 9 groundcover, shrub, grass, and leaf scenes. Autumn Leaf Bridge and Lotus Step are larger scenery pieces; place and align them deliberately.
- **Strawberries** contains four decorative strawberry models. These are scenery items, separate from the collectible strawberry.
- **Gameplay** contains the balance-beam preview item, which instantiates the shared [balance-beam scene](../../features/stations/balance_beam/parkour_balance_beam.tscn) at runtime.
- **Gameplay** includes the [Tree Growth Garden](../../levels/rooftop_gym/fixtures/tree_growth_garden/tree_growth_garden.tscn) review fixture. Open it as the current scene to focus any of eight species, sample the 0-, 45-, and 120-second shapes, or replay the selected tree’s gold shower. The fixture uses its own in-memory world clock and is omitted from the Windows Desktop and Android resource packs.
- **Procedural Trees** contains one collidable entry for each approved species, backed by its seed-11 mature native mesh. The eight small [species scenes](../../features/trees/procedural/species/) inherit the shared base scene and override only its baked mesh.
- The eight approved imported tree references remain under [`assets/environment/woodland/valley_trees/approved/`](../../assets/environment/woodland/valley_trees/approved/) for authoring presets and source-side comparisons. They are excluded from the Windows Desktop and Android resource packs.

## Water palette

- **Still Water** contains the shared [WaterBody3D scene](../../features/water/water_body_3d.tscn), with a level outline and no directional current. Use the Water Placement dock to draw flowing rivers.
- **Rooftop Pool** contains the [Rooftop Pool Fixture](../../levels/rooftop_gym/stations/chibi_pool.tscn). Place it in an empty/open area: it builds its own basin and collision and does not cut or edit the host deck. Its `fit_existing_deck` option is off for standalone placement; the shipped Rooftop Gym pool keeps that option on for its authored deck opening.

Vegetation, strawberries, and trees keep their authored scale and receive a random yaw from 0 to 360 degrees when placed. Vertical offsets and random scaling are disabled. The leaf bridge and lotus step keep their authored orientation so they can be positioned to fit the terrain.

In First Steps play, the moss boulder and mound variants, rooted flowers, and soft groundcover respond to wind and Chibi’s nearby movement. Collidable moss boulders also respond to supported feet and climbing grips. Place stem bases and moss rims at the surface so the jiggle reads as movement from an anchored prop. [Interactive Meadow authoring](../../levels/first_steps/terrain/README.md#painting-interactive-meadow)

If the collection changes, use **Reload all items** in the Scene Builder dock. Placement uses generated collision surfaces; on Terrain3D, generate or rebuild terrain collision in the editor after sculpting before placing props.

Use the entry scene in `features/stations/` or `features/items/` when adding a reusable gameplay item. The collection owns the palette entry. Each level owns its placement and instance settings.

## First Steps mixed grove authoring

Open [the mixed grove](../../levels/first_steps/chunks/colony_clearing/first_steps_mixed_grove.tscn) directly as the current scene. Select its `FirstStepsMixedGrove` root, then use **Procedural Trees** in Scene Builder to add any of the eight shared species as a direct child. Move and rotate the instances with the usual editor tools, enable **Use First Steps Breeze** for each Valley tree, and save the scene. That option defaults off for standalone previews; enable it here so the trees share the Valley's ambient breeze. Trees stay as regular instances of the shared species scenes, so the authored grove can be edited one tree at a time and uses the same tree features as gameplay plantings.

The grove root's editor helper temporarily loads a locked Valley terrain context only while this scene is open as the editor root. The unowned preview is not saved into the grove or used in play. Review the streamed grove from the Atlas through the normal First Steps route.

## Balance rope

Open **Draw Balance Rope** at the top of Scene Builder. Click a floor or terrain surface to start a new post. Hover over an existing Balance Rope Post to highlight it in gold, then click to reuse that node. You can place standalone posts from **First Steps → Gameplay → Balance Rope Post**.

- Move the pointer to preview the span and its turn. A red preview gives the reason a span cannot be placed. Keep the posts upright and leave room to approach the rope on both ends.
- **Click** commits and finishes. **Ctrl+click** commits and starts the next span at the end post. You can snap either end of a span to an existing post.
- **Esc** clears the preview. Undo and redo work one span at a time. Moving a connected post redraws the rope and updates its walkable path.

Draw open routes with two spans at most through a post. Save the scene to keep the post links. The same [Balance Rope scene](../../features/stations/balance_rope/balance_rope.tscn) is used in the Rooftop Gym.

## Procedural tree authoring

Place a species from **Procedural Trees** or open a disposable scene with a `ProceduralTree3D` instance. Select its root in the Scene tree and use the Inspector's **Procedural Tree Authoring** section. It exposes **Species**, integer **Seed**, and **Stage** (Sapling, Young, or Mature), followed by a read-only **Baked Result Preview**. Use **Bake Mesh** to validate or generate a native `ArrayMesh` at `features/trees/procedural/baked/<species>_<seed>_<stage>.res`; the result appears in the preview, a valid existing bake is reused, and an invalid file at that path is not overwritten. Baking does not change the selected tree. Use **Apply Mesh** to assign the previewed bake to the selected instance through editor undo and redo. Applying also resets Birch age preview to **Use Baked Mesh**. Save the scene to keep that instance override.

Season and wind previews remain on the tree's own Inspector properties. They update the placed instance while keeping shared baked mesh data unchanged. The editor authoring plugin is not a runtime dependency; gameplay uses the shared tree scene and script with native mesh bakes.

The shared [procedural tree base scene](../../features/trees/procedural/procedural_tree.tscn) keeps its seed-29 Birch default bake for inherited scenes. It is a shared feature default, not a separate Gameplay palette item. The Garden's scene, controller, and ordered review roster are editor-only; the species growth definitions, seed items, native meshes, and maturity effect remain available to gameplay.

To publish another reusable variant, save a small inherited entry under `features/trees/procedural/species/` with only its `baked_mesh` override. Add its display name and stable scene UID to **Procedural Trees** in `collection_names.tres` and `scene_builder_database.tres`. Keep the entry at authored scale with yaw-only random rotation and zero vertical offset, as for the existing eight species.
