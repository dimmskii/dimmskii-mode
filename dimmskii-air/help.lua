-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "air", usage = "/air [on|off|reset|at400|andromada|shamal|nevada <count>|pass|near|mark <LS|SF|LV> <stand|taxi>|debug on|off]", right = "command.air", summary = "Control the aircraft",
      text = [[Alone: every aircraft and baggage cart, what it's doing and where. on / off: aircraft appear near players, or stay out of the world (the airliners keep their timetable). reset: start everything over. at400 / andromada / shamal / nevada <count>: how many airliners of each (kept; resets them). pass: a helicopter flies past you now. near: every aircraft, bike or boat within 150 m of you, and what it is to us (craft, who syncs it, its driver, where its leg wants it). mark: notes where you (or the plane you sit in) are in the server log, as a parking stand or a taxi point for that airport, to be built in later. debug: aircraft lines in the server log (the same switch as /debug air sync).]],
    },
    { name = "airtest", usage = "airtest [seed]", console = true, summary = "Self-test: aircraft",
      text = [[Runs hours of the airliners' timetable and the circuit and checks them: planes keep flying, never jump, never meet on the ground or in a hold, nobody waits for ever; the baggage carts' rounds stay clear of them.]],
    },
    { name = "carttest", console = true, summary = "Self-test: baggage carts",
      text = [[Makes every airport baggage cart with its driver and trailers, checks it and takes it away again.]],
    },
}

function getHelpPages() return HelpPages end
