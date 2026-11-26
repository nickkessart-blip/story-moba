"""Сводка телеметрии миссии. Запуск:
python tools/telemetry_summary.py [path]
По умолчанию читает %APPDATA%/Godot/app_userdata/Story MOBA/telemetry.json
"""
import collections
import json
import os
import sys


def default_path():
    appdata = os.environ.get("APPDATA", "")
    return os.path.join(appdata, "Godot", "app_userdata", "Story MOBA", "telemetry.json")


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else default_path()
    if not os.path.exists(path):
        print("no telemetry:", path)
        return 1

    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)

    meta = data.get("meta", {})
    events = data.get("events", [])
    kinds = collections.Counter(e.get("kind", "?") for e in events)
    levels = [(e.get("t", 0), e.get("level", 0)) for e in events if e.get("kind") == "level" and e.get("player")]
    kills = [e for e in events if e.get("kind") == "kill" and e.get("enemy")]
    units = collections.Counter(e.get("unit", "?") for e in kills)
    deaths = [e for e in events if e.get("kind") == "player_death"]
    duration = max((e.get("t", 0) for e in events), default=0) / 1000.0

    print("mission :", meta.get("mission"))
    print("hero    :", meta.get("hero"))
    print("result  :", data.get("result"))
    print("length  : %.1f s" % float(data.get("duration", duration)))
    print("events  :", len(events))
    print("kills   :", len(kills), dict(units))
    print("deaths  :", len(deaths))
    last_level = levels[-1][1] if levels else 1
    print("bot     : level %d, deaths %d, enemy kills %d, %.0fs" % [
        last_level, len(deaths), len(kills), float(data.get("duration", duration))
    ])
    print("levels  :", ", ".join("L%d@%.0fs" % (lvl, t / 1000.0) for t, lvl in levels) or "none")
    print("by kind :", dict(kinds))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
