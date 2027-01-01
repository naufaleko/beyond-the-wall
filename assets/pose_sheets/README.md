# Pose sheets for the 4 special weapons

One sheet has 12 key poses. There are 8 sheets: `duel` and `finisher` for each weapon.

1. Open `<weapon>/duel_prompt.md` or `<weapon>/finisher_prompt.md`.
2. Attach the pictures it names and paste the text block into the image model.
3. Save the result as `<weapon>/duel.png` or `<weapon>/finisher.png`, in full size.

Start with `greatsword/duel`. If its points can be read, make the other 7 the same way.

A sheet is good when it has 12 cells, blue and orange limbs are not swapped, the weapon is whole in every cell, and no arm or leg is extra. One or two wrong cells are fine: they are corrected by hand.

| Folder | Weapon in the game | Finisher |
|---|---|---|
| `greatsword` | Solaris Blade | Downward stab, then a burst of light |
| `warhammer` | Forgebreaker | Overhead slam that cracks the ground |
| `halberd` | Tempest Lance | Stab, lift, lightning strike |
| `katanas` | Override Twins | Two crossing cuts, then a last cut from behind |

Rows of a duel sheet: Left, Right, Top. Columns: guard, wind-up, hit, follow-through.

`greatsword/light_left_prompt.md`, `light_right_prompt.md` and `light_top_prompt.md` are one sheet per attack, one cell every 5 frames of the 67 frame light attack. At 2K use at most 12 cells (4 x 3): the point reader found 90% of the joints there, against 71% with 20 cells. Everything to upload is in `greatsword/upload/light_<direction>/`.

`light_left_4x3_prompt.md` and `light_right_4x3_prompt.md` are the 12 cell versions for 2K. Their files are in `greatsword/upload/light_<direction>_4x3/`.
