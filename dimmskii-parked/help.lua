-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "parkedtest", usage = "parkedtest", console = true, summary = "Self-test: parked cars",
      text = [[Checks the car generators.]],
    },
}

function getHelpPages() return HelpPages end
