//------------------------------------------------------------------------
//  4TAK MAP output (Valve 220 format)
//------------------------------------------------------------------------

#pragma once

#include <cstdio>
#include <map>
#include <string>
#include <vector>

#include "csg_main.h"

namespace Tak4
{

// 4TAK BSP contents/surface flags used by the writer.
// (kept local so the generator does not depend on the compiler headers)
constexpr int CONTENTS_SOLID        = 1;
constexpr int CONTENTS_WINDOW       = 2;
constexpr int CONTENTS_LAVA         = 8;
constexpr int CONTENTS_SLIME        = 16;
constexpr int CONTENTS_WATER        = 32;
constexpr int CONTENTS_PLAYERCLIP   = 0x10000;
constexpr int CONTENTS_MONSTERCLIP  = 0x20000;
constexpr int CONTENTS_DETAIL       = 0x8000000;

constexpr int SURF_LIGHT  = 0x1;
constexpr int SURF_SKY    = 0x4;
constexpr int SURF_WARP   = 0x8;
constexpr int SURF_TRANS33 = 0x10;
constexpr int SURF_TRANS66 = 0x20;
constexpr int SURF_NODRAW = 0x80;

class MapWriter
{
  public:
    MapWriter();
    ~MapWriter();

    bool Open(const std::string &filename);
    void Close();

    bool IsOpen() const
    {
        return fp != nullptr;
    }

    void EntityBegin(const std::string &classname);
    void EntityKey(const std::string &key, const std::string &value);
    void Brush(const csg_brush_c *B);
    void TriggerBox(const double lo[3], const double hi[3]);
    size_t WorldBrushes(const std::vector<const csg_brush_c *> &brushes);
    void EntityEnd();

    void SetCaps(double bottom, double top);

    void Comment(const std::string &text);

  private:
    FILE *fp;
    bool  entity_open;

    double bottom_cap;
    double top_cap;

    // Neighbour-aware caps for omitted bottom planes, precomputed by
    // WorldBrushes (see BrushBottomCap fallback for brushes written
    // outside that pass).
    std::map<const csg_brush_c *, double> bottom_caps;
    double BottomCapFor(const csg_brush_c *B) const;
    // Same treatment for brushes with BOTH planes omitted (detail
    // columns/trims): cap the top at the highest real surface of a
    // neighbouring brush + 16 instead of the global top cap.
    std::map<const csg_brush_c *, double> top_caps;
    double TopCapFor(const csg_brush_c *B) const;

    struct WorldBuffer;
    void WriteBrush(const csg_brush_c *B, const double *lo, const double *hi, WorldBuffer *world = nullptr,
                    const std::vector<std::string> *sources = nullptr);
    void PrintSide(const double p[3][3], const std::string &tex, const uv_matrix_c *uv, int contents, int surf,
                   int value);
};

// Run q2tool over a map.  Returns true on success.
bool CompileMap(const std::string &mapfile, const std::string &moddir, const std::string &basedir,
                const std::string &gamedir, const std::string &flags, std::string *logfile);

} // namespace Tak4
