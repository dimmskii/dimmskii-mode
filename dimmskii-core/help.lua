-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "debug", usage = "/debug [resource|all] [on|off|topic,topic]", right = "command.debug",
      summary = "Turn resources' debug checks on or off",
      text = [[With nothing: every resource with debug checks, whether they're on, and their topics. With a resource (dimmskii-peds, or just peds): its state; then on (all its topics), off, or a list of topics. all on / all off: every resource at once.

Debug output goes to the server log as [debug resource:topic] lines, from the server and from players' games. The switches are kept (dimmskii-core's debug setting) across restarts.

Topics: dimmskii-core stuck (peds that stop moving or hang in the air, with what their owner last told them), dimmskii-peds orders (walk and encounter orders a client couldn't give), dimmskii-controls targets (how each action found its target), dimmskii-traffic telemetry (slow traffic units), dimmskii-trains sync (trains made, removed, taken, out of step), dimmskii-air sync (aircraft made, removed, taken, come down), dimmskii-wildlife brains (what animals decide).]],
      see = { "traffic", "gamesettings" } },
    { name = "gamesettings", usage = "/gamesettings [resource|streaming] [name value]", right = "command.gamesettings",
      summary = "Change a resource's settings (density, caps...)",
      text = [[With nothing: the resources with settings. With a resource (dimmskii-wildlife, or just wildlife): its settings and their values; then a name and a value to change one. Takes effect at once and is kept (the server's settings.xml) across restarts; the admin panel's resource settings are the same ones.

streaming: every resource's settings for how near things appear and how many, in one list. They're named alike, the thing first: <thing>AppearMin and <thing>AppearMax (m from a player), <thing>Remove (gone once nobody is this near), <thing>Max (how many). So: /gamesettings peds pedsMax 60, /gamesettings traffic carsAppearMax 200. Ones that contradict each other are refused.

The others: density (peds, traffic, wildlife), freight, passenger, trams (trains), at400, andromada, shamal, nevada (air), locked (weather), and wildlife's species and aggression.]],
      see = { "debug", "traffic" } },
    { name = "status", usage = "/status", right = "command.status",
      summary = "Which of our resources are dormant, stopped or broken, and why",
      text = [[Every resource of ours that isn't plainly running: dormant (running, doing nothing, because something it needs is missing: game files, map data, another resource) with the reason, stopped, or failed to load with MTA's reason. Then the counts.

A dormant resource comes back after a restart once what it needs is there; those waiting on another resource come back by themselves.]],
      see = { "debug", "gamesettings" } },
    { name = "cleanpeds", usage = "/cleanpeds [metres]", right = "command.cleanpeds",
      summary = "Remove dead peds: everywhere, or within a range of you",
      text = [[Bodies stay until whatever made them clears them up, and some never are. This removes every dead ped, or only those within the range you give.

It also happens on its own every 30 minutes for the dead with no player within 100 m, so nobody sees a body vanish: dimmskii-core's settings autoCleanMinutes (0: off) and autoCleanRange (/gamesettings core).]],
      see = { "cleanvehicles", "status" } },
    { name = "settingstest", usage = "settingstest", console = true, summary = "Self-test: resource settings",
      text = [[Every setting /gamesettings lists can be read, and one can be changed and put back.]] },
}

function getHelpPages() return HelpPages end
