-- dimmskii-activities settings. Hand-written: edit freely.
ActivityConfig = {
    privateDimensionBase = 20000, -- private dimensions (burglary houses, ...) are this plus a per-player number

    -- Leaving one early (/leave, or clicking yourself in /interact): what that's called, and how it ends:
    --   quiet       it just stops; otherwise it's failed, with its own "cancelled" text if it has one
    --   backspace   Backspace does it too, as at the casino, pool and arcade (theirs is their own)
    --   stake       what to add while money is on it
    leave = {
        dance = { label = "Stop dancing", quiet = true, backspace = true },
        lowrider = { label = "Leave the contest", quiet = true, backspace = true, stake = " (you lose your bet)" },
        range = { label = "Leave the shooting range", quiet = true, backspace = true },
        pool = { label = "Leave the pool table", quiet = true, stake = " (you lose your bet)" },
        casino = { label = "Leave the game", quiet = true },
        betting = { label = "Leave the betting", quiet = true },
        arcade = { label = "Stop playing", quiet = true },
        basketball = { label = "Stop playing basketball", quiet = true },
        school = { label = "Give up the test", quiet = true },
        burglary = { label = "Call off the burglary" },
        date = { label = "Walk out on the date" },
        taxi = { label = "End the taxi shift" },
        paramedic = { label = "End the paramedic shift" },
        firefighter = { label = "End the firefighter shift" },
        vigilante = { label = "End the vigilante patrol" },
        pimping = { label = "Stop pimping" },
        freight = { label = "Give up the freight run" },
        trucking = { label = "Give up the delivery" },
        quarry = { label = "Give up the quarry job" },
        courier = { label = "Give up the courier run" },
        race = { label = "Give up the race" },
        kickstart = { label = "Leave the Kickstart" },
        bloodring = { label = "Leave the Blood Ring" },
        stunt = { label = "Give up the stunt challenge" },
        triathlon = { label = "Give up the triathlon" },
    },
}
