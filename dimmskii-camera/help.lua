-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "camera", topic = true, summary = "First-person views: on foot and from the driver's seat",
      text = [[The change-camera key (V) goes on past the game's own views: on foot, after the closest one (before the farthest again), you see through your own eyes; in a vehicle, just before the hood view, from your seat. The mouse looks round; in a vehicle the view goes back to the front by itself. Aiming a gun stays in first person, down the sights; a sniper rifle, rocket launcher or camera shows its own scope. Preferences > Camera > First-person views turns them off.]] },
}
function getHelpPages() return HelpPages end
