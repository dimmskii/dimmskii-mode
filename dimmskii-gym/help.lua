-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "gymtest", usage = "gymtest", console = true, summary = "Self-test: the gym",
      text = [[Checks the gym equipment and its stats.]],
    },
}

function getHelpPages() return HelpPages end
