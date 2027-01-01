# greatsword: light attack, right, 4 x 3

Clip `GS_DuelAttack_Right`: 67 frames at 60 fps = 1.117 s. Twelve cells, one every 5 frames. Not drawn: frame 5 and frame 65 (made in Blender) and frame 67 (the same pose as cell 1).

Upload folder: `upload/light_right_4x3/`. Attach pictures 1 to 7 in the order of their numbers, then paste `prompt.txt` (the same text as below).
Settings: 2K, 16:9, 4 columns x 3 rows. Download the full size file, not the preview. Save as `assets/pose_sheets/greatsword/light_right_4x3.png`.

## Prompt

```text
Draw one sheet with exactly twelve cells: four columns and three rows, all cells the same size, read from left to right and from top to bottom. Every cell shows the same single figure from the attached pictures in a different pose. Keep its exact body proportions, its colors and its weapon. Pictures 1, 2 and 3 show the figure and its weapon from the side, from an angle and from the front. Pictures 4 to 7 show four of the poses, drawn exactly as they should look: picture 4 is cell 1, picture 5 is cell 5, picture 6 is cell 8 and picture 7 is cell 10. Copy these four poses into their cells and make all other cells lead smoothly from one to the next, just as bold.

The cells are moments of one single sword blow at an even beat, like pictures taken from one film. Neighboring cells are close to each other in time, so the body changes step by step. Cells 1 to 12 follow each other.

Camera: exactly from the side, no perspective, the same in every cell. The figure faces the right edge of the picture, and its orange right side is nearer to the camera. The target of the blow is at the right edge of the cell. The figure has the same size in all twelve cells, stays in the middle of its cell, and its feet stand on the same ground height in each row. The whole body and the whole weapon fit inside the cell with a margin. Nothing crosses into another cell.

Legs: in every cell the blue left foot is the front foot, nearer to the right edge of the picture, and the orange right foot is the back foot. The legs never swap places and the figure never turns around to face the left edge, even when the chest turns far.

Turn of the chest: in cells 1 to 6 the blue left shoulder is nearer to the right edge of the picture than the orange right shoulder, and in cells 2 to 6 the camera sees the front of the chest, as in picture 5. In cells 9 and 10 it is the other way around: the orange right shoulder is nearer to the right edge and the camera sees the figure's back, as in picture 7.

Look: plain light gray background, matte gray body and weapon. The body's own left arm and left leg are blue, its own right arm and right leg are orange, and the spine is white. Draw colored joint points with a thin dark ring, joined by thin lines, on every pose: head, neck, chest, hips, shoulders, elbows, wrists, hands, hip joints, knees, ankles and toes. Draw three pink points joined by a thin pink line on the weapon: pommel, guard and tip. Draw the points on top, so that they stay visible when a limb is behind the body.

Weapon: a very large two-handed sword with a broad blade. In every cell both hands stay on the long handle, the orange right hand next to the guard and the blue left hand near the pommel. The sword has the same length in every cell, except where it points partly toward or away from the camera and looks shorter. The sharp edge leads the cut, never the flat side. In cells 6 to 10 the blade cuts sideways, so its broad flat face points up at the sky and the camera sees only its thin edge, like a knife lying flat on a table. In all other cells the broad face may be visible.

The twelve poses:
1. Ready. Front foot flat, knees bent, hips a little low. Handle at the right hip, chest turned slightly to the body's own right, blade pointing up and a little forward beside the right shoulder, tip above the head.
2. Winding up. Hips turned to the body's own right, weight moving onto the back leg. Hands rising past the right ribs, blade pointing straight up.
3. Winding up further. Weight on the back leg, chest turned far to the body's own right, chest visible to the camera. Hands at the right shoulder, blade tipping backward, pointing up and backward.
4. Wound up. Hips and chest turned as far as they go to the body's own right, back knee deeply bent. Both hands behind the right ear, blade pointing backward and slightly up, toward the left edge of the picture.
5. Fully loaded, the lowest and most twisted pose of the wind-up. Same as the cell before, but the hips sit lower, the hands are pulled a little further back, and the heel of the front foot just leaves the ground.
6. The hips go first. Front foot in the air, stepping toward the target, hips already turning to the target and moving forward. Chest, arms and blade are still behind: hands at the right shoulder, blade still pointing backward, now level.
7. The blade follows. Front foot just above the ground in a long step, back heel lifted, chest almost square to the target. Hands in front of the right side of the chest, elbows opening, blade level at chest height and swinging around the body's own right side, so it points partly toward the camera and looks shorter.
8. The blow lands. Front foot flat, weight driven onto the front leg, back heel lifted, chest square to the target. Arms almost straight at chest height, blade level, pointing straight at the target.
9. Following through. Deep lunge, chest turning past the target to the body's own left. Hands at waist height in front of the left hip, arms bending, blade swung on around the body's own left side and a little down, so it points partly away from the camera and looks shorter.
10. End of the blow. Deepest lunge, chest turned far to the body's own left. Hands low by the left hip, blade pointing backward and down, toward the lower left corner of the cell, tip above the ground.
11. Coming back. Still low, weight moving back between both feet, chest turning back to the target. Hands in front of the left hip, blade swung forward again, pointing forward and down, tip above the ground.
12. Coming back. Hips rising, chest facing the target. Hands in front of the belly, blade pointing forward and slightly up.

No text, no numbers, no arrows, no second figure, no ground texture, no motion blur, no effects. Two arms and two legs only. Hands always close around the weapon.
```

## Timing

Back to the right guard. The second ending, into the left guard, is made in Blender from cell 10 to the left guard picture, with cells 17 and 18 of the 20 cell sheet as a guide.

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

## Read the points

```powershell
python "$HOME/.claude/skills/video-model-to-editable-animation/scripts/read_key_sheet.py" assets/pose_sheets/greatsword/light_right_4x3.png 4 3 --weapon
```
