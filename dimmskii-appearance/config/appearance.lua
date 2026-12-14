-- A player's looks: what there is to choose from, and how it's drawn (docs/appearance.md).
-- The pictures share the game's head layout, so any cut goes on any face.
AppearanceConfig = {
    -- Bald faces. tone: the face's own skin colour, which its body gets; light: how bright its plain
    -- skin is (0-1), so another skin colour comes out as given. (Both measured when the picture was made.)
    -- retail: drawn from the game's own CJ, so in dimmskii-retaildata, not this repository; offered if it's there.
    faces = {
        { id = "cj", name = "CJ", file = "face_cj.png", retail = true, tone = { 92, 58, 45 }, light = 0.2619 },
        { id = "white", name = "White CJ", file = "mods/faces_white.png", tone = { 131, 89, 75 }, light = 0.3927 },
        { id = "cjhd", name = "CJ HD", file = "mods/faces_cjhd.png", tone = { 95, 64, 51 }, light = 0.2830 },
    },
    -- Skin colours; none: the face's own.
    skins = {
        { id = "pale", name = "Pale", colour = { 226, 178, 150 } }, { id = "light", name = "Light", colour = { 200, 148, 120 } },
        { id = "olive", name = "Olive", colour = { 178, 134, 94 } }, { id = "tan", name = "Tan", colour = { 168, 112, 78 } },
        { id = "brown", name = "Brown", colour = { 128, 82, 58 } }, { id = "dark", name = "Dark", colour = { 88, 56, 42 } },
        { id = "deep", name = "Deep", colour = { 58, 38, 30 } },
    },
    -- Haircuts: model (mods/cuts/<model>.dff) and picture (mods/hair/<picture or id>.png).
    --   mesh   a picture for the hair that's its own piece of the model (its u coordinates are 2 up)
    --   own    a picture of things in it that keep their colours (Loc Dog's charms)
    --   face   the whole head is its own, with another layout: its face whatever the player's, and no
    --          painted facial hair (the skin colour still goes)
    cuts = {
        { id = "bald", name = "Bald", model = "c_head", bald = true }, { id = "player_face", name = "Caesar", model = "c_head" },
        { id = "highfade", name = "High fade", model = "c_head" }, { id = "highafro", name = "High afro", model = "c_highafro" },
        { id = "wedge", name = "Wedge", model = "c_wedge" }, { id = "slope", name = "Slope", model = "c_slope" },
        { id = "jhericurl", name = "Jheri curl", model = "c_jhericurl" }, { id = "cornrows", name = "Cornrows", model = "c_cornrows" },
        { id = "tramline", name = "Tramline", model = "c_tramline" }, { id = "groovecut", name = "Groove cut", model = "c_groovecut" },
        { id = "mohawk", name = "Mohawk", model = "c_mohawk" }, { id = "afro", name = "Afro", model = "c_afro" },
        { id = "flattop", name = "Flat top", model = "c_flattop" }, { id = "elvishair", name = "Elvis", model = "c_elvishair" },
        { id = "rugged", name = "Rugged", model = "c_rugged" }, { id = "longhair", name = "Long hair", model = "c_longhair" },
        { id = "longcornrows", name = "Long cornrows", model = "c_longcornrows" }, { id = "locdog", name = "Loc Dog", model = "c_locdog", own = "locdog_own" },
        -- Off for now: it crashed the game (docs/todo.md).
        -- { id = "caine", name = "Caine fade", model = "c_caine" },
        { id = "newwedge", name = "Bowl", model = "c_newwedge" },
        { id = "irokese", name = "Tall mohawk", model = "c_irokese" }, { id = "striped", name = "Striped mohawk", model = "c_mohawk" },
        { id = "combed", name = "Combed back", model = "c_head" }, { id = "slickback", name = "Slicked back", model = "c_afro" },
        { id = "braids", name = "Tight cornrows", model = "c_head" }, { id = "juice", name = "Juice fade", model = "c_juice", picture = "highafro" },
        { id = "dreads", name = "Dreadlocks", model = "c_dreads", bald = true, mesh = "dreads" },
        { id = "emo", name = "Emo", model = "c_emo", face = { file = "mods/faces_emo.png", tone = { 190, 138, 110 }, light = 0.5907 } },
    },
    -- Facial hair: painted on the face (mods/facial/<id>.png), or with a `model` (mods/cuts/<model>.dff)
    -- a piece of its own, worn in the clothes slot of the full suits (17): not with one of those on.
    beards = {
        { id = "soft", name = "Short beard" }, { id = "beard", name = "Trimmed beard" }, { id = "strap", name = "Chin strap" },
        { id = "chops", name = "Beard and sideburns" }, { id = "goatee", name = "Goatee" }, { id = "smallgoatee", name = "Small goatee" },
        { id = "chin", name = "Chin beard" }, { id = "tash", name = "Moustache" },
        { id = "full", name = "Full beard", model = "b_full" }, { id = "long", name = "Long beard", model = "b_long" },
    },
    -- Hair and beard colours.
    colours = {
        { id = "black", name = "Black", colour = { 60, 56, 54 } }, { id = "darkbrown", name = "Dark brown", colour = { 86, 58, 38 } },
        { id = "brown", name = "Brown", colour = { 120, 78, 48 } }, { id = "ginger", name = "Ginger", colour = { 200, 90, 40 } },
        { id = "blond", name = "Blond", colour = { 235, 200, 120 } }, { id = "grey", name = "Grey", colour = { 160, 160, 160 } },
        { id = "white", name = "White", colour = { 235, 235, 235 } }, { id = "red", name = "Red", colour = { 220, 30, 40 } },
        { id = "blue", name = "Blue", colour = { 60, 110, 255 } }, { id = "green", name = "Green", colour = { 70, 210, 90 } },
        { id = "pink", name = "Pink", colour = { 255, 110, 190 } }, { id = "purple", name = "Purple", colour = { 150, 70, 220 } },
    },
    default = { face = "white", skin = "own", cut = "player_face", cutColour = "black", beard = "none", beardColour = "black" },
    -- The body picture (mods/body/player_torso.txd): its skin's alpha, and the grey of its plain skin.
    body = { marker = 32 / 255, grey = 0.7 },
}

function appearanceEntry(list, id)
    for _, e in ipairs(AppearanceConfig[list]) do if e.id == id then return e end end
end
