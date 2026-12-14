-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "appearance", usage = "/appearance", right = "command.appearance", summary = "Test: your face, skin color, hair and beard",
      text = [[Opens a menu that changes your CJ as you go: the face, the skin color, the haircut and facial hair, each in its own color. Everyone sees it. A test: it isn't saved when the server restarts.
For the test: the camera on the face, the back of the head or the body; another shirt (only you see it); and the skin shown in green, to check what the body takes for skin. Back to how I was takes it all off.]] },
    { name = "appearancetest", usage = "appearancetest", console = true, summary = "Self-test: player appearance",
      text = [[Every haircut's, beard's and face's files are there, and a look with things that don't exist is put right.]] },
}
function getHelpPages() return HelpPages end
