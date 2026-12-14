-- This resource's pages in /help (dimmskii-help; the fields are explained in dimmskii-help/help.lua).
HelpPages = {
    { name = "climate", topic = true, summary = "The weather: five regions, changing every game hour",
      text = [[Los Santos, San Fierro, Las Venturas, the desert and the countryside each have their own weather, the original game's, and it changes every game hour. Crossing into another region, its weather comes over you with the next hour. Roads get slippery in the rain, fewer people are out, and drivers slow down in rain, fog and sandstorms.]] },
    { name = "weather", usage = "/weather [sunny|clear|smog|cloudy|rain|fog|sandstorm|0-19|next|auto]", right = "command.weather", summary = "See the weather to come, or set it",
      text = [[On its own: each region's weather now and for the next three hours. With a weather (a word, or the game's number for it): that everywhere at once, until /weather auto. next: on to the next hour's weather now.]] },
    { name = "weathertest", usage = "weathertest", console = true, summary = "Self-test: the weather",
      text = [[Each region's list is whole and goes round, places are in the right region, and what people do in the weather is worked out.]] },
}
function getHelpPages() return HelpPages end
