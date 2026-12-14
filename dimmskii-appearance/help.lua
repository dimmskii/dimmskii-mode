-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "appearance", usage = "/appearance", right = "command.appearance", summary = "Your face, skin color, hair and beard, all changed freely",
      text = [[Players get a face and a skin color at random the first time they play, and keep them until their save is wiped; the barber does the hair. This menu changes any of it as you go, for good, and everyone sees it. Roll a new face and skin gives you another random pair; Back to how I was undoes it all.
To look at it: the camera on the face, the back of the head or the body; another shirt (only you see it); and the skin shown in green, to check what the body takes for skin.]] },
    { name = "appearancetest", usage = "appearancetest", console = true, summary = "Self-test: player appearance",
      text = [[Every haircut's, beard's and face's files are there, a look with things that don't exist is put right, and every face and skin color can be rolled.]] },
}
function getHelpPages() return HelpPages end
