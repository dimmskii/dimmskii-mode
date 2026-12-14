-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "interiortest", usage = "interiortest", console = true, summary = "Self-test: entrances",
      text = [[Checks the entrance pairs and destinations.]],
    },
}

function getHelpPages() return HelpPages end
