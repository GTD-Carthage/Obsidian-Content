#pragma once

// Check the final Valve 220 output, after CSG filtering and target rewrites.
#include "4TAK_solids.h"
#include <fstream>
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
#include <sstream>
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
        // Per-brush bounds (minx,miny,minz,maxx,maxy,maxz); rotor vertex
        // points are retained for the fan sweep check.
        std::vector<std::array<double, 6>> brush_boxes;
        // Per-brush face planes (nx,ny,nz,d), parallel to brush_boxes;
        // used for exact point-in-brush tests (bbox overreports on
        // sloped brushes).
        std::vector<std::vector<std::array<double, 4>>> brush_planes;
        std::vector<std::array<double, 3>> points;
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
        long faces = 0, line_no = 0;
        bool density_reported = false;
        std::map<std::string, int> texcounts;
        // Face planes (nx,ny,nz,d) of the brush being read; box corners
        // are recovered by intersecting plane triples (face points in
        // the file need not be box corners).
        std::vector<std::array<double, 4>> cur_planes;
        std::vector<Solids::Brush> fixed;
        std::vector<long> brush_lines;
        bool visible=false, excluded=false;
        std::string line;
        while (std::getline(in, line))
        {
            ++line_no;
            if (line.empty()) continue;
            if (line[0] == '{')
            {
                if (++depth == 1) entities.emplace_back();
                else if (depth == 2)
                {
                    entities.back().brushes = true;
                    cur_planes.clear();
                    visible=excluded=false;
                }
            }
            else if (line[0] == '}')
            {
                if (depth == 2 && cur_planes.size() >= 4)
                {
                    const auto &ent=entities.back();
                    const auto cls=ent.get("classname");
                    if (visible && !excluded && (cls=="worldspawn" ||
                        (cls=="func_wall" && ent.get("movewith").empty() &&
                         !std::atoi(ent.get("spawnflags").c_str()))))
                    {
                        Solids::Brush brush;
                        for (auto p:cur_planes)
                            brush.sides.push_back({{p[0],p[1],p[2]},p[3]});
                        if (brush.Build())
                        {
                            fixed.push_back(std::move(brush));
                            brush_lines.push_back(line_no);
                        }
                        else Error(prefix+"invalid fixed solid ending at line "+std::to_string(line_no));
                    }
                    auto cross3 = [](const std::array<double, 4> &A, const std::array<double, 4> &B) {
                        return std::array<double, 3>{A[1] * B[2] - A[2] * B[1],
                                                     A[2] * B[0] - A[0] * B[2],
                                                     A[0] * B[1] - A[1] * B[0]};
                    };
                    std::vector<std::array<double, 3>> corners;
                    const size_t np = cur_planes.size();
                    for (size_t i = 0; i < np; ++i)
                        for (size_t j = i + 1; j < np; ++j)
                            for (size_t k = j + 1; k < np; ++k)
                            {
                                const auto &A = cur_planes[i], &B = cur_planes[j], &C = cur_planes[k];
                                auto c23 = cross3(B, C), c31 = cross3(C, A), c12 = cross3(A, B);
                                const double det = A[0] * c23[0] + A[1] * c23[1] + A[2] * c23[2];
                                if (std::abs(det) < 1e-7) continue;
                                std::array<double, 3> p;
                                for (int t = 0; t < 3; ++t)
                                    p[t] = (A[3] * c23[t] + B[3] * c31[t] + C[3] * c12[t]) / det;
                                bool inside = true;
                                for (const auto &pl : cur_planes)
                                    if (pl[0] * p[0] + pl[1] * p[1] + pl[2] * p[2] - pl[3] > 0.05)
                                        inside = false;
                                if (!inside) continue;
                                bool dup = false;
                                for (const auto &q : corners)
                                    if (std::abs(q[0] - p[0]) < 0.02 && std::abs(q[1] - p[1]) < 0.02 &&
                                        std::abs(q[2] - p[2]) < 0.02)
                                        dup = true;
                                if (!dup) corners.push_back(p);
                            }
                    if (!corners.empty())
                    {
                        std::array<double, 6> bb = {1e30, 1e30, 1e30, -1e30, -1e30, -1e30};
                        for (const auto &p : corners)
                            for (int i = 0; i < 3; ++i)
                            {
                                bb[i] = std::min(bb[i], p[i]);
                                bb[i + 3] = std::max(bb[i + 3], p[i]);
                            }
                        entities.back().brush_boxes.push_back(bb);
                        entities.back().brush_planes.push_back(cur_planes);
                        if (entities.back().get("classname") == "func_rotating")
                            entities.back().points.insert(entities.back().points.end(),
                                                          corners.begin(), corners.end());
                    }
                    cur_planes.clear();
                }
                if (--depth < 0) break;
            }
            else if (depth == 1 && line[0] == '"')
            {
                auto split = line.find("\" \"");
                auto end = line.rfind('"');
                if (split != std::string::npos && end >= split + 3)
                    entities.back().fields[line.substr(1, split - 1)] = line.substr(split + 3, end - split - 3);
            }
            else if (depth == 2 && line[0] == '(')
            {
                // Texture density: UV axes must be unit, orthogonal to
                // each other and to the face plane, scales exactly 1x.
                std::istringstream ss(line);
                char c1, c2, c3, c4, c5, c6, b1, b2, b2b, b3;
                double ax, ay, az, bx2, by2, bz2, cx2, cy2, cz2;
                double ux, uy, uz, du, vx, vy, vz, dv, rotv, su, sv;
                std::string tex;
                ss >> c1 >> ax >> ay >> az >> c2 >> c3 >> bx2 >> by2 >> bz2 >> c4 >>
                   c5 >> cx2 >> cy2 >> cz2 >> c6 >> tex >> b1 >> ux >> uy >> uz >> du >>
                   b2 >> b2b >> vx >> vy >> vz >> dv >> b3 >> rotv >> su >> sv;
                const bool ok = !ss.fail();
                if (!ok)
                {
                    if (!density_reported)
                    {
                        Error(prefix + "unparseable face at line " + std::to_string(line_no));
                        density_reported = true;
                    }
                }
                else
                {
                    ++faces;
                    ++texcounts[tex];
                    int contents=0, surf=0;
                    ss >> contents >> surf;
                    visible |= !(surf & 0x80);
                    excluded |= (contents & 0x30038) != 0; // clips and liquids
                    // Match parse.js plane(): cross(p0-p1, p2-p1) gives
                    // outward normals for the writer's face winding.
                    const double e1x = ax - bx2, e1y = ay - by2, e1z = az - bz2;
                    const double e2x = cx2 - bx2, e2y = cy2 - by2, e2z = cz2 - bz2;
                    double nx = e1y * e2z - e1z * e2y, ny = e1z * e2x - e1x * e2z, nz = e1x * e2y - e1y * e2x;
                    const double nl = std::sqrt(nx * nx + ny * ny + nz * nz);
                    double err = 1e30;
                    if (nl > 0)
                    {
                        nx /= nl; ny /= nl; nz /= nl;
                        auto dot = [](double ax_, double ay_, double az_, double bx_, double by_, double bz_) {
                            return ax_ * bx_ + ay_ * by_ + az_ * bz_;
                        };
                        err = std::max({std::abs(dot(ux, uy, uz, ux, uy, uz) - 1),
                                        std::abs(dot(vx, vy, vz, vx, vy, vz) - 1),
                                        std::abs(dot(ux, uy, uz, vx, vy, vz)),
                                        std::abs(dot(ux, uy, uz, nx, ny, nz)),
                                        std::abs(dot(vx, vy, vz, nx, ny, nz)),
                                        std::abs(su - 1), std::abs(sv - 1)});
                    }
                    if (!(err < 1e-5) && !density_reported)
                    {
                        Error(prefix + "non-unit or skewed texture frame at line " +
                              std::to_string(line_no));
                        density_reported = true;
                    }
                    if (nl > 0)
                    {
                        const double d = nx * ax + ny * ay + nz * az;
                        cur_planes.push_back({nx, ny, nz, d});
                    }
                }
            }
        }
        // Two convex solids sharing positive area with equal outward
        // normals also share interior volume just behind that face.
        size_t overlaps=0;
        Solids::Pairs(fixed,[&](size_t a,size_t b){
            if (Solids::Subtract(fixed[a],fixed[b],nullptr) && ++overlaps<=5)
                Error(prefix+"overlapping fixed solids ending at lines "+
                      std::to_string(brush_lines[a])+" and "+std::to_string(brush_lines[b]));
        });
        lines.push_back(prefix+std::to_string(fixed.size())+" fixed solids, "+
                        std::to_string(overlaps)+" overlapping pairs");
        if (!faces) Error(prefix + "no faces in map");
        else lines.push_back(prefix + "texture density 1x checked (" + std::to_string(faces) + " faces)");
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
                "func_plat", "func_plat2", "func_rotating", "func_rotating_dh", "func_train",
                "func_trainbutton", "func_wall", "func_water",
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
        // Rotating brushes (func_rotating): the authored origin must
        // lie within the rotor brushes, and the swept cylinder around
        // the rotation axis must clear every world brush.  Axis follows
        // the game DLL spawnflag mapping: bit 4 (X_AXIS) rotates about
        // world Z, bit 8 (Y_AXIS) about world X, otherwise about Y.
        // Both axis bits set is ambiguous and rejected.
        for (const auto &e : entities)
        {
            if (e.get("classname") != "func_rotating")
                continue;
            if (e.brush_boxes.empty() || e.points.empty())
            {
                Error(prefix + "rotor has no usable brushes");
                continue;
            }
            double org[3] = {0, 0, 0};
            {
                std::istringstream os(e.get("origin"));
                if (!(os >> org[0] >> org[1] >> org[2]))
                {
                    Error(prefix + "rotor has no usable origin");
                    continue;
                }
            }
            const long sflags = std::strtol(e.get("spawnflags").c_str(), nullptr, 10);
            const bool ax_x = (sflags & 4) != 0, ax_y = (sflags & 8) != 0;
            if (ax_x && ax_y)
            {
                Error(prefix + "rotor has both axis flags set");
                continue;
            }
            const int axis = ax_x ? 2 : (ax_y ? 0 : 1);
            const int u = (axis + 1) % 3, v = (axis + 2) % 3;
            // Pivot inside the union of rotor brush bounds.
            {
                double mn[3] = {1e30, 1e30, 1e30}, mx[3] = {-1e30, -1e30, -1e30};
                for (const auto &bb : e.brush_boxes)
                    for (int i = 0; i < 3; ++i)
                    {
                        mn[i] = std::min(mn[i], bb[i]);
                        mx[i] = std::max(mx[i], bb[i + 3]);
                    }
                if (org[0] < mn[0] || org[0] > mx[0] ||
                    org[1] < mn[1] || org[1] > mx[1] ||
                    org[2] < mn[2] || org[2] > mx[2])
                    Error(prefix + "rotor origin outside its brushes");
            }
            double radius = 0, alo = 1e30, ahi = -1e30;
            for (const auto &p : e.points)
            {
                radius = std::max(radius, std::hypot(p[u] - org[u], p[v] - org[v]));
                alo = std::min(alo, p[axis]);
                ahi = std::max(ahi, p[axis]);
            }
            if (!(radius > 0))
                Error(prefix + "rotor has zero sweep radius");
            const auto &world = entities.front().brush_boxes;
            bool obstructed = false;
            for (const auto &wb : world)
            {
                if (wb[axis + 3] <= alo || wb[axis] >= ahi) continue;
                const double du = std::max({wb[u] - org[u], org[u] - wb[u + 3], 0.0});
                const double dv = std::max({wb[v] - org[v], org[v] - wb[v + 3], 0.0});
                if (std::hypot(du, dv) < radius) { obstructed = true; break; }
            }
            if (obstructed) Error(prefix + "rotor sweep obstructed");
        }
        // Machinery validation: elevator-controlled trains (per-stop
        // landing calls and car-riding selectors), roaming train path
        // chains, rotating doors, and touch-only movewith buttons.
        (void)freight;
        {
            std::set<std::string> elevator_trains;
            std::map<std::string, std::string> elevator_control;
            std::map<std::string, int> elevator_control_count;
            for (const auto &e : entities)
                if (e.get("classname") == "trigger_elevator")
                {
                    elevator_trains.insert(e.get("target"));
                    elevator_control[e.get("target")] = e.get("targetname");
                    elevator_control_count[e.get("target")]++;
                }
            // Movewith buttons must be touch buttons: a health value
            // would make them shootable, a targetname disables touch.
            // (func_trainbutton is the Lazarus car-panel variant.)
            for (const auto &e : entities)
            {
                if ((e.get("classname") != "func_button" &&
                     e.get("classname") != "func_trainbutton") || e.get("movewith").empty())
                    continue;
                if (!e.get("health").empty())
                    Error(prefix + "shootable movewith button for " + e.get("pathtarget"));
                if (!e.get("targetname").empty())
                    Error(prefix + "movewith button would not be touchable for " + e.get("pathtarget"));
            }
            for (const auto &e : entities)
            {
                if (e.get("classname") != "func_train")
                    continue;
                const auto train = e.get("targetname");
                if (train.empty())
                {
                    Error(prefix + "func_train without targetname");
                    continue;
                }
                // Follow the corner chain (a cycle is allowed).
                std::set<std::string> visited;
                std::string cur = e.get("target");
                bool chain_ok = true;
                while (!cur.empty() && !visited.count(cur))
                {
                    visited.insert(cur);
                    const auto &cn = named[cur];
                    if (cn.size() != 1 || cn.front()->get("classname") != "path_corner")
                    {
                        Error(prefix + "train " + train + " path missing corner " + cur);
                        chain_ok = false;
                        break;
                    }
                    cur = cn.front()->get("target");
                }
                if (chain_ok && elevator_trains.count(train))
                {
                    // each elevator train (freight lift, route trains)
                    // must have exactly one controller
                    if (elevator_control_count[train] != 1)
                        Error(prefix + "elevator train " + train + " controller count " +
                              std::to_string(elevator_control_count[train]));
                    const std::string &control = elevator_control[train];
                    const int errors_before = errors;
                    if (e.get("target") != train + "_0")
                        Error(prefix + "invalid elevator train " + train);
                    int stop_count = 0;
                    while (stop_count < 64 && named.count(train + "_" + std::to_string(stop_count)) &&
                           !named[train + "_" + std::to_string(stop_count)].empty())
                        ++stop_count;
                    if (stop_count < 2)
                        Error(prefix + "elevator has fewer than 2 stops: " + train);
                    for (int i = 0; i < stop_count; ++i)
                    {
                        const auto stop = train + "_" + std::to_string(i);
                        const auto &corner = named[stop];
                        int calls = 0, selectors = 0;
                        for (const auto *button : sources[control])
                            if ((button->get("classname") == "func_button" ||
                                 button->get("classname") == "func_trainbutton") &&
                                button->get("pathtarget") == stop)
                            {
                                // Classify by movewith, not angle: prefab
                                // rotation rewrites angles.  Selectors ride
                                // with the car; landing calls are fixed.
                                if (button->get("movewith") == train)
                                {
                                    ++selectors;
                                }
                                else if (button->get("movewith").empty())
                                {
                                    ++calls;
                                }
                                else
                                {
                                    Error(prefix + "elevator button moves with wrong entity for stop " + stop);
                                }
                            }
                        if (corner.size() != 1 || corner.front()->get("classname") != "path_corner" ||
                            calls < 1 || selectors != 1)
                            Error(prefix + "incomplete elevator stop or controls: " + stop);
                    }
                    if (errors == errors_before)
                        lines.push_back(prefix + "elevator: " + std::to_string(stop_count) +
                                        " stops, landing calls and car-riding pushable selectors checked");
                }
                else if (chain_ok && visited.size() < 2)
                {
                    Error(prefix + "train " + train + " path has fewer than 2 corners");
                }
            }
            // Rotating doors: origin inside the door brushes, a
            // positive distance, and unambiguous axis flags.
            for (const auto &e : entities)
            {
                if (e.get("classname") != "func_door_rotating")
                    continue;
                double org[3] = {0, 0, 0};
                {
                    std::istringstream os(e.get("origin"));
                    if (!(os >> org[0] >> org[1] >> org[2]))
                    {
                        Error(prefix + "rotating door has no usable origin");
                        continue;
                    }
                }
                if (!(std::strtod(e.get("distance").c_str(), nullptr) > 0))
                    Error(prefix + "rotating door without positive distance");
                const long sflags = std::strtol(e.get("spawnflags").c_str(), nullptr, 10);
                if ((sflags & 64) && (sflags & 128))
                    Error(prefix + "rotating door has both axis flags set");
                double mn[3] = {1e30, 1e30, 1e30}, mx[3] = {-1e30, -1e30, -1e30};
                for (const auto &bb : e.brush_boxes)
                    for (int i = 0; i < 3; ++i)
                    {
                        mn[i] = std::min(mn[i], bb[i]);
                        mx[i] = std::max(mx[i], bb[i + 3]);
                    }
                if (!e.brush_boxes.empty() &&
                    (org[0] < mn[0] || org[0] > mx[0] ||
                     org[1] < mn[1] || org[1] > mx[1] ||
                     org[2] < mn[2] || org[2] > mx[2]))
                    Error(prefix + "rotating door origin outside its brushes");
            }
        }
        // --- Map quality metrics (informational; see tools/seed_sweep.ps1) ---
        {
            // sliver world brushes (any dimension under 4 units)
            int slivers = 0;
            for (const auto &bb : entities.front().brush_boxes)
            {
                const double dx = bb[3] - bb[0], dy = bb[4] - bb[1], dz = bb[5] - bb[2];
                if (dx > 0 && dy > 0 && dz > 0 &&
                    std::min({dx,dy,dz}) < 4-Solids::eps) ++slivers;
            }
            // texture variety + dominant share
            int dominant = 0;
            for (const auto &kv : texcounts) dominant = std::max(dominant, kv.second);
            const int domPct = faces > 0 ? (int)(100.0 * dominant / faces) : 0;
            // lights: count and average intensity
            int nlights = 0, lightSum = 0;
            for (const auto &e : entities)
                if (e.get("classname") == "light")
                {
                    ++nlights;
                    lightSum += std::atoi(e.get("light").c_str());
                }
            const int avgLight = nlights ? lightSum / nlights : 0;
            lines.push_back(prefix + "geometry: " + std::to_string(slivers) +
                            " sliver brushes, " + std::to_string(texcounts.size()) +
                            " textures (dominant " + std::to_string(domPct) + "%), " +
                            std::to_string(nlights) + " lights avg " + std::to_string(avgLight));
            lines.push_back(prefix + "machinery: trains=" + std::to_string(counts["func_train"]) +
                            " conveyors=" + std::to_string(counts["func_conveyor"]) +
                            " elevators=" + std::to_string(counts["trigger_elevator"]) +
                            " doors=" + std::to_string(counts["func_door"] + counts["func_door_rotating"]) +
                            " buttons=" + std::to_string(counts["func_button"] + counts["func_trainbutton"]) +
                            " rotors=" + std::to_string(counts["func_rotating"] + counts["func_rotating_dh"]));
            // Buried-entity audit: monster/item/key spots inside a
            // world brush (placement should sit on a surface).
            int buried = 0;
            std::string first_buried;
            for (const auto &e : entities)
            {
                const std::string c = e.get("classname");
                if (c.rfind("monster_", 0) != 0 && c.rfind("item_", 0) != 0 &&
                    c.rfind("key_", 0) != 0)
                    continue;
                double ox = 0, oy = 0, oz = 0;
                {
                    std::istringstream os(e.get("origin"));
                    if (!(os >> ox >> oy >> oz)) continue;
                }
                const auto &wboxes = entities.front().brush_boxes;
                const auto &wplanes = entities.front().brush_planes;
                for (size_t bi = 0; bi < wboxes.size(); ++bi)
                {
                    const auto &bb = wboxes[bi];
                    if (!(ox > bb[0] + 2 && ox < bb[3] - 2 &&
                          oy > bb[1] + 2 && oy < bb[4] - 2 &&
                          oz > bb[2] + 2 && oz < bb[5] - 2))
                        continue;
                    // exact point-in-convex-brush via face planes
                    // (bbox alone overreports on sloped brushes)
                    bool inside = bi < wplanes.size() && wplanes[bi].size() >= 4;
                    if (inside)
                    {
                        for (const auto &pl : wplanes[bi])
                        {
                            if (pl[0] * ox + pl[1] * oy + pl[2] * oz - pl[3] > -2)
                            {
                                inside = false;
                                break;
                            }
                        }
                    }
                    if (inside)
                    {
                        ++buried;
                        if (first_buried.empty())
                            first_buried = c + " at " + e.get("origin");
                        break;
                    }
                }
            }
            if (buried)
                Warn(prefix + std::to_string(buried) + " monster/item/key spots buried in world brushes (first: " +
                     first_buried + ")");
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
