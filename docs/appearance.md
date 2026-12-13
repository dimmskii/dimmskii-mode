# Player appearance (`vana-appearance`)

Every player is CJ with a face, a skin colour, a haircut and facial hair of their own, over any clothes.
**An in-game test so far** (2026-12-13): admins change theirs with `/appearance`
(`command.appearance`); it isn't saved or sold yet, and the resource isn't in `mtaserver.conf`
(`start vana-appearance` at the console). What comes next: [todo.md](todo.md).

A look is element data `vana:appearance` on the player: `{ face, skin, cut, cutColour, beard,
beardColour }`, ids from `config/appearance.lua`, checked by the server, drawn by every client.

- **The head** (`head.fx`, on `cj_ped_head`): the bald face in the skin colour, the hair picture over it
  in its colour, the facial hair in its own. All of them use the game's head layout, so any cut goes
  on any face. The face picture's alpha is its skin; eyes and teeth keep their colours.
- **Choices:** 3 faces, 28 haircuts, 10 kinds of facial hair, 7 skin colours and 12 hair colours. Rugged's and the red
  mohawk's faces are CJ's own again, so they aren't listed. Emo is a whole head with its own layout: its
  face comes with it, and painted facial hair doesn't go on it.
- **Pieces of their own:** the dreadlocks are part of their cut's model, told from the head by u coordinates
  2 higher, which `head.fx` draws from their own picture. The two 3D beards are clothes in the full
  suits' slot (17), drawn by `beard.fx`, so hats still go on, but a full suit hides them. Both are fitted to the
  fat and muscular heads (`mesh.py`): their authors made one shape.
- **The haircut's shape** is a model in the hair clothes slot. The server only knows the game's
  clothes, so each client puts ours on itself (`engineAddClothingModel`, `addClothingModel`) and
  gives the old hair back after. vana-player still saves the game's hair.
- **The body** (`body.fx`, on `cj_ped_torso`): the game builds this picture from the bare body with
  the shirt pasted over it. Our bare body (`mods/body/player_torso.txd`, the same size as the game's:
  it doesn't check) is grey and its alpha is a marker; where that's still there, it's skin, and takes the colour.
  There is one for every CJ, so from the first look seen, CJs without one get the colour of the game's own.
- **Not coloured yet:** legs in shorts and feet in sandals, whose skin is painted into the clothes;
  and some shirts and jackets have CJ's dark neck painted in (seen in game 2026-12-13, left for now).
  Hats don't trim our haircuts.
- **Files:** `mods/` (credits.md). CJ's own face comes from the game's picture, so it's not in the
  repository: the server sends `local/face_cj.png` if it has it; without it there's only the
  other face. All are made by `assets.py` and `assets2.py` in `~/ProjectVana/notes/appearance` on the dev machine.
- `appearancetest` (console): the files are there and looks are checked.
