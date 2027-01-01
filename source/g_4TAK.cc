//------------------------------------------------------------------------
//  LEVEL building - 4TAK format
//------------------------------------------------------------------------

#include "g_4TAK.h"

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <map>
#include <set>
#include <string>
#include <vector>

#include "csg_main.h"
#include "csg_local.h"
#include "lib_util.h"
#include "lib_pak.h"
#include "m_cookie.h"
#include "m_lua.h"
#include "m_trans.h"
#include "main.h"
#include "nav_4TAK.h"
#include "4TAK_assets.h"
#include "4TAK_checks.h"
#include "4TAK_map.h"
#include "sys_debug.h"

namespace fs = std::filesystem;

#ifndef OBSIDIAN_CONSOLE_ONLY
extern std::string DLG_OutputFilename(const char *ext, const char *preset);
#endif

namespace Tak4
{

namespace
{

std::string SanitizeMapName(const std::string &name)
{
    std::string result;

    for (char c : name)
    {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-')
        {
            result.push_back(c);
        }
        else
        {
            result.push_back('_');
        }
    }

    if (result.empty())
    {
        result = "level";
    }

    return result;
}

std::string FormatVec(double x, double y, double z)
{
    char buffer[256];
    snprintf(buffer, sizeof(buffer), "%g %g %g", x, y, z);
    return buffer;
}

std::string EnvOr(const char *name, const std::string &fallback)
{
    const char *value = std::getenv(name);

    if (value && *value)
    {
        return value;
    }

    return fallback;
}

int ParamIntOr(const char *name, int fallback)
{
    const std::string value = ob_param_or(name, "");
    return value.empty() ? fallback : StringToInt(value);
}

double ParamDoubleOr(const char *name, double fallback)
{
    const std::string value = ob_param_or(name, "");
    return value.empty() ? fallback : StringToDouble(value);
}

bool IsAutoPath(const std::string &value)
{
    return value.empty() || value == "auto";
}

std::string CompilerFlags()
{
    // an explicit environment override wins
    std::string flags = EnvOr("TAK4TOOL_FLAGS", "");

    if (!flags.empty())
    {
        return flags;
    }

    flags = "-bsp -qbsp";

    const std::string vis = ob_param_or("tak4_compile_vis", "fast");

    if (vis != "none")
    {
        flags += " -vis";

        if (vis != "full")
        {
            flags += " -fast";
        }
    }

    // Use VIS to cull distant lights during RAD when available.
    if (ob_param_or("tak4_compile_rad", "no") == "yes")
    {
        flags += " -rad";
        if (vis == "none") flags += " -nopvs";

        const int ambient = std::clamp(ParamIntOr("tak4_ambient", 0), 0, 255);
        const int choplight = std::clamp(ParamIntOr("tak4_choplight", 240), 32, 1024);
        const int bounce = std::clamp(ParamIntOr("tak4_bounce", 4), 0, 8);
        const double blend = std::clamp(ParamDoubleOr("tak4_blend", 1.0), 0.0, 2.0);
        const int sun_diffuse = std::clamp(ParamIntOr("tak4_sundiffuse", 30), 0, 90);
        const int blend_angle = std::clamp(ParamIntOr("tak4_blendangle", 61), 0, 180);
        const int dirt = std::clamp(ParamIntOr("tak4_dirt", 0), 0, 1);
        const int max_light = std::clamp(ParamIntOr("tak4_maxlight", 255), 0, 255);
        const int smooth = std::clamp(ParamIntOr("tak4_smooth", 61), 0, 90);
        const int subdiv = std::clamp(ParamIntOr("tak4_subdiv", 64), 16, 256);

        flags += " -ambient " + std::to_string(ambient);
        flags += " -choplight " + std::to_string(choplight);
        flags += " -bounce " + std::to_string(bounce);
        flags += " -blend " + std::to_string(blend);
        flags += " -sundiffuse " + std::to_string(sun_diffuse);
        flags += " -blendangle " + std::to_string(blend_angle);
        flags += " -dirt " + std::to_string(dirt);
        flags += " -maxlight " + std::to_string(max_light);
        flags += " -smooth " + std::to_string(smooth);
        flags += " -subdiv " + std::to_string(subdiv);

        if (ParamIntOr("tak4_extra_samples", 0) != 0)
        {
            flags += " -extra";
        }
    }

    const int threads = std::clamp(ParamIntOr("tak4_compile_threads", 0), 0, 32);

    if (threads > 0)
    {
        flags += " -threads " + std::to_string(threads);
    }

    const int chop = std::clamp(ParamIntOr("tak4_chop", 240), 32, 1024);

    if (chop > 0)
    {
        flags += " -chop " + std::to_string(chop);
    }

    const std::string extra = ob_param_or("tak4_compile_extra", "none");
    if (!extra.empty() && extra != "none")
    {
        flags += " " + extra;
    }

    return flags;
}

bool PointInBrushXY(const csg_brush_c *B, double x, double y)
{
    const int n = static_cast<int>(B->verts.size());
    bool      inside = false;

    for (int i = 0; i < n; i++)
    {
        const brush_vert_c *A = B->verts[i];
        const brush_vert_c *C = B->verts[(i + 1) % n];

        if ((A->y > y) != (C->y > y))
        {
            const double xint = A->x + (y - A->y) * (C->x - A->x) / (C->y - A->y);

            if (x < xint)
            {
                inside = !inside;
            }
        }
    }

    return inside;
}

bool FindValidFloor(double x, double y, double want, double *out_top)
{
    bool   found = false;
    double best = 0;
    double best_dist = 1e9;

    for (const csg_brush_c *B : all_brushes)
    {
        if (!B || B->bkind != BKIND_Solid)
        {
            continue;
        }

        if (!PointInBrushXY(B, x, y))
        {
            continue;
        }

        const double top  = B->t.CalcZ(x, y);
        const double dist = std::fabs(top - want);

        if (dist > 512 || dist >= best_dist)
        {
            continue;
        }

        bool blocked = false;

        for (int h = 8; h <= 56; h += 16)
        {
            if (CSG_PointIsSolid(x, y, top + h))
            {
                blocked = true;
                break;
            }
        }

        if (blocked)
        {
            continue;
        }

        best = top;
        best_dist = dist;
        found = true;
    }

    if (found)
    {
        *out_top = best;
    }

    return found;
}

// Put player starts on a real floor with headroom instead of leaving
// them floating in the sealing void.
void SnapPlayerStart(csg_entity_c *E)
{
    if (!E)
    {
        return;
    }

    if (E->id != "info_player_start" && E->id != "info_player_coop")
    {
        return;
    }

    const double want = E->z - 24;

    const auto try_at = [&](double x, double y, double *out_z) -> bool
    {
        double top;

        if (!FindValidFloor(x, y, want, &top))
        {
            return false;
        }

        *out_z = top + 24;
        return true;
    };

    {
        double top = 0;
        bool   floor = FindValidFloor(E->x, E->y, want, &top);

        LogPrint("4TAK: start %s @ %g %g %g : floor=%d top=%g\n", E->id.c_str(), E->x, E->y, E->z,
                 floor ? 1 : 0, top);
    }

    double new_z;

    if (try_at(E->x, E->y, &new_z))
    {
        if (std::fabs(new_z - E->z) > 1)
        {
            LogPrint("4TAK: snapped start z %g -> %g\n", E->z, new_z);
        }

        E->z = new_z;
        return;
    }

    for (int r = 32; r <= 192; r += 32)
    {
        for (int dx = -r; dx <= r; dx += 32)
        {
            for (int dy = -r; dy <= r; dy += 32)
            {
                if (std::max(std::abs(dx), std::abs(dy)) != r)
                {
                    continue;
                }

                if (try_at(E->x + dx, E->y + dy, &new_z))
                {
                    LogPrint("4TAK: moved start by %d,%d to z=%g\n", dx, dy, new_z);
                    E->x += dx;
                    E->y += dy;
                    E->z = new_z;
                    return;
                }
            }
        }
    }

    LogPrint("4TAK: WARNING: no floor found for start at %g %g %g\n", E->x, E->y, E->z);
}

bool EntityFree(double x, double y, double z)
{
    for (int h = 4; h <= 60; h += 8)
    {
        if (CSG_PointIsSolid(x, y, z + h))
        {
            return false;
        }

        // The region BSP misses brushes CSG dropped (void sectors);
        // test the raw brush list directly so buried spots in such
        // brushes are still detected and repaired below.  Rail and
        // trigger-kind brushes are solid geometry in the written
        // map too; only liquids and light brushes are non-blocking.
        for (csg_brush_c *B : all_brushes)
        {
            if (!B || B->bkind == BKIND_Liquid || B->bkind == BKIND_Light)
            {
                continue;
            }
            if (B->ContainsPoint((float)x, (float)y, (float)(z + h)))
            {
                return false;
            }
        }
    }

    return true;
}

bool EntityNeedsGround(const std::string &id)
{
    return id.compare(0, 8, "monster_") == 0 || id.compare(0, 5, "item_") == 0 ||
           id.compare(0, 7, "weapon_") == 0 || id.compare(0, 5, "ammo_") == 0 ||
           id.compare(0, 4, "key_") == 0;
}

// Returns false when the entity could not be placed.
bool PlaceGroundEntity(csg_entity_c *E)
{
    if (EntityFree(E->x, E->y, E->z))
    {
        return true;
    }

    // lift out of the floor
    for (int dz = 16; dz <= 64; dz += 16)
    {
        if (EntityFree(E->x, E->y, E->z + dz))
        {
            E->z += dz;
            return true;
        }
    }

    // move sideways
    for (int r = 32; r <= 192; r += 32)
    {
        for (int dx = -r; dx <= r; dx += 32)
        {
            for (int dy = -r; dy <= r; dy += 32)
            {
                if (std::max(std::abs(dx), std::abs(dy)) != r)
                {
                    continue;
                }

                // Empty space outside a thin wall also passes EntityFree.
                // Keep lateral relocations on a walkable surface within
                // one 4TAK step of the original floor.
                const double x = E->x + dx, y = E->y + dy;
                double floor;
                if (FindValidFloor(x, y, E->z - 24, &floor) &&
                    std::fabs(floor - (E->z - 24)) <= 18 &&
                    EntityFree(x, y, floor + 24))
                {
                    E->x = x;
                    E->y = y;
                    E->z = floor + 24;
                    return true;
                }
            }
        }
    }

    return false;
}

// Map every key naming layer (abstract game name or 4TAK classname)
// onto the single classname written into the map.
std::string CanonicalKeyName(const std::string &name)
{
    if (name.empty())
    {
        return "";
    }

    // already a 4TAK key classname
    if (name.compare(0, 4, "key_") == 0)
    {
        return name;
    }

    static const std::map<std::string, std::string> aliases = {
        {"k_red", "key_red_key"},       {"ks_red", "key_red_key"},
        {"k_blue", "key_blue_key"},     {"ks_blue", "key_blue_key"},
        {"k_yellow", "key_yellow_key"}, {"ks_yellow", "key_yellow_key"},
        {"k_cd", "key_data_cd"},        {"k_pass", "key_pass"},
        {"k_cube", "key_power_cube"},   {"k_pyr", "key_pyramid"},
    };

    const auto it = aliases.find(name);

    return (it == aliases.end()) ? "" : it->second;
}

// Prefer a visible locked door. If the original heading faces a nearby
// wall, frame the longest open approach instead. Do not move the starts.
void FaceApproach(csg_entity_c *E, const std::map<csg_entity_c *, std::vector<const csg_brush_c *>> &linked)
{
    if (!E || (E->id != "info_player_start" && E->id != "info_player_coop")) return;
    const double rad = std::acos(-1.0) / 180;
    const auto clear = [&](double angle, double dist) {
        return !CSG_TraceRay(E->x, E->y, E->z+22, E->x+dist*std::cos(angle*rad),
                             E->y+dist*std::sin(angle*rad), E->z+22, "visibility");
    };
    double best = 1536, heading = E->props.getDouble("angle");
    for (const auto &entry : linked)
    {
        if (entry.first->id != "func_door" || entry.first->props.getStr("key").empty()) continue;
        const auto *B = entry.second.front();
        const double dx = (B->min_x+B->max_x)/2 - E->x, dy = (B->min_y+B->max_y)/2 - E->y;
        const double distance = std::hypot(dx,dy), angle = std::atan2(dy,dx)/rad;
        if (distance > 48 && distance < best && E->z+22 > B->b.z && E->z+22 < B->t.z &&
            clear(angle,distance-24))
        {
            best = distance;
            heading = angle;
        }
    }
    if (best == 1536)
    {
        if (clear(heading,192)) return;
        double longest = 0;
        for (int angle = 0; angle < 360; angle += 45)
        {
            for (int d = 64; d <= 1024 && clear(angle,d); d += 64)
            {
                if (d > longest) { longest = d; heading = angle; }
            }
        }
    }
    E->props.Add("angle", std::to_string((int(std::round(heading))+360)%360));
}

// A named door has no automatic touch trigger. A repeatable volume lets
// players try again after fetching the key, from either side of the leaf.
void WriteKeyTrigger(MapWriter &writer, const std::vector<const csg_brush_c *> &brushes,
                     const std::string &item, const std::string &gate, const std::string &check)
{
    double lo[] = {1e9, 1e9, 1e9}, hi[] = {-1e9, -1e9, -1e9};
    for (const auto *B : brushes)
    {
        for (const auto *P : B->verts)
        {
            lo[0] = std::min(lo[0], P->x);
            lo[1] = std::min(lo[1], P->y);
            lo[2] = std::min(lo[2], B->b.CalcZ(P->x, P->y));
            hi[0] = std::max(hi[0], P->x);
            hi[1] = std::max(hi[1], P->y);
            hi[2] = std::max(hi[2], B->t.CalcZ(P->x, P->y));
        }
    }
    const int axis = hi[0]-lo[0] < hi[1]-lo[1] ? 0 : 1;
    lo[axis] -= 40;
    hi[axis] += 40;
    writer.EntityBegin("trigger_multiple");
    writer.EntityKey("target", check);
    writer.EntityKey("wait", "0.5");
    writer.TriggerBox(lo, hi);
    writer.EntityEnd();
    writer.EntityBegin("trigger_key");
    writer.EntityKey("origin", FormatVec((lo[0]+hi[0])/2, (lo[1]+hi[1])/2, lo[2]+32));
    writer.EntityKey("targetname", check);
    writer.EntityKey("item", item);
    writer.EntityKey("target", gate);
    writer.EntityEnd();
}

// Guarantee that every keyed door that makes it into the map has its key
// item somewhere in the map.  Key identity is canonical here, so a key is
// only ever added when its classname is genuinely absent.
void EnsureDoorKeys(const std::map<csg_entity_c *, std::vector<const csg_brush_c *>> &linked,
                    const std::set<csg_entity_c *> &                              drop_entities,
                    const std::set<std::string> &                                 live_targetnames)
{
    std::set<std::string> have;

    for (csg_entity_c *E : all_entities)
    {
        if (!E || drop_entities.count(E))
        {
            continue;
        }

        const std::string k = CanonicalKeyName(E->id);

        if (!k.empty())
        {
            have.insert(k);
        }
    }

    std::vector<csg_entity_c *> added;

    for (csg_entity_c *E : all_entities)
    {
        if (!E || E->id != "func_door")
        {
            continue;
        }

        // a brush entity whose brushes were consumed will not be written
        if (!E->props.getStr("link_id").empty() && linked.find(E) == linked.end())
        {
            continue;
        }

        // a door whose auto-wired target is gone will not be written
        const std::string target = E->props.getStr("target");

        if (StringPrefixCompare(target, "tak4_auto_") == 0 && live_targetnames.find(target) == live_targetnames.end())
        {
            continue;
        }

        const std::string raw = E->props.getStr("key");

        if (raw.empty())
        {
            continue;
        }

        const std::string k = CanonicalKeyName(raw);

        if (k.empty())
        {
            LogPrint("4TAK: WARNING: door has unknown key '%s'\n", raw.c_str());
            continue;
        }

        // keep the door and the key item on the same name
        if (k != raw)
        {
            E->props.Add("key", k);
        }

        if (have.count(k))
        {
            continue;
        }

        csg_entity_c *K = new csg_entity_c();

        K->id = k;
        K->x  = E->x;
        K->y  = E->y;
        K->z  = E->z + 24;

        K->props.Add("angle", "0");

        if (!PlaceGroundEntity(K))
        {
            LogPrint("4TAK: WARNING: no room for key %s near door\n", k.c_str());
            delete K;
            continue;
        }

        added.push_back(K);
        have.insert(k);

        LogPrint("4TAK: added missing key %s near door\n", k.c_str());
    }

    for (csg_entity_c *K : added)
    {
        all_entities.push_back(K);
    }
}

std::string LowerASCII(std::string_view text)
{
    std::string result(text);
    for (char &c : result)
        c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return result;
}

bool HasWarningWord(const std::string &lower)
{
    const std::string word = "warning";
    for (size_t pos = lower.find(word); pos != std::string::npos; pos = lower.find(word, pos + 1))
    {
        const size_t end = pos + word.size();
        const bool before = (pos == 0) || !std::isalpha(static_cast<unsigned char>(lower[pos - 1]));
        const bool after = (end == lower.size()) || !std::isalpha(static_cast<unsigned char>(lower[end]));
        if (before && after) return true;
    }
    return false;
}

std::string WarningCategory(const std::string &line, const std::string &next)
{
    std::string text = line;
    // A few warnings put their description on the following line.
    std::string remainder = text;
    for (const char *token : {"warning", "-", "!", ":", " ", "\t"})
    {
        size_t pos;
        while ((pos = remainder.find(token)) != std::string::npos)
            remainder.erase(pos, std::char_traits<char>::length(token));
    }
    if (remainder.empty() && !next.empty())
        text += " " + next;

    auto has = [&text](const char *phrase) { return text.find(phrase) != std::string::npos; };
    if (has("ammo may be low")) return "low_ammo";
    if (has("health may be low")) return "low_health";
    if (has("dull map")) return "dull_map";
    if (has("unable to place nice item")) return "unplaced_nice_item";
    if (has("unable to place weapon")) return "unplaced_weapon";
    if (has("could not add a secret exit")) return "unplaced_secret_exit";
    if (has("using replacement boss")) return "replacement_boss";
    if (has("cannot place boss monster")) return "unplaced_boss";
    if (has("access pads required")) return "access_pads";
    if (has("layout metrics failing")) return "layout_metrics";
    if (has("nav exit isolated")) return "nav_exit_isolated";
    if (has("upper nodes unreachable")) return "nav_upper_unreachable";
    if (has("exit room") && has("not reach")) return "nav_exit_unreachable";
    if (has("multiple conns")) return "exit_multiple_connections";
    if (has("no diagonal found")) return "missing_window_diagonal";
    if (has("cave steps failed")) return "cave_steps";
    if (has("no floor found for start")) return "start_no_floor";
    if (has("door has unknown key")) return "unknown_door_key";
    if (has("no room for key")) return "key_no_room";
    if (has("no usable sinks")) return "missing_sinks";
    if (has("no street sinks")) return "missing_street_sinks";
    if (has("no fence_posts")) return "missing_fence_posts";
    if (has("skybox")) return "missing_skybox";
    if (has("unresolved target")) return "unresolved_target";
    if (has("accepting with warning")) return "accepting_with_warning";
    return "other";
}

struct GenerationWarnings
{
    std::map<std::string, int> by_type;
    int total = 0;

    void Observe(std::string_view chunk)
    {
        std::vector<std::string> lines;
        size_t start = 0;
        while (start <= chunk.size())
        {
            size_t end = chunk.find('\n', start);
            if (end == std::string_view::npos) end = chunk.size();
            std::string line(chunk.substr(start, end - start));
            if (!line.empty() && line.back() == '\r') line.pop_back();
            lines.push_back(LowerASCII(line));
            if (end == chunk.size()) break;
            start = end + 1;
        }

        for (size_t i = 0; i < lines.size(); ++i)
        {
            const std::string &line = lines[i];
            if (!HasWarningWord(line)) continue;
            // The dull-map warning spans two printed lines with the same
            // marker; count the pair as the single warning it is.
            if (line.find("room variety, secrets, landmarks") != std::string::npos)
                continue;

            size_t begin = line.find_first_not_of(" \t");
            if (begin != std::string::npos &&
                (line.compare(begin, 11, "4tak check:") == 0 ||
                 line.compare(begin, 6, "check=") == 0))
                continue;

            ++total;
            const std::string next = (i + 1 < lines.size()) ? lines[i + 1] : "";
            ++by_type[WarningCategory(line, next)];
        }
    }
};

void ObserveGenerationLog(std::string_view chunk, void *data)
{
    static_cast<GenerationWarnings *>(data)->Observe(chunk);
}

} // namespace

class game_interface_c : public ::game_interface_c
{
  private:
    std::string filename;
    std::string pak_filename;
    std::string work_dir;

    bool first_level;
    bool keep_build;
    bool compile_failed;

    int          level_index;
    int          level_total;
    int64_t      start_time;

    std::string level_name;
    std::string level_desc;

    std::map<std::string, std::string> level_props;
    std::map<std::string, int>         used_names;
    BuildChecks checks;
    GenerationWarnings generation_warnings;
    bool strict_nav = false;

  public:
    game_interface_c()
        : filename(), pak_filename(), work_dir(), first_level(true), keep_build(true), compile_failed(false),
          level_index(0), level_total(0), start_time(0), level_name(), level_desc(), level_props(), used_names(),
          generation_warnings(), strict_nav(false)
    {
    }

    void WriteStatus(const char *phase);

    bool Start(const char *preset) override;
    bool Finish(bool build_ok) override;

    void        BeginLevel() override;
    void        EndLevel() override;
    void        Property(std::string key, std::string value) override;
    std::string Filename() override;
};

void game_interface_c::WriteStatus(const char *phase)
{
    std::string path = filename;

    if (!path.empty())
    {
        ReplaceExtension(path, ".status.txt");
    }
    else
    {
        path = "obsidian.status.txt";
    }

    FILE *fp = FileOpen(path, "w");

    if (fp)
    {
        const unsigned long elapsed = static_cast<unsigned long>((TimeGetMillies() - start_time) / 1000);
        std::string seed = string_seed.empty() ? std::to_string(next_rand_seed) : string_seed;
        for (char &c : seed)
            if (c == '\r' || c == '\n') c = ' ';

        fprintf(fp, "game=4TAK\n");
        fprintf(fp, "output=%s\n", filename.c_str());
        fprintf(fp, "seed=%s\n", seed.c_str());
        fprintf(fp, "phase=%s\n", phase);
        fprintf(fp, "level_index=%d\n", level_index);
        fprintf(fp, "level_total=%d\n", level_total);
        fprintf(fp, "level_name=%s\n", level_name.c_str());
        fprintf(fp, "elapsed=%lu\n", elapsed);
        fprintf(fp, "generation_warnings=%d\n", generation_warnings.total);
        for (const auto &entry : generation_warnings.by_type)
            fprintf(fp, "generation_warning=%s: %d\n", entry.first.c_str(), entry.second);
        fprintf(fp, "check_errors=%d\ncheck_warnings=%d\n", checks.errors, checks.warnings);
        for (const auto &line : checks.lines)
            fprintf(fp, "check=%s\n", line.c_str());

        fclose(fp);
    }

    LogPrint("PROGRESS level=%d/%d phase=%s\n", level_index, level_total, phase);
}

bool game_interface_c::Start(const char *preset)
{
    first_level = true;
    used_names.clear();
    compile_failed = false;
    checks = {};
    strict_nav = EnvOr("TAK4_STRICT_NAV", "0") == "1" ||
                 std::string(ob_param_or("tak4_strict_nav", "0")) == "1";

    csg_entity_warnings = false;

    keep_build = StringToInt(ob_param_or("tak4_keep_build", "1")) != 0;

    if (batch_mode)
    {
        if (IsPathAbsolute(batch_output_file))
        {
            filename = batch_output_file;
        }
        else
        {
            filename = PathAppend(CurrentDirectoryGet(), batch_output_file);
        }
    }
    else
    {
#ifndef OBSIDIAN_CONSOLE_ONLY
        filename = DLG_OutputFilename("pak", preset);
#endif
    }

    if (filename.empty())
    {
        ProgStatus("%s", _("Cancelled"));
        return false;
    }

    // 4TAK output is always a Quake II PAK archive.
    pak_filename = filename;
    ReplaceExtension(pak_filename, ".pak");
    filename = pak_filename;

    work_dir = pak_filename;

    const std::string::size_type dot = work_dir.find_last_of('.');

    if (dot != std::string::npos)
    {
        work_dir.erase(dot);
    }

    work_dir += "_build";

    std::error_code ec;

    if (!pak_filename.empty())
    {
        fs::remove_all(fs::path(work_dir), ec);
        ec.clear();
    }

    fs::create_directories(fs::path(work_dir) / "maps", ec);

    if (ec)
    {
        LogPrint("4TAK: cannot create output directory %s : %s\n", work_dir.c_str(), ec.message().c_str());
        return false;
    }

    LogPrint("4TAK: output directory %s\n", work_dir.c_str());

    start_time = TimeGetMillies();
    level_index = 0;
    level_total = 0;
    generation_warnings.by_type.clear();
    generation_warnings.total = 0;
    LogSetObserver(ObserveGenerationLog, &generation_warnings);
    WriteStatus("start");

    return true;
}

bool game_interface_c::Finish(bool build_ok)
{
    LogSetObserver(nullptr, nullptr);
    LogPrint("4TAK: finish (%d)\n", build_ok);

    if (build_ok) checks.CheckPack(level_total);
    for (const auto &line : checks.lines)
        LogPrint("4TAK CHECK: %s\n", line.c_str());
    LogPrint("4TAK CHECK: %d errors, %d warnings\n", checks.errors, checks.warnings);
    if (checks.errors) build_ok = false;

    if (compile_failed)
    {
        LogPrint("4TAK: a map failed to compile\n");
        build_ok = false;
    }

    WriteStatus(build_ok ? "packing" : "failed");

    if (!build_ok)
    {
        return false;
    }

    if (pak_filename.empty())
    {
        Recent_AddFile(RECG_Output, work_dir);
        return true;
    }

    const std::string temp_pak = pak_filename + ".tmp";
    if (FileExists(temp_pak))
        FileDelete(temp_pak);

    if (!PAKF_OpenWrite(temp_pak))
    {
        LogPrint("4TAK: could not create %s\n", temp_pak.c_str());
        WriteStatus("failed");
        return false;
    }

    bool ok = true;

    std::error_code ec;

    for (const auto &entry : fs::recursive_directory_iterator(fs::path(work_dir), ec))
    {
        if (!entry.is_regular_file())
        {
            continue;
        }

        const std::string full = entry.path().string();
        std::string       rel  = fs::relative(entry.path(), fs::path(work_dir)).generic_string();

        // the extracted baseq2 assets are compiler input, not part of the PAK
        if (rel == "_tak4assets" || rel.rfind("_tak4assets/", 0) == 0)
        {
            continue;
        }

        const auto has_prefix = [&rel](const char *prefix) {
            return rel.rfind(prefix, 0) == 0;
        };
        const std::string extension = entry.path().extension().string();
        const bool compiled_map = has_prefix("maps/") && extension == ".bsp";
        const bool navigation = has_prefix("bots/navigation/") && extension == ".nav";
        const bool runtime_asset = has_prefix("textures/") || has_prefix("pics/") ||
                                   has_prefix("sound/") || has_prefix("models/") ||
                                   has_prefix("env/") || has_prefix("music/");
        if (!compiled_map && !navigation && !runtime_asset)
        {
            continue;
        }

        if (!PAKF_AddFile(full, rel))
        {
            LogPrint("4TAK: failed to add %s to %s\n", full.c_str(), temp_pak.c_str());
            ok = false;
            break;
        }
    }

    if (!PAKF_CloseWrite())
    {
        LogPrint("4TAK: failed to finish %s\n", temp_pak.c_str());
        ok = false;
    }

    std::error_code pack_ec;
    if (ok)
    {
        fs::remove(fs::path(pak_filename), pack_ec);
        if (!pack_ec)
            fs::rename(fs::path(temp_pak), fs::path(pak_filename), pack_ec);
        if (pack_ec)
        {
            LogPrint("4TAK: failed to install %s : %s\n", pak_filename.c_str(), pack_ec.message().c_str());
            ok = false;
        }
    }

    if (!ok)
    {
        std::error_code cleanup_ec;
        fs::remove(fs::path(temp_pak), cleanup_ec);
    }

    if (ok)
    {
        Recent_AddFile(RECG_Output, pak_filename);

        if (!keep_build)
        {
            std::error_code rm_ec;
            fs::remove_all(fs::path(work_dir), rm_ec);
        }
    }

    WriteStatus(ok ? "done" : "failed");

    return ok;
}

void game_interface_c::BeginLevel()
{
    level_name.clear();
    level_desc.clear();
    level_props.clear();

    WriteStatus("level_begin");
}

void game_interface_c::Property(std::string key, std::string value)
{
    if (StringCompare(key, "level_name") == 0)
    {
        level_name = value;
    }
    else if (StringCompare(key, "description") == 0)
    {
        level_desc = value;
    }
    else if (StringCompare(key, "sub_format") == 0 || StringCompare(key, "offset_map") == 0 ||
             StringCompare(key, "ef_solid_type") == 0 || StringCompare(key, "ef_liquid_type") == 0 ||
             StringCompare(key, "ef_thing_mode") == 0)
    {
        // Doom-only properties
    }
    else if (StringCompare(key, "level_count") == 0)
    {
        level_total = StringToInt(value);
    }
    else
    {
        level_props[key] = value;
    }
}

std::string game_interface_c::Filename()
{
    return filename;
}

void game_interface_c::EndLevel()
{
    if (level_name.empty())
    {
        FatalError("Script problem: did not set level name!\n");
    }

    CSG_BSP(1.0);

    std::vector<const csg_brush_c *>                   world_brushes;
    std::map<csg_entity_c *, std::vector<const csg_brush_c *>> linked;

    struct light_info_t
    {
        double x, y, z;
        int    value;
    };

    std::vector<light_info_t> lights;

    for (csg_brush_c *B : all_brushes)
    {
        if (!B)
        {
            continue;
        }

        if (B->bkind == BKIND_Light)
        {
            double mx = 0, my = 0;

            for (const brush_vert_c *V : B->verts)
            {
                mx += V->x;
                my += V->y;
            }

            if (!B->verts.empty())
            {
                mx /= static_cast<double>(B->verts.size());
                my /= static_cast<double>(B->verts.size());
            }

            const double z = (B->b.CalcZ(mx, my) + B->t.CalcZ(mx, my)) * 0.5;

            int value = 0;
            value     = std::max(value, B->b.face.getInt("light_add", 0));
            value     = std::max(value, B->t.face.getInt("light_add", 0));

            for (const brush_vert_c *V : B->verts)
            {
                value = std::max(value, V->face.getInt("light_add", 0));
            }

            if (value <= 0)
            {
                value = 128;
            }

            lights.push_back({mx, my, z, value});
            continue;
        }

        if (B->bkind == BKIND_Trigger)
        {
            // TODO: convert Doom trigger lines into 4TAK trigger brush entities
            continue;
        }

        if (B->link_ent)
        {
            linked[B->link_ent].push_back(B);
        }
        else
        {
            world_brushes.push_back(B);
        }
    }

    // unique map name
    std::string map_name = SanitizeMapName(level_name);
    int         count    = ++used_names[map_name];

    if (count > 1)
    {
        map_name += std::to_string(count);
    }

    const std::string maps_dir = PathAppend(work_dir, "maps");
    const std::string map_file = PathAppend(maps_dir, map_name + ".map");

    // Determine a global hull for brushes whose planes are left open by
    // the Doom-style CSG (sky/void sides at +/- EXTREME_H).
    double min_bottom = 1e9;
    double max_top    = -1e9;
    double min_x      = 1e9;
    double max_x      = -1e9;
    double min_y      = 1e9;
    double max_y      = -1e9;

    for (const csg_brush_c *B : all_brushes)
    {
        if (!B)
        {
            continue;
        }

        for (const brush_vert_c *V : B->verts)
        {
            const double zb = B->b.CalcZ(V->x, V->y);
            const double zt = B->t.CalcZ(V->x, V->y);

            if (zb > -EXTREME_H + 1)
            {
                min_bottom = std::min(min_bottom, zb);
            }

            if (zt < EXTREME_H - 1)
            {
                max_top = std::max(max_top, zt);
            }

            min_x = std::min(min_x, V->x);
            max_x = std::max(max_x, V->x);
            min_y = std::min(min_y, V->y);
            max_y = std::max(max_y, V->y);
        }
    }

    if (min_bottom > 1e8)
    {
        min_bottom = -128;
    }
    if (max_top < -1e8)
    {
        max_top = 128;
    }
    if (min_x > 1e8)
    {
        min_x = -128;
        max_x = 128;
        min_y = -128;
        max_y = 128;
    }

    // make sure player starts are on solid ground
    for (csg_entity_c *E : all_entities)
    {
        SnapPlayerStart(E);
        FaceApproach(E, linked);
    }

    // move or drop monsters/items that spawn inside solid
    std::set<csg_entity_c *> drop_entities;
    int buried_lights = 0;

    for (csg_entity_c *E : all_entities)
    {
        // Fitted inserts can meet a stair, pillar or a second wall. Omit
        // occluded fill lights without moving them through a solid wall.
        if (E && E->id == "light" && E->props.getStr("target").empty() &&
            E->props.getStr("targetname").empty() && CSG_PointIsSolid(E->x, E->y, E->z))
        {
            drop_entities.insert(E);
            ++buried_lights;
            continue;
        }
        if (!E || E->id.empty() || !EntityNeedsGround(E->id))
        {
            continue;
        }

        const double ox = E->x, oy = E->y, oz = E->z;
        if (!PlaceGroundEntity(E))
        {
            LogPrint("4TAK: dropping %s stuck at %g %g %g\n", E->id.c_str(), E->x, E->y, E->z);
            drop_entities.insert(E);
        }
        else if (E->x != ox || E->y != oy || E->z != oz)
        {
            LogPrint("4TAK: relocated %s from %g %g %g to %g %g %g\n",
                     E->id.c_str(), ox, oy, oz, E->x, E->y, E->z);
        }
    }

    LogPrint("4TAK lighting: omitted %d buried point lights\n", buried_lights);
    // collect the targetnames of entities that will actually be written
    std::set<std::string> live_targetnames;

    for (csg_entity_c *E : all_entities)
    {
        if (!E || E->id.empty())
        {
            continue;
        }

        if (drop_entities.count(E))
        {
            continue;
        }

        const bool has_link_id = !E->props.getStr("link_id").empty();
        const bool has_brushes = (linked.find(E) != linked.end());

        if (has_link_id && !has_brushes)
        {
            continue;
        }

        const std::string targetname = E->props.getStr("targetname");

        if (!targetname.empty())
        {
            live_targetnames.insert(targetname);
        }
    }

    // after linking and dropping, so only doors that will be written get
    // a key, and only keys that will actually be written count as present
    EnsureDoorKeys(linked, drop_entities, live_targetnames);

    MapWriter writer;

    writer.SetCaps(min_bottom - 128, max_top + 128);

    if (!writer.Open(map_file))
    {
        FatalError("4TAK: unable to write map file\n");
    }

    writer.EntityBegin("worldspawn");
    writer.EntityKey("mapversion", "220");
    writer.EntityKey("message", level_desc.empty() ? level_name : level_desc);

    for (const auto &kv : level_props)
    {
        if (StringCompare(kv.first, "next_map") == 0 || kv.first.find("tak4_check_") == 0)
        {
            continue;
        }

        writer.EntityKey(kv.first, kv.second);
    }

    const size_t merged = writer.WorldBrushes(world_brushes);
    LogPrint("4TAK: final world merge: %zu of %zu brushes combined\n", merged, world_brushes.size());

    writer.EntityEnd();

    int gate_id = 0;
    for (csg_entity_c *E : all_entities)
    {
        if (!E || E->id.empty())
        {
            continue;
        }

        if (drop_entities.count(E))
        {
            continue;
        }

        const bool has_link_id   = !E->props.getStr("link_id").empty();
        const auto it            = linked.find(E);
        const bool has_brushes   = (it != linked.end());


        // a brush entity whose brushes were all consumed by CSG would
        // become a bmodel with no model, which the engine rejects
        if (has_link_id && !has_brushes)
        {
            continue;
        }

        // drop buttons/switches whose auto-wired target is gone
        const std::string target = E->props.getStr("target");

        if (StringPrefixCompare(target, "tak4_auto_") == 0 && live_targetnames.find(target) == live_targetnames.end())
        {
            continue;
        }

        std::string gate;
        if (has_brushes && E->id == "func_door" && !E->props.getStr("key").empty())
        {
            const auto item = CanonicalKeyName(E->props.getStr("key"));
            if (item.empty()) FatalError("4TAK: invalid door key\n");
            do
            {
                gate = "tak4_gate_" + std::to_string(++gate_id);
            } while (live_targetnames.count(gate) || live_targetnames.count(gate + "_check"));
            const auto name = E->props.getStr("targetname");
            WriteKeyTrigger(writer, it->second, item, gate, name.empty() ? gate + "_check" : name);
        }
        writer.EntityBegin(E->id);
        if (!gate.empty())
        {
            writer.EntityKey("targetname", gate);
            // trigger_key consumes the item. Leave this route open for backtracking.
            writer.EntityKey("wait", "-1");
        }

        // Brush models need an origin too: a rotating door's origin brush
        // becomes E->x/y/z, and q2tool offsets the brush planes by it.
        // A zero origin is ignored by q2tool, so this is harmless for
        // ordinary brush entities.
        writer.EntityKey("origin", FormatVec(E->x, E->y, E->z));

        for (auto kv = E->props.begin(); kv != E->props.end(); ++kv)
        {
            if (!gate.empty() && (kv->first == "key" || kv->first == "targetname" || kv->first == "wait"))
                continue;
            if (StringCompare(kv->first, "link_id") == 0 || StringCompare(kv->first, "link_entity") == 0)
            {
                continue;
            }

            if (StringCompare(kv->first, "origin") == 0)
            {
                continue;
            }

            std::string value = kv->second;

            if (value == "__NEXTMAP__")
            {
                const auto next = level_props.find("next_map");

                if (next != level_props.end())
                {
                    value = next->second;
                }
            }

            writer.EntityKey(kv->first, value);
        }

        if (has_brushes)
        {
            for (const csg_brush_c *B : it->second)
            {
                writer.Brush(B);
            }
        }

        writer.EntityEnd();
    }

    for (const light_info_t &L : lights)
    {
        writer.EntityBegin("light");
        writer.EntityKey("origin", FormatVec(L.x, L.y, L.z));
        writer.EntityKey("light", std::to_string(L.value));
        writer.EntityEnd();
    }

    writer.Close();

    LogPrint("4TAK: map written\n");

    const int prior_errors = checks.errors;
    std::set<std::string> planned_keys;
    for (const auto &kv : level_props)
        if (kv.first.find("tak4_check_lock_") == 0)
            planned_keys.insert(CanonicalKeyName(kv.second));
    checks.CheckMap(map_name, map_file, level_props["next_map"], planned_keys,
                    level_props.count("tak4_check_freight") != 0);
    const auto &summary = level_props["tak4_check_summary"];
    const auto &issue = level_props["tak4_check_issue"];
    if (!summary.empty()) checks.lines.push_back(map_name + ": " + summary);
    if (summary.empty() || !issue.empty())
    {
        const auto msg = map_name + ": " + (summary.empty() ? "navigation not checked" : issue);
        if (strict_nav) checks.Error(msg);
        else checks.Warn(msg);
    }
    if (!level_props["tak4_check_repairs"].empty())
        checks.Warn(map_name + ": access pads required for " + level_props["tak4_check_repairs"]);
    if (!level_props["tak4_check_layout_warn"].empty())
        checks.Warn(map_name + ": layout metrics failing after retries: " +
                    level_props["tak4_check_layout_warn"]);

    WriteStatus("map_written");

    // navigation data for 4TAK monsters / bots
    {
        const std::string nav_dir = PathAppend(PathAppend(work_dir, "bots"), "navigation");

        std::error_code nav_ec;
        fs::create_directories(nav_dir, nav_ec);

        const std::string nav_file = PathAppend(nav_dir, map_name + ".nav");

        NavQ2::WriteFile(nav_file);
    }

    const std::string basedir_option = ob_param_or("tak4_compile_basedir", "auto");
    const std::string basedir_source =
        IsAutoPath(basedir_option) ? EnvOr("TAK4_BASEDIR", "") : basedir_option;
    std::string logfile;

    if (basedir_source.empty())
    {
        checks.lines.push_back(map_name + ": map only (baseq2 asset directory unset)");
        LogPrint("4TAK: no baseq2 asset directory set, keeping .map only: %s\n", map_file.c_str());
    }
    else
    {
        // A retail install keeps its assets in PAK files.  Extract what
        // q2tool needs into the build dir and compile against that.
        const std::string cache_dir = PathAppend(work_dir, "_tak4assets");

        std::string       basedir;
        const AssetSource assets = PrepareAssets(basedir_source, cache_dir, &basedir);

        if (assets == AssetSource::Missing)
        {
            checks.Warn(map_name + ": map only (baseq2 assets unavailable)");
            LogPrint("4TAK: no usable baseq2 assets in %s, keeping .map only: %s\n", basedir_source.c_str(),
                     map_file.c_str());
        }
        else
        {
            const std::string moddir_option = ob_param_or("tak4_compile_moddir", "auto");
            const std::string gamedir_option = ob_param_or("tak4_compile_gamedir", "auto");
            const std::string moddir =
                IsAutoPath(moddir_option) ? work_dir : moddir_option;
            const std::string gamedir =
                IsAutoPath(gamedir_option) ? EnvOr("TAK4_GAMEDIR", GetDirectory(basedir_source))
                                           : gamedir_option;
            const std::string flags   = CompilerFlags();

            WriteStatus("compiling");

            // Compiler diagnostics are not generation warnings.
            LogSetObserverEnabled(false);
            const bool compiled = CompileMap(map_file, moddir, basedir, gamedir, flags, &logfile);
            LogSetObserverEnabled(true);
            if (!compiled)
            {
                LogPrint("4TAK: compilation failed, see %s\n", logfile.c_str());
                checks.Error(map_name + ": compilation failed, see " + logfile);
                compile_failed = true;
            }
            else checks.lines.push_back(map_name + ": BSP compiled");

            WriteStatus("compiled");
        }
    }

    checks.Quality(map_name, logfile, level_props, checks.errors != prior_errors);
    level_index = level_index + 1;

    WriteStatus("level_done");

    level_name.clear();
    level_desc.clear();
    level_props.clear();

    LogPrint("4TAK: level done\n");
}

} // namespace Tak4

game_interface_c *Tak4_GameObject()
{
    return new Tak4::game_interface_c();
}
