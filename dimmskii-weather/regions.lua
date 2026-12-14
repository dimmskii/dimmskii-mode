-- Shared: where each region is, and what its list says.

-- CWeather::UpdateWeatherRegion (0x72A640).
function weatherRegionAt(x, y)
    if x > 1000 and y > 910 then return "lv" end
    if x > -850 and x < 1000 and y > 1280 then return "desert" end
    if x < -1430 and y > -580 and y < 1430 then return "sf" end
    if x > 250 and x < 3000 and y > -3000 and y < -850 then return "la" end
    return "country"
end

-- A region's weather at a step; `locked`: the one it's kept at.
function weatherAtStep(region, step, locked)
    local list = WeatherLists[region]
    return locked or list[step % #list + 1]
end
