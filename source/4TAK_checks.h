#pragma once

// Check the final Valve 220 output, after CSG filtering and target rewrites.
// Only retain entity fields; skip coordinates and texture data entirely.
#include <fstream>
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
#include <string>
#include <vector>

namespace Tak4
{
struct BuildChecks
{
    struct Entity
    {
        std::map<std::string, std::string> fields;
        bool brushes = false;
        std::string get(const std::string &key) const
        {
            auto it = fields.find(key);
            return it == fields.end() ? "" : it->second;
        }
    };

    std::map<std::string, std::set<std::string>> exits;
    std::vector<std::string> lines;
    std::string first;
    int errors = 0, warnings = 0;

    void Error(const std::string &text) { ++errors; lines.push_back("ERROR " + text); }
    void Warn(const std::string &text) { ++warnings; lines.push_back("WARNING " + text); }

    void CheckMap(const std::string &name, const std::string &file, const std::string &next,
                  const std::set<std::string> &plannedKeys, bool freight)
    {
        if (first.empty()) first = name;
        auto &destinations = exits[name];
        const std::string prefix = name + ": ";
        std::ifstream in(file);
        std::vector<Entity> entities;
        int depth = 0;
        std::string line;
        while (std::getline(in, line))
        {
            if (line.empty()) continue;
            if (line[0] == '{')
            {
                if (++depth == 1) entities.emplace_back();
                else if (depth == 2) entities.back().brushes = true;
            }
            else if (line[0] == '}')
            {
                if (--depth < 0) break;
            }
            else if (depth == 1 && line[0] == '"')
            {
                auto split = line.find("\" \"");
                auto end = line.rfind('"');
                if (split != std::string::npos && end >= split + 3)
                    entities.back().fields[line.substr(1, split - 1)] = line.substr(split + 3, end - split - 3);
            }
        }
        if (!in.eof() || depth || entities.empty() || entities.front().get("classname") != "worldspawn")
        {
            Error(prefix + "unreadable or incomplete map: " + file);
            return;
        }
        if (entities.front().get("hub_map") != "1") Error(prefix + "missing hub_map");

        std::map<std::string, int> counts, locks;
        std::map<std::string, std::vector<const Entity *>> sources, named;
        for (const auto &e : entities)
        {
            const auto c = e.get("classname"), target = e.get("target"), id = e.get("targetname");
            ++counts[c];
            if (!target.empty()) sources[target].push_back(&e);
            if (!id.empty()) named[id].push_back(&e);
            if (c == "target_changelevel") destinations.insert(e.get("map"));
            if (c == "func_door" && !e.get("key").empty()) Error(prefix + "unsupported func_door key");
            // Require models only for known brush classes. Timers, relays,
            // trigger_key and trigger_elevator are valid point entities.
            static const std::set<std::string> brushClasses = {
                "func_areaportal", "func_button", "func_conveyor", "func_door", "func_door_rotating",
                "func_door_secret", "func_door_secret2", "func_explosive", "func_killbox", "func_object",
                "func_plat", "func_plat2", "func_rotating", "func_train", "func_wall", "func_water",
                "trigger_hurt", "trigger_monsterjump", "trigger_once", "trigger_multiple", "trigger_push",
                "trigger_gravity", "trigger_teleport", "trigger_coop_relay"
            };
            if (!e.brushes && brushClasses.count(c))
                Error(prefix + c + " has no brushes");
        }
        if (!counts["info_player_start"]) Error(prefix + "missing player start");
        if (counts["info_player_coop"] < 3) Warn(prefix + "fewer than three co-op starts");
        if (destinations.empty() || destinations.count("")) Error(prefix + "missing changelevel destination");
        if (!next.empty() && !destinations.count(next)) Error(prefix + "missing planned exit to " + next);
        for (const auto &pair : sources)
        {
            const auto &t = pair.first;
            if (named.count(t)) continue;
            const auto msg = prefix + "unresolved target " + t;
            if (t.find("tak4_auto_") == 0 || t.find("tak4_gate_") == 0 || t.find("tak4_fix_") == 0)
                Error(msg);
            else Warn(msg);
        }
        for (const auto &e : entities)
        {
            const auto c = e.get("classname"), target = e.get("target"), id = e.get("targetname");
            if (c == "trigger_key")
            {
                const auto item = e.get("item");
                if (item.find("key_") != 0 || !counts[item]) Error(prefix + "missing pickup for " + item);
                if (++locks[item] == 2) Warn(prefix + "multiple consuming locks use " + item);
                if (target.find("tak4_gate_") != 0) continue;
                bool touch = false;
                for (const auto *s : sources[id])
                    if (s->get("classname") == "trigger_multiple" && s->brushes) touch = true;
                const auto &doors = named[target];
                if (!touch || doors.size() != 1 || doors.front()->get("classname") != "func_door" ||
                    doors.front()->get("wait") != "-1")
                    Error(prefix + "incomplete touch/key/door chain for " + target);
            }
            if (c == "func_door" && id.find("tak4_gate_") == 0)
            {
                const auto &inputs = sources[id];
                if (inputs.size() != 1 || inputs.front()->get("classname") != "trigger_key")
                    Error(prefix + "missing or bypassed key check for " + id);
            }
        }
        for (const auto &key : plannedKeys)
            if (!locks.count(key)) Error(prefix + "missing planned key trigger for " + key);
        if (freight)
        {
            int controllers = 0;
            for (const auto &e : entities)
            {
                const auto train = e.get("target"), control = e.get("targetname");
                if (e.get("classname") != "trigger_elevator" || train.find("_freight") == std::string::npos)
                    continue;
                ++controllers;
                const auto &car = named[train];
                if (car.size() != 1 || car.front()->get("classname") != "func_train" ||
                    car.front()->get("target") != train + "_0")
                    Error(prefix + "invalid freight train " + train);
                for (int i = 0; i < 3; ++i)
                {
                    const auto stop = train + "_" + std::to_string(i);
                    const auto &corner = named[stop];
                    int calls = 0, selectors = 0;
                    for (const auto *button : sources[control])
                        if (button->get("classname") == "func_button" && button->get("pathtarget") == stop)
                        {
                            // Pushable only: a health value would make the
                            // button shootable instead of +use-pressed.
                            if (!button->get("health").empty())
                                Error(prefix + "shootable freight button for stop " + stop);
                            // Landing calls face the landings (angle 0/180)
                            // and are fixed to the shaft. Car selectors
                            // face the player (angle 90), ride with the
                            // car via movewith=<train>, and are the single
                            // shared panel (one per destination). All must
                            // be touch buttons: no targetname (disables touch).
                            if (!button->get("targetname").empty())
                                Error(prefix + "freight button would not be touchable for stop " + stop);
                            if (button->get("angle") == "90")
                            {
                                ++selectors;
                                if (button->get("movewith") != train)
                                    Error(prefix + "freight selector does not move with car for stop " + stop);
                            }
                            else
                            {
                                ++calls;
                                if (!button->get("movewith").empty())
                                    Error(prefix + "landing call moves with car for stop " + stop);
                            }
                        }
                    if (corner.size() != 1 || corner.front()->get("classname") != "path_corner" ||
                        calls < 1 || selectors != 1)
                        Error(prefix + "incomplete freight stop or controls: " + stop);
                }
            }
            if (controllers != 1) Error(prefix + "expected one freight controller");
            else lines.push_back(prefix + "freight: 3 stops, landing calls and car-riding pushable selectors checked");
        }
        std::string summary = prefix + std::to_string(counts["info_player_start"]) + " SP / " +
            std::to_string(counts["info_player_coop"]) + " co-op starts, " +
            std::to_string(counts["trigger_key"]) + " key triggers; exits:";
        for (const auto &to : destinations) summary += " " + to;
        lines.push_back(summary);
    }

    void Quality(const std::string &name, const std::string &logfile,
                 const std::map<std::string,std::string> &props, bool invalid)
    {
        const auto prefix = name + ": quality v1 ";
        if (invalid || !props.count("tak4_check_rating") || !props.count("tak4_check_parts"))
        {
            lines.push_back(prefix + "unrated (invalid map or missing metrics)");
            return;
        }
        int faces = -1, visible = -1;
        std::ifstream input(logfile);
        std::string line;
        while (std::getline(input,line))
        {
            std::sscanf(line.c_str(), " faces: %d", &faces);
            std::sscanf(line.c_str(), " Average clusters visible: %d", &visible);
        }
        int score = std::atoi(props.at("tak4_check_rating").c_str());
        std::string parts = props.at("tak4_check_parts");
        if (faces > 0 && visible >= 0)
        {
            // Workload proxies only. Never pretend to measure runtime FPS.
            const int perf = 10 - std::clamp((faces-6000)/2000,0,5) - std::clamp((visible-200)/100,0,5);
            score += perf;
            parts += ", performance " + std::to_string(perf) + "/10 (" + std::to_string(faces) +
                     " faces, " + std::to_string(visible) + " avg visible clusters)";
        }
        else
        {
            score = (score*100+45)/90;
            parts += ", performance unmeasured (rescaled)";
        }
        if (props.count("tak4_check_incomplete"))
        {
            score = std::min(score, 25);
            parts += ", route unverified: capped at 25";
        }
        lines.push_back(prefix + std::to_string(score) + "/100 estimate; " + parts);
    }

    void CheckPack(int expected)
    {
        if (first.empty() || (expected > 0 && exits.size() != static_cast<size_t>(expected)))
            Error("unexpected map count: " + std::to_string(exits.size()) + " of " + std::to_string(expected));
        for (const auto &map : exits)
            for (const auto &to : map.second)
                if (!exits.count(to)) Error(map.first + ": unknown changelevel " + to);

        std::set<std::string> reached;
        std::vector<std::string> pending{first};
        while (!pending.empty())
        {
            auto name = pending.back();
            pending.pop_back();
            if (!reached.insert(name).second || !exits.count(name)) continue;
            for (const auto &to : exits.at(name)) pending.push_back(to);
        }
        for (const auto &map : exits)
            if (!reached.count(map.first)) Error(map.first + ": no route from " + first);
    }
};
} // namespace Tak4
