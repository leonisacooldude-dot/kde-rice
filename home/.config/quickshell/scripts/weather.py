#!/usr/bin/env python3
"""weather.py <place> [temp_unit] [wind_unit]: print the weather as JSON for the weather card.

Uses Open-Meteo (free, no key, no account). Only the place name (once, to look up its coordinates,
cached in ~/.cache/qsbar/weather-place.json) and then the coordinates are sent.
temp_unit: celsius | fahrenheit     wind_unit: mph | kmh | ms | kn
"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "qsbar"
UA = {"User-Agent": "qsbar-weather/1"}

# WMO weather codes -> (words, icon name). Icon names are mapped to glyphs in Config.qml.
CODES = {
    0: ("Clear", "clear"), 1: ("Mostly clear", "clear"), 2: ("Partly cloudy", "partly"),
    3: ("Cloudy", "cloudy"), 45: ("Fog", "fog"), 48: ("Freezing fog", "fog"),
    51: ("Light drizzle", "drizzle"), 53: ("Drizzle", "drizzle"), 55: ("Heavy drizzle", "drizzle"),
    56: ("Freezing drizzle", "sleet"), 57: ("Freezing drizzle", "sleet"),
    61: ("Light rain", "rain"), 63: ("Rain", "rain"), 65: ("Heavy rain", "pour"),
    66: ("Freezing rain", "sleet"), 67: ("Freezing rain", "sleet"),
    71: ("Light snow", "snow"), 73: ("Snow", "snow"), 75: ("Heavy snow", "snow"), 77: ("Snow grains", "snow"),
    80: ("Showers", "drizzle"), 81: ("Showers", "rain"), 82: ("Heavy showers", "pour"),
    85: ("Snow showers", "snow"), 86: ("Heavy snow showers", "snow"),
    95: ("Thunderstorm", "storm"), 96: ("Thunderstorm, hail", "storm"), 99: ("Thunderstorm, hail", "storm"),
}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=10) as r:
        return json.load(r)


def locate(place):
    """Place name -> (lat, lon, label). "51.5,-0.12" is taken as coordinates."""
    try:
        lat, lon = (float(x) for x in place.split(","))
        return lat, lon, place
    except ValueError:
        pass
    cache = CACHE / "weather-place.json"
    try:
        c = json.loads(cache.read_text())
        if c["query"] == place:
            return c["lat"], c["lon"], c["label"]
    except (OSError, ValueError, KeyError):
        pass
    # "Brighton, UK" -> search "Brighton", prefer results whose country matches the rest.
    name, _, hint = place.partition(",")
    res = get("https://geocoding-api.open-meteo.com/v1/search?" + urllib.parse.urlencode(
        {"name": name.strip(), "count": 10, "language": "en", "format": "json"})).get("results") or []
    if not res:
        raise LookupError(f"Couldn't find \"{place}\"")
    hint = hint.strip().lower()
    if hint:
        aliases = {"uk": "gb", "england": "gb", "scotland": "gb", "wales": "gb", "usa": "us"}
        hint = aliases.get(hint, hint)
        res = [r for r in res if hint in (r.get("country_code", "").lower(), r.get("country", "").lower(),
                                          r.get("admin1", "").lower())] or res
    r = res[0]
    label = r["name"]
    CACHE.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps({"query": place, "lat": r["latitude"], "lon": r["longitude"], "label": label}))
    return r["latitude"], r["longitude"], label


def main():
    place = sys.argv[1] if len(sys.argv) > 1 else ""
    tunit = sys.argv[2] if len(sys.argv) > 2 else "celsius"
    wunit = sys.argv[3] if len(sys.argv) > 3 else "mph"
    if not place.strip():
        print(json.dumps({"error": "No place set: weatherPlace in Config.qml"}))
        return
    try:
        lat, lon, label = locate(place.strip())
        d = get("https://api.open-meteo.com/v1/forecast?" + urllib.parse.urlencode({
            "latitude": lat, "longitude": lon, "timezone": "auto", "forecast_days": 6,
            "temperature_unit": tunit, "wind_speed_unit": wunit,
            "current": "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day",
            "hourly": "temperature_2m,weather_code,precipitation_probability,is_day",
            "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset",
        }))
    except LookupError as e:
        print(json.dumps({"error": str(e)}))
        return
    except Exception as e:   # offline, timeout, bad answer
        print(json.dumps({"error": f"Couldn't get the weather ({type(e).__name__})"}))
        return

    def word(code):
        return CODES.get(code, ("?", "cloudy"))

    cur = d["current"]
    text, icon = word(cur["weather_code"])
    # Hourly: from the current hour on (times are local to the place).
    h = d["hourly"]
    now_hour = cur["time"][:13]
    start = next((i for i, t in enumerate(h["time"]) if t[:13] >= now_hour), 0)
    hours = []
    for i in range(start + 1, min(start + 1 + 24, len(h["time"])), 3):   # every 3 hours, next 24h
        hours.append({"time": h["time"][i], "temp": round(h["temperature_2m"][i]),
                      "icon": word(h["weather_code"][i])[1], "day": bool(h["is_day"][i]),
                      "rain": h["precipitation_probability"][i] or 0})
    dd = d["daily"]
    days = [{"date": dd["time"][i], "hi": round(dd["temperature_2m_max"][i]), "lo": round(dd["temperature_2m_min"][i]),
             "icon": word(dd["weather_code"][i])[1], "text": word(dd["weather_code"][i])[0],
             "rain": dd["precipitation_probability_max"][i] or 0} for i in range(len(dd["time"]))]
    print(json.dumps({
        "place": label, "updated": time.time(),
        "now": {"temp": round(cur["temperature_2m"]), "feels": round(cur["apparent_temperature"]),
                "humidity": round(cur["relative_humidity_2m"]), "wind": round(cur["wind_speed_10m"]),
                "text": text, "icon": icon, "day": bool(cur["is_day"])},
        "units": {"temp": "°F" if tunit == "fahrenheit" else "°C",
                  "wind": {"mph": "mph", "kmh": "km/h", "ms": "m/s", "kn": "kn"}.get(wunit, wunit)},
        "sunrise": dd["sunrise"][0][11:16], "sunset": dd["sunset"][0][11:16],
        "hours": hours, "days": days,
    }))


if __name__ == "__main__":
    main()
