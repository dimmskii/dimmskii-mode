# Player appearance (`dimmskii-appearance`)

Every player is CJ with a face, a skin colour, a haircut and facial hair of their own, over any clothes.
- **Face and skin colour** are rolled once, the first time a player is seen: each at random from everything the
  server has, one apart from the other. They stay until the player's save is wiped (their row in
  `dimmskii-player/players.db`, deleted while they're away).
- **Haircut, facial hair and their colours** are the barber's ([shops.md](shops.md)). New players start with the
  plain black cut; those who already had a haircut of the game's keep it.
- **Saved** in the player's record with their money and clothes, by serial ([player.md](player.md)).
- `/appearance` (`command.appearance`): an admin's menu that changes any of it, and rolls a new face and skin.

A look is `{ face, skin, cut, cutColour, beard, beardColour }`, ids from `config/appearance.lua`, checked by the
server. What clients draw is element data `dimmskii:appearance`: the saved look, or one being tried on.

| Export (server) | |
| --- | --- |
| `getLook(player)` | the saved look |
| `setLook(player, { part = id, ... })` | changes parts of it and saves |
| `showLook(player [, { part = id, ... }])` | shows it with parts changed, unsaved; without changes, as saved |
| `getChoices(part)` | `{ id, name }` of everything a part can be |
| `canWear(player, part, id)` | whether it would show on them; false and why not |

- **The head** (`head.fx`, on `cj_ped_head`): the bald face in the skin colour, the hair picture over it
  in its colour, the facial hair in its own. All of them use the game's head layout, so any cut goes
  on any face. The face picture's alpha is its skin; eyes and teeth keep their colours.
- **Choices:** 3 faces, 31 haircuts, 10 kinds of facial hair, 7 skin colours and 12 hair colours. Rugged's and the red
  mohawk's faces are CJ's own again, so they aren't listed.
- **Not possible as a face:** OG Loc's (GTANewStyles, 2026-12-16). His picture is laid out for his own head model,
  not CJ's, so it would come out scrambled on every haircut.
- **Pieces of their own:** the dreadlocks are part of their cut's model, told from the head by u coordinates
  2 higher, which `head.fx` draws from their own picture. The two 3D beards are clothes in the full
  suits' slot (17), drawn by `beard.fx`, so hats still go on, but a full suit hides them. Both are fitted to the
  fat and muscular heads (`mesh.py`): their authors made one shape.
- **The haircut's shape** is a model in the hair clothes slot: for the game's own cuts the game's own model (`game` in
  the config, read from the player's game, worn as the game's own pair: SA:O refuses our head texture with a model of
  the game's, and the texture never shows under `head.fx` anyway), for the others ours. The server only knows the game's
  clothes, so each client puts ours on itself (`engineAddClothingModel`, `addClothingModel`) and
  gives the old hair back after. dimmskii-player still saves the game's hair.
- **Model files are padded** with zeros to a multiple of 2048 bytes, as in the game's archives. MTA tells the game their
  size in whole sectors, so it reads on past a shorter file's end and can crash there (Caine fade did,
  2026-12-14, at `gta_sa.exe+0x3ECABB`). `appearancetest` checks it; `pad.py`, next to the scripts below, does it.
- **The body** (`body.fx`, on `cj_ped_torso`): the game builds this picture from the bare body with
  the shirt pasted over it. Our bare body (`mods/body/player_torso.txd`, the same size as the game's:
  it doesn't check) is grey and its alpha is a marker; where that's still there, it's skin, and takes the colour.
  There is one for every CJ, so from the first look seen, CJs without one get the colour of the game's own.
- **Not coloured yet:** legs in shorts and feet in sandals, whose skin is painted into the clothes;
  and some shirts and jackets have CJ's dark neck painted in (seen in game 2026-12-13, left for now).
  Hats don't trim our haircuts.
- **Files:** `mods/` (credits.md). CJ's own face comes from the game's picture, so it's not in the
  repository: it's `face_cj.png` in dimmskii-retaildata; without it that face isn't
  offered. All are made by `assets.py`, `assets2.py` and `assets3.py` (the GTANewStyles hairs, 2026-12-16) in `~/ProjectVana/notes/appearance` on the dev machine.
- `appearancetest` (console): the files are there, looks are checked, and every face and skin can be rolled.
