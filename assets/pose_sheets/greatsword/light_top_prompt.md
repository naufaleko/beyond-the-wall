# greatsword: light attack, top

Clip `GS_DuelAttack_Top`: 67 frames at 60 fps = 1.117 s. Twelve cells, one every 5 frames. Not drawn: frame 5 and frame 65 (made in Blender) and frame 67 (the same pose as cell 1).

Upload folder: `upload/light_top/`. Attach pictures 1 to 7 in the order of their numbers, then paste `prompt.txt` (the same text as below).
Settings: 2K, 16:9, 4 columns x 3 rows. Download the full size file, not the preview. Save as `assets/pose_sheets/greatsword/light_top.png`.

## Prompt

```text
Draw one sheet with exactly twelve cells: four columns and three rows, all cells the same size, read from left to right and from top to bottom. Every cell shows the same single figure from the attached pictures in a different pose. Keep its exact body proportions, its colors and its weapon. Pictures 1, 2 and 3 show the figure and its weapon from the side, from an angle and from the front. Pictures 4 to 7 show four of the poses, drawn exactly as they should look: picture 4 is cell 1, picture 5 is cell 5, picture 6 is cell 8 and picture 7 is cell 10. Copy these four poses into their cells and make all other cells lead smoothly from one to the next, just as bold.

The cells are moments of one single sword blow at an even beat, like pictures taken from one film. Neighboring cells are close to each other in time, so the body changes step by step. Cells 1 to 12 follow each other.

Camera: exactly from the side, no perspective, the same in every cell. The figure faces the right edge of the picture, and its orange right side is nearer to the camera. The target of the blow is at the right edge of the cell. The figure has the same size in all twelve cells, stays in the middle of its cell, and its feet stand on the same ground height in each row. The whole body and the whole weapon fit inside the cell with a margin. Nothing crosses into another cell.

Legs: in every cell the blue left foot is the front foot, nearer to the right edge of the picture, and the orange right foot is the back foot. The legs never swap places and the figure never turns around to face the left edge, even when the chest turns far.

Look: plain light gray background, matte gray body and weapon. The body's own left arm and left leg are blue, its own right arm and right leg are orange, and the spine is white. Draw colored joint points with a thin dark ring, joined by thin lines, on every pose: head, neck, chest, hips, shoulders, elbows, wrists, hands, hip joints, knees, ankles and toes. Draw three pink points joined by a thin pink line on the weapon: pommel, guard and tip. Draw the points on top, so that they stay visible when a limb is behind the body.

Weapon: a very large two-handed sword with a broad blade. In every cell both hands stay on the long handle, the orange right hand next to the guard and the blue left hand near the pommel. The sword has the same length in every cell, except where it points partly toward or away from the camera and looks shorter. The sharp edge leads the cut, never the flat side. The cut goes straight down, so the broad flat face of the blade is turned to the camera in every cell and the sharp edge faces the direction of travel.

The twelve poses:
1. Ready above. Front foot flat, body tall, knees soft. Both hands in front of the forehead, blade pointing up and slightly backward.
2. Winding up. Weight moving onto the back leg, chest lifting. Hands just above the forehead, elbows bent, blade pointing up and backward.
3. Winding up further. Weight on the back leg, back starting to arch. Hands above the crown of the head, blade level, pointing backward.
4. Wound up. Back arched, chest open, back knee bent. Hands behind the crown of the head, elbows bent and pointing forward, blade pointing backward and down behind the back.
5. Fully loaded, the most arched pose. Hips lowest over the back leg, chest open to the sky, hands pulled furthest back, blade hanging steeply down behind the back, heel of the front foot just leaving the ground.
6. The hips go first. Front foot in the air, stepping toward the target, hips driving forward, body arched like a bow. Hands still above and behind the head, elbows forward, blade still behind the back.
7. The blade follows. Front foot just above the ground in a long step, back heel lifted, chest coming forward over the hips. Hands high in front of the head, arms opening, blade pointing up and a little forward.
8. The blow lands. Front foot flat, hips dropped, belly folded, weight on the front leg, back heel lifted. Arms straight at belly height, blade pointing forward and slightly down.
9. Following through. Lunge getting lower, chest folding toward the front thigh. Hands at the height of the hips, blade pointing forward and down.
10. End of the blow. Very low lunge, chest leaning over the front thigh. Hands between the knees, tip of the blade just above the ground in front.
11. Coming back. Weight moving back between both feet, chest lifting. Hands in front of the belly, arms bent, blade pointing forward and slightly up.
12. Coming back. Hips rising, back almost straight. Hands in front of the chest, blade pointing up and forward.

No text, no numbers, no arrows, no second figure, no ground texture, no motion blur, no effects. Two arms and two legs only. Hands always close around the weapon.
```

## Timing

One ending: back to the top guard.

| Cell | Frame (60 fps) | Time | Moment |
|---|---|---|---|
| 1 | 0 | 0.000 s | Guard |
| 2 | 10 | 0.167 s | Winding up |
| 3 | 15 | 0.250 s | Winding up |
| 4 | 20 | 0.333 s | Wound up |
| 5 | 25 | 0.417 s | Fully loaded |
| 6 | 30 | 0.500 s | Hips go, step |
| 7 | 35 | 0.583 s | Blade swings |
| 8 | 40 | 0.667 s | **HIT** |
| 9 | 45 | 0.750 s | Follow-through |
| 10 | 50 | 0.833 s | End of the blow |
| 11 | 55 | 0.917 s | Coming back |
| 12 | 60 | 1.000 s | Coming back |
| 1 again | 67 | 1.117 s | Guard, end of the clip |

The times stay out of the prompt, because the model would draw them as text.

## Read the points

```powershell
python "$HOME/.claude/skills/video-model-to-editable-animation/scripts/read_key_sheet.py" assets/pose_sheets/greatsword/light_top.png 4 3 --weapon
```
