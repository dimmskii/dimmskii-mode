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
- **Aiming a gun**, on foot, and **a drive-by** hand back the game's own aiming view, pointed where you were
  looking (`setCameraAimDirection`), and first person comes back when it's over. Aiming down the sights in first
  person was tried (2026-12-15) and taken out: outside its own aiming camera GTA aims a shot by the ped's heading and a
  look pitch only its camera sets (`CWeapon::FireAreaEffect`, `m_fLookPitch`), so shots ignored where you looked up or
  down. It needs an engine function (Neon) to set that pitch, or to run the game's own first-person ped camera
  (`CCam::Process_1rstPersonPedOnPC`).
- **The HUD's top right** (weapon, health, money, wanted stars) is gone on foot in first person: MTA's script camera puts
  the game in its fixed-camera mode, which doesn't draw it. The same engine function would bring it back; drawing our
  own is the other way.
- **Other scripts' cameras** (shops, cutscenes, activities) win: when the camera moves without us, we wait until
  it's back on the player.
- **Off:** Preferences > Camera > First-person views (`camera.firstPerson`), and the key goes through the game's
  views only. `exports["dimmskii-camera"]:isFirstPerson()` for other client scripts.
- **Reference:** a CLEO first-person script the user had (camera at the head, offsets by animation), not its code.

## Not yet verified in game

All of it: how the view sits in each animation (the CLEO script corrected some: turning, crouch-rolls, melee),
walking direction, the hand-back while aiming, the head hidden, clipping through car roofs and windows.
