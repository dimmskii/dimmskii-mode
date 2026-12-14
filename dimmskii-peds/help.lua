-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "peds", usage = "/peds on|off|clear|density <percent>", right = "command.peds", summary = "Control pedestrians",
      text = [[on / off: start or stop pedestrians. clear: remove them now. density: percent of vanilla's density.]],
    },
    { name = "pedtest", usage = "pedtest [seed]", console = true, summary = "Self-test: pedestrians",
      text = [[Runs the pedestrian planner checks (with a seed to repeat a run).]],
    },
    { name = "resttest", console = true, summary = "Self-test: people sitting and sunbathing",
      text = [[Counts the benches, steps and towel places, and seats someone at one of each.]],
    },
}

function getHelpPages() return HelpPages end
