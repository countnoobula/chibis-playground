# Scene Builder collections

## First Steps palette

The checked-in Scene Builder palette lists First Steps scenery in these collections:

- **Stones & Moss** contains the three approved Moss Boulder and three Moss Mound variants.
- **Flowers** contains 14 imported bloom and petal scenes from Valley Flora, Valley Understory, Valley Lotus, and the woodland forest kit.
- **Plants & Leaves** contains 9 groundcover, shrub, grass, and leaf scenes. Autumn Leaf Bridge and Lotus Step are larger scenery pieces; place and align them deliberately.
- **Strawberries** contains four decorative strawberry models. These are scenery items, separate from the collectible strawberry.
- **Trees** contains the eight approved First Steps valley tree models. The palette entries do not change the tree placements authored in the valley.
- **Gameplay** contains the balance-beam preview item, which instantiates the shared [balance-beam scene](../../features/stations/balance_beam/parkour_balance_beam.tscn) at runtime.
- **Gameplay** also contains a collidable [procedural Forked Birch](../../features/trees/procedural/procedural_tree.tscn) backed by a native mesh bake. The placed tree uses trunk dimensions stored on its mesh and does not load the editor generator.

## Water palette

- **Still Water** contains the shared [WaterBody3D scene](../../features/water/water_body_3d.tscn), with a level outline and no directional current. Use the Water Placement dock to draw flowing rivers.
- **Rooftop Pool** contains the [Rooftop Pool Fixture](../../levels/rooftop_gym/stations/chibi_pool.tscn). Place it in an empty/open area: it builds its own basin and collision and does not cut or edit the host deck. Its `fit_existing_deck` option is off for standalone placement; the shipped Rooftop Gym pool keeps that option on for its authored deck opening.

Vegetation, strawberries, and trees keep their authored scale and receive a random yaw from 0 to 360 degrees when placed. Vertical offsets and random scaling are disabled. The leaf bridge and lotus step keep their authored orientation so they can be positioned to fit the terrain.

In First Steps play, the moss boulder and mound variants, rooted flowers, and soft groundcover respond to wind and Chibi’s nearby movement. Collidable moss boulders also respond to supported feet and climbing grips. Place stem bases and moss rims at the surface so the jiggle reads as movement from an anchored prop. [Interactive Meadow authoring](../../levels/first_steps/terrain/README.md#painting-interactive-meadow)

If the collection changes, use **Reload all items** in the Scene Builder dock. Placement uses generated collision surfaces; on Terrain3D, generate or rebuild terrain collision in the editor after sculpting before placing props.

Use the entry scene in `features/stations/` or `features/items/` when adding a reusable gameplay item. The collection owns the palette entry. Each level owns its placement and instance settings.
