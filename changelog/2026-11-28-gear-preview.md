# Gear preview improvements

## 2026-11-28

Owner: Codex. Plan approved by the user. The preceding Gear seam fix remains in its own review entry.

- [x] Recenter the portrait within the usable right-hand page in both layouts. Adjust the equipment details to avoid overlap. Add a small feathered contact shadow beneath the model in desktop and landscape touch layouts.
- [x] Show the peach scarf and stowed forehead goggles on the default idle preview. Reuse the gameplay gear states from features/runner/chibi_dive_gear.gd. Keep equipment selection local to the journal.
- [x] Replace the goggles tile art in both Gear backgrounds with an icon based on the gameplay snorkel. Update its label and description. Selecting it deploys the mask and snorkel and loops the gameplay underwater swim animation in place. Selecting another item returns to idle.
- [x] Add horizontal mouse and single-finger drag to rotate the model, including during swimming. Cancel the drag on release or when the preview closes. Start with the authored portrait angle when opening Gear.
- [x] Enter from the title, launch Rooftop Gym, pause and inspect Gear on desktop and landscape touch. Capture default and snorkel states at the same resolution and renderer. Check rotation, idle restoration, Lantern selection, and Resume. Run the desktop and touch menu-flow checks and the gameplay suite.

Starting files are ui/menu/journal/pause_journal.gd, ui/menu/journal/journal_scarf_preview.gd, both Gear PNGs, and the existing dive gear and swimming assets. Use Godot's built-in viewport and input APIs. Coordinate around current changes to the journal and gameplay gear script. Record renderer, resolution, captures, and test results before user review.

## Implementation and verification

The pause journal centers the avatar and details on the right page in both layouts. The preview has a feathered shadow, forehead goggles in idle, and mouse and touch yaw controls. Selecting Underwater Snorkel deploys the gameplay gear, loops the existing swim clip, and starts from a three-quarter angle. Both Gear textures use a thumbnail rendered from the actual snorkel mesh.

Verified from Title through Rooftop Gym on Godot 4.7.2, Vulkan Forward Mobile, at 1280×720 for desktop and landscape touch. Checked the default scarf and goggles, snorkel deployment and looping, drag rotation, return to idle, lantern selection, and Resume. Captures are in C:/Users/count/AppData/Local/Temp as gear-default-desktop.png, gear-swim-desktop.png, gear-default-mobile.png, and gear-swim-mobile.png.

The headless gameplay suite passed all 370 checks. Awaiting checkpoint review before committing or pushing.

## Requested review adjustments

- [x] Render the deployed underwater mask and snorkel together in the equipment tile in both layouts.
- [x] Keep the initial scarf-and-goggles idle portrait. On explicit parachute selection, show the deployed scarf canopy and gameplay gliding pose in the rotating preview. Switch to the corresponding preview when selecting another item.
- [x] Verify desktop and landscape touch through Rooftop Gym pause. Capture the combined tile and gliding preview, and check switching to swim, dragging, and Resume.

Approved by the user. The deployed canopy must hide the neck scarf.

Both Gear PNGs use the gameplay DivingMask and Snorkel meshes. The journal preview reuses the gameplay scarf pose, hand IK, and canopy rig, which makes the neck scarf fully transparent while deployed.

The final desktop and landscape touch runs passed via the Rooftop Gym pause menu at 1280×720 on Godot 4.7.2 Vulkan Forward Mobile. Verified canopy deployment, hidden neck scarf, drag in glide, switching to swim and restoring the neck scarf, lantern selection, and Resume. Captures are C:/Users/count/AppData/Local/Temp/gear-glide-desktop.png and C:/Users/count/AppData/Local/Temp/gear-glide-mobile.png. The final Title-to-Gym rerun was blocked because a concurrent Atlas preload could not resolve the Chibi editor script. Awaiting checkpoint review before commit and push.
The updated headless gameplay suite passed all 370 checks.

## Scarf thumbnail refinement

- [x] Adjust the existing thumbnail camera and cloth tension to show the canopy from an angled view, with a rounded top, visible opening, and a readable peach print.
- [x] Compare before and after in the Rooftop Gym pause journal at desktop and landscape touch sizes. Check that the canopy fits inside the tile and pressing it still opens the glide preview.

Starting file: ui/menu/journal/journal_scarf_icon_preview.gd. Approved with the requirement to keep the peach print visible.

Adjusted the thumbnail camera, framing, and cloth tension. The thumbnail material turns the print upright for the new angle. Matched before and after captures at 1280×720 in Godot 4.7.2 on Vulkan Forward Mobile confirmed the visible canopy opening and print on desktop and landscape touch. Both Rooftop Gym pause-menu runs passed selection of the glide preview and Resume. Captures are C:/Users/count/AppData/Local/Temp/gear-icon-after-desktop.png and gear-icon-after-mobile.png. Awaiting checkpoint review before commit and push.

## Approval

On 2026-11-28 the user approved the Gear tab changes and requested commit and push to the tracking branch. The approval commit contains this record.
