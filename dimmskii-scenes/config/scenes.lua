-- Scenes' rules (the scenes themselves are map data: config/maps.lua, [data]/dimmskii-data-scenes).
SceneConfig = {
    tick = 1000,        -- ms between the server's looks at each scene
    pedHeight = 1.0,    -- m: script coordinates are a ped's feet (the game adds its height); MTA's are its middle
    unloadMargin = 20,  -- m past a scene's radius before it goes (so it doesn't flicker at the edge)
    closeMs = 60000,    -- past its last hour, a scene still being watched goes after this long anyway
    unseenMs = 5000,    -- nobody has seen the scene this long: what's broken is put back (dead peds, moved or wrecked cars)
    calmMs = 45000,     -- after the last attack on a scene, everyone goes back to their spot
    wonMs = 5000,       -- the player they were fighting is dead: back to their spots after this
    knockdownMs = 8000, -- an important ped killed lies this long, then gets back up where it fell
    getupMs = 1300,     -- its getting-up animation
    homeRadius = 1.2,   -- m: a ped this near its spot is at it (turned, animation on)
    stopRadius = 0.45,  -- m: the same for a ped on a round (a bartender's stops are close together)
    stopLateMs = 15000, -- a ped that hasn't reached its next stop in this long goes on to the one after
    displaced = 3,      -- m: a ped further than this from its spot, unseen and calm, is put back
    carMoved = 2,       -- m: a car further than this from its spot, unseen, is put back
    animMs = { 15000, 30000 }, -- a ped with several animations plays each this long (a random span per ped)
    trackRetryMs = 10000, -- a scene's track that couldn't be played (no game audio there) is tried again after this
    seenRange = 150,    -- m: a client reports a scene as seen when any of it is on screen this near
}
