# Camera (`dimmskii-camera`)

First-person views, ours, on the game's own change-camera key (V): no new key, nothing to set up.

| Where | The game's views, in turn | Ours |
| --- | --- | --- |
| On foot | far, middle, close | from your eyes, after the closest (before the farthest again) |
| In a vehicle | its outside views, the hood view (`BUMPER`), ... | from your eyes in your seat, just before the hood view |

- **How:** a script camera (`setCameraMatrix` every frame) at the head bone, a little in front of the eyes, with
  your head shrunk to nothing on your own screen only (its bone, `setElementBoneMatrix`: the game's "headless" sprays blood) and the near clip pulled in. The mouse looks
  round (pitch +/-80 degrees). GTA steers walking by the camera in use, so walking follows where you look; standing
  still, the body turns when you look more than 70 degrees round.
- **In a vehicle:** the view is your seat's, turned, pitched and rolled with the vehicle; the game's look-behind and look-left/right
  keys work as in its own views, and with no mouse for 1.5 s while moving it swings back to the front.
- **Aiming a gun** hands back the game's aiming camera, pointed where you were looking, and takes over again when
  you let go (`setCameraAimDirection`).
- **Other scripts' cameras** (shops, cutscenes, activities) win: when the camera moves without us, we wait until
  it's back on the player.
- **Off:** Preferences > Camera > First-person views (`camera.firstPerson`), and the key goes through the game's
  views only. `exports["dimmskii-camera"]:isFirstPerson()` for other client scripts.
- **Reference:** a CLEO first-person script the user had (camera at the head, offsets by animation), not its code.

## Not yet verified in game

All of it: how the view sits in each animation (the CLEO script corrected some: turning, crouch-rolls, melee),
walking direction, the hand-back while aiming, the head hidden, clipping through car roofs and windows.
