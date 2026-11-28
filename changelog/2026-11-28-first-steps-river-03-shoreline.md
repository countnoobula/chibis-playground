# First Steps river · Shoreline waves and obstacle foam

**2026-11-28 · Owner** Codex · **Review** plan awaiting approval · **Checkpoint** 3 of 3.

From the bank and while swimming, small waves make the water's edge readable. Fixed rocks that break the waterline gain a thin rim of foam and a short wake pointing downstream.

- [ ] Start with `features/water/shaders/water_surface.gdshader`, its existing depth and shoreline logic, and the approved river's bank and flow data. Add profile controls for shoreline wave scale, speed, and strength. Animate a shallow band along the river's banks and use visual displacement that keeps the gameplay waterline stable.
- [ ] Use depth-based contact foam as the first pass. Review representative fixed creek rocks from two angles. Where screen-space depth gives unstable or missing contact foam, bake an obstacle mask from approved fixed rocks or author local wake emitters. Advect the wake downstream using the same flow direction as Chibi's drift. Wait for stable boulder placements before baking masks. Expose strength and decay controls and keep the new effect opt-in for the river.
- [ ] Record matched stills and short scripted clips in Forward Mobile/Vulkan at 1280 × 720 and 844 × 390. Check the banks, upstream rock contact, downstream wake, underwater view, and the creek join. Compare fixed-view frame timings with the effect toggled. Run the water/gameplay checks for surface and camera behavior. Record whether verification used desktop Forward Mobile, an export, or a physical mobile device. Present the visual comparison and any performance limits for approval.

**Acceptance check.** Small waves are readable along the banks, and foam stays attached to each featured obstacle as the camera moves. Wakes trail in the same direction as the current carrying Chibi.

2026-11-28 · The current water shader already has wave animation and depth sampling. This checkpoint depends on the approved river and settled rock placement. No implementation or computer use.
