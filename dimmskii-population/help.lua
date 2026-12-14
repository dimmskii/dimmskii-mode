-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "poptest", usage = "poptest", console = true, summary = "Self-test: population",
      text = [[Checks the popcycle, groups and zones.]],
    },
}

function getHelpPages() return HelpPages end
