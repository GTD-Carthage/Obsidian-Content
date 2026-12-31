//------------------------------------------------------------------------
//  4TAK MAP output (Valve 220 format)
//------------------------------------------------------------------------

#include "4TAK_map.h"
#include "4TAK_solids.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <tuple>
#include <vector>

#ifdef _WIN32
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

#include "lib_util.h"
#ifndef OBSIDIAN_CONSOLE_ONLY
#include "main.h"
#endif
#include "sys_debug.h"

namespace Tak4
{

namespace
{

const char *DEFAULT_WALL = "e1u1/metal1_1";
const char *DEFAULT_FLOOR = "e1u1/floor3_1";
const char *DEFAULT_CEIL  = "e1u1/ceil1_1";

std::string EnvOr(const char *name, const char *fallback)
{
    const char *value = std::getenv(name);

    if (value && *value)
    {
        return value;
    }

    return fallback;
}

// Doom texture names are upper-case and have no path.  4TAK texture
// names are either pathed (e1u1/wall1_1) or lower-case specials (sky1,
// *water1, hint, clip...).  During the bootstrap phase we map anything
// that looks like a Doom texture onto a sensible 4TAK default.
bool LooksLikeDoomTexture(const std::string &tex)
{
    if (tex.empty())
    {
        return true;
    }

    if (tex.find('/') != std::string::npos)
    {
        return false;
    }

    if (tex[0] == '*' || tex[0] == '_')
    {
        return false;
    }

    for (char c : tex)
    {
        if (c >= 'a' && c <= 'z')
        {
            return false;
        }
    }

    return true;
}

std::string FaceTexture(const csg_property_set_c &face, const char *fallback)
{
    std::string tex = face.getStr("tex");

    if (LooksLikeDoomTexture(tex))
    {
        return fallback;
    }

    return tex;
}

void BaseFlags(const csg_brush_c *B, int *contents, int *surf, int *value)
{
    *contents = 0;
    *surf     = 0;
    *value    = 0;

    if (B->bkind == BKIND_Liquid)
    {
        const std::string medium = B->props.getStr("medium");

        if (StringCompare(medium, "lava") == 0)
        {
            *contents = CONTENTS_LAVA;
        }
        else if (StringCompare(medium, "slime") == 0)
        {
            *contents = CONTENTS_SLIME;
        }
        else
        {
            *contents = CONTENTS_WATER;
        }
    }

    if (B->bflags & BFLAG_Sky)
    {
        *surf |= SURF_SKY;
    }

    if (B->bflags & BFLAG_NoDraw)
    {
        *surf |= SURF_NODRAW;
    }

    // Trigger models are nonblocking to the planner, but must compile
    // as ordinary brush models. The game sets SOLID_TRIGGER at spawn.
    if (B->link_ent && B->link_ent->id.compare(0, 8, "trigger_") == 0)
    {
        *contents = CONTENTS_SOLID;
        *surf = SURF_NODRAW;
        *value = 0;
        return;
    }

    if (B->bflags & BFLAG_Detail)
    {
        *contents |= CONTENTS_DETAIL;
    }

    // Planner traces ignore monster-only exclusion volumes. Preserve the
    // authored collision mask so those volumes remain open to players.
    if ((B->bflags & BFLAG_NoClip) && B->props.getInt("contents", 0) != CONTENTS_MONSTERCLIP)
    {
        *contents |= CONTENTS_PLAYERCLIP | CONTENTS_MONSTERCLIP;
    }

    int extra_contents = B->props.getInt("contents", 0);
    int extra_surf     = B->props.getInt("surf", 0);
    int extra_value    = B->props.getInt("value", 0);

    *contents |= extra_contents;
    *surf |= extra_surf;
    *value = std::max(*value, extra_value);
}

void FaceFlags(const csg_brush_c *B, const csg_property_set_c &face, int *contents, int *surf, int *value)
{
    BaseFlags(B, contents, surf, value);

    *contents |= face.getInt("contents", 0);
    *surf |= face.getInt("surf", 0);
    *value = std::max(*value, face.getInt("value", 0));

    int light = face.getInt("light_add", 0);

    if (light > 0)
    {
        *surf |= SURF_LIGHT;
        *value = std::max(*value, light);
    }
}

struct PolyVertex
{
    double              x, y;
    const brush_vert_c *v;
};

// CSG can leave duplicate and non-convex vertex loops behind.  Quake
// brushes are convex, so de-duplicate and take the convex hull.
void NormalizePolygon(const csg_brush_c *B, std::vector<PolyVertex> &poly)
{
    poly.clear();

    for (const brush_vert_c *V : B->verts)
    {
        bool duplicate = false;

        for (const PolyVertex &P : poly)
        {
            if (std::fabs(P.x - V->x) < 0.01 && std::fabs(P.y - V->y) < 0.01)
            {
                duplicate = true;
                break;
            }
        }

        if (!duplicate)
        {
            poly.push_back({V->x, V->y, V});
        }
    }

    if (poly.size() < 3)
    {
        return;
    }

    std::sort(poly.begin(), poly.end(), [](const PolyVertex &a, const PolyVertex &b) {
        if (a.x != b.x)
        {
            return a.x < b.x;
        }
        return a.y < b.y;
    });

    const auto cross = [](const PolyVertex &O, const PolyVertex &A, const PolyVertex &B) {
        return (A.x - O.x) * (B.y - O.y) - (A.y - O.y) * (B.x - O.x);
    };

    std::vector<PolyVertex> hull(2 * poly.size());
    int k = 0;

    for (size_t i = 0; i < poly.size(); i++)
    {
        while (k >= 2 && cross(hull[k - 2], hull[k - 1], poly[i]) <= 0)
        {
            k--;
        }

        hull[k++] = poly[i];
    }

    for (int i = static_cast<int>(poly.size()) - 2, t = k + 1; i >= 0; i--)
    {
        while (k >= t && cross(hull[k - 2], hull[k - 1], poly[i]) <= 0)
        {
            k--;
        }

        hull[k++] = poly[i];
    }

    hull.resize(k - 1);
    poly = hull;
}

bool FindTriangle(const std::vector<PolyVertex> &poly, int idx[3])
{
    const int n = static_cast<int>(poly.size());

    for (int i = 0; i < n; i++)
    {
        for (int j = i + 1; j < n; j++)
        {
            for (int k = j + 1; k < n; k++)
            {
                const double ax = poly[i].x, ay = poly[i].y;
                const double bx = poly[j].x, by = poly[j].y;
                const double cx = poly[k].x, cy = poly[k].y;

                const double cross = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);

                if (std::fabs(cross) > 1e-6)
                {
                    idx[0] = i;
                    idx[1] = j;
                    idx[2] = k;
                    return true;
                }
            }
        }
    }

    return false;
}

void SwapPoint(double p[3][3], int a, int b)
{
    for (int k = 0; k < 3; k++)
    {
        std::swap(p[a][k], p[b][k]);
    }
}

// Cap for an omitted top plane: terminate the brush just above its
// own highest real surface instead of extending a tall column to
// the global top cap (sky slabs and ceiling caps alike).
double BrushTopCap(const csg_brush_c *B, double top_cap, double bottom_cap)
{
    const bool uncapped = (B->t.z >= EXTREME_H - 1 || B->t.z <= bottom_cap + 1);
    if (!uncapped) return top_cap;

    double hi = -1e18;
    for (const auto *v : B->verts)
    {
        const double z = B->b.CalcZ(v->x, v->y);
        if (z > -EXTREME_H + 1 && z < EXTREME_H - 1) hi = std::max(hi, z);
    }
    if (hi <= -1e17) return top_cap;
    return std::min(top_cap, hi + 16);
}

// Symmetric cap for omitted bottom planes: terminate just below the
// brush's own lowest real surface instead of a column to the
// global bottom cap.  Liquid-bed sealing is handled by the
// generator's junction fillers (full bed depth), not footing.
double BrushBottomCap(const csg_brush_c *B, double bottom_cap, double top_cap)
{
    const bool uncapped = (B->b.z <= -EXTREME_H + 1 || B->b.z >= top_cap - 1);
    if (!uncapped) return bottom_cap;

    double lo = 1e18;
    for (const auto *v : B->verts)
    {
        const double z = B->t.CalcZ(v->x, v->y);
        if (z > -EXTREME_H + 1 && z < EXTREME_H - 1) lo = std::min(lo, z);
    }
    if (lo >= 1e17) return bottom_cap;
    return std::max(bottom_cap, lo - 16);
}

bool BottomUncapped(const csg_brush_c *B, double top_cap)
{
    return B->b.z <= -EXTREME_H + 1 || B->b.z >= top_cap - 1;
}

// Lowest z among the brush's real (non-omitted) planes, evaluated at
// its polygon vertices; 1e18 when both planes are omitted.
double BrushLowestReal(const csg_brush_c *B, double bottom_cap, double top_cap)
{
    double lo = 1e18;
    const bool b_real = !BottomUncapped(B, top_cap);
    const bool t_real = !(B->t.z >= EXTREME_H - 1 || B->t.z <= bottom_cap + 1);
    if (b_real)
        for (const auto *v : B->verts) lo = std::min(lo, B->b.CalcZ(v->x, v->y));
    if (t_real)
        for (const auto *v : B->verts) lo = std::min(lo, B->t.CalcZ(v->x, v->y));
    return lo;
}

// Highest z among the brush's real planes; -1e18 when both omitted.
double BrushHighestReal(const csg_brush_c *B, double bottom_cap, double top_cap)
{
    double hi = -1e18;
    const bool b_real = !BottomUncapped(B, top_cap);
    const bool t_real = !(B->t.z >= EXTREME_H - 1 || B->t.z <= bottom_cap + 1);
    if (b_real)
        for (const auto *v : B->verts) hi = std::max(hi, B->b.CalcZ(v->x, v->y));
    if (t_real)
        for (const auto *v : B->verts) hi = std::max(hi, B->t.CalcZ(v->x, v->y));
    return hi;
}

bool TopUncapped(const csg_brush_c *B, double bottom_cap)
{
    return B->t.z >= EXTREME_H - 1 || B->t.z <= bottom_cap + 1;
}

// Level brush faces to a 16u grid (the thinnest intentional slab:
// sky planes and footings).  Snapping OUTWARD only (tops up,
// bottoms down) can never open a seam, ragged near-coplanar faces
// align, and exact span equality makes MergeBoxes join far more.
constexpr double FACE_GRID = 16.0;
double SnapUp(double z)   { return std::ceil(z / FACE_GRID) * FACE_GRID; }
double SnapDown(double z) { return std::floor(z / FACE_GRID) * FACE_GRID; }

// Produce three points whose order matches q2tool's plane convention:
//   normal = cross(p0 - p1, p2 - p1)
void PlanePoints(const std::vector<PolyVertex> &poly, const brush_plane_c &P, bool is_top, double bottom_cap,
                 double top_cap, double top_out, double bottom_out, double out[3][3])
{
    int idx[3];

    if (!FindTriangle(poly, idx))
    {
        // degenerate brush, emit something harmless
        for (int i = 0; i < 3; i++)
        {
            out[i][0] = i;
            out[i][1] = 0;
            out[i][2] = 0;
        }
        return;
    }

    // Omitted planes reach the writer with CSG sentinel intercepts at
    // or beyond the cap heights (an omitted top can arrive sitting on
    // the bottom cap).  Treat those as uncapped too, otherwise the cap
    // brush collapses to zero height and fails to seal.
    const bool uncapped_top    = is_top && (P.z >= EXTREME_H - 1 || P.z <= bottom_cap + 1);
    const bool uncapped_bottom = !is_top && (P.z <= -EXTREME_H + 1 || P.z >= top_cap - 1);

    for (int i = 0; i < 3; i++)
    {
        const PolyVertex &V = poly[idx[i]];
        out[i][0] = V.x;
        out[i][1] = V.y;

        if (uncapped_top)
        {
            out[i][2] = top_out;
        }
        else if (uncapped_bottom)
        {
            out[i][2] = bottom_out;
        }
        else
        {
            out[i][2] = P.CalcZ(V.x, V.y);
        }
    }

    for (int i = 0; i < 3; i++)
    {
        out[i][2] = is_top ? std::min(SnapUp(out[i][2]), top_cap)
                           : std::max(SnapDown(out[i][2]), bottom_cap);
    }

    // normal of the triangle as given
    const double ax = out[1][0] - out[0][0], ay = out[1][1] - out[0][1], az = out[1][2] - out[0][2];
    const double bx = out[2][0] - out[0][0], by = out[2][1] - out[0][1], bz = out[2][2] - out[0][2];

    const double nz = ax * by - ay * bx;

    const bool need_outward = is_top ? (nz < 0) : (nz > 0);

    if (need_outward)
    {
        SwapPoint(out, 1, 2);
    }

    // q2tool uses cross(p0 - p1, p2 - p1), which is the opposite of
    // cross(p1 - p0, p2 - p0).  Swapping the last two points fixes it.
    SwapPoint(out, 1, 2);
}

} // namespace

//------------------------------------------------------------------------

MapWriter::MapWriter() : fp(nullptr), entity_open(false), bottom_cap(-4096), top_cap(4096)
{
}

MapWriter::~MapWriter()
{
    Close();
}

bool MapWriter::Open(const std::string &filename)
{
    Close();

    fp = FileOpen(filename, "w");

    if (!fp)
    {
        LogPrint("4TAK: failed to create map file: %s\n", filename.c_str());
        return false;
    }

    LogPrint("4TAK: writing %s\n", filename.c_str());
    return true;
}

void MapWriter::Close()
{
    if (fp)
    {
        if (entity_open)
        {
            fprintf(fp, "}\n");
        }

        fclose(fp);
        fp = nullptr;
    }

    entity_open = false;
}

void MapWriter::SetCaps(double bottom, double top)
{
    if (bottom < top)
    {
        bottom_cap = bottom;
        top_cap    = top;
    }
}

void MapWriter::Comment(const std::string &text)
{
    if (fp)
    {
        fprintf(fp, "// %s\n", text.c_str());
    }
}

void MapWriter::EntityBegin(const std::string &classname)
{
    if (!fp)
    {
        return;
    }

    if (entity_open)
    {
        EntityEnd();
    }

    fprintf(fp, "{\n");
    EntityKey("classname", classname);
    entity_open = true;
}

void MapWriter::EntityKey(const std::string &key, const std::string &value)
{
    if (!fp)
    {
        return;
    }

    fprintf(fp, "\"%s\" \"%s\"\n", key.c_str(), value.c_str());
}

void MapWriter::EntityEnd()
{
    if (fp && entity_open)
    {
        fprintf(fp, "}\n");
        entity_open = false;
    }
}

// Valve 220 scale fields alone don't guarantee unit density: the axes
// themselves may be stretched, skewed or off-plane after fitting a slope.
static uv_matrix_c UnitFrame(const double p[3][3], const uv_matrix_c *uv)
{
    using V = std::array<double,3>;
    auto dot = [](V a, V b) { return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]; };
    auto cross = [](V a, V b) -> V {
        return {a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]};
    };
    auto unit = [&](V a) {
        double len = std::sqrt(dot(a,a));
        if (len > 0) for (double &x : a) x /= len;
        return a;
    };
    V a{}, b{}, u{1,0,0}, v{0,-1,0};
    for (int i=0; i<3; ++i)
    {
        a[i] = p[1][i]-p[0][i];
        b[i] = p[2][i]-p[0][i];
        if (uv) { u[i] = uv->s[i]; v[i] = uv->t[i]; }
    }
    V n = unit(cross(a,b));
    V tangent = cross(cross(n,u),n);
    if (dot(tangent,tangent) < 1e-12) tangent = cross(v,n);
    if (dot(tangent,tangent) < 1e-12) tangent = a;
    u = unit(tangent);
    V other = unit(cross(n,u));
    const double sign = dot(other,v) < 0 ? -1 : 1;
    uv_matrix_c result{};
    for (int i=0; i<3; ++i)
    {
        result.s[i] = float(u[i]);
        result.t[i] = float(other[i]*sign);
    }
    result.s[3] = uv ? uv->s[3] : 0;
    result.t[3] = uv ? uv->t[3] : 0;
    return result;
}

void MapWriter::PrintSide(const double p[3][3], const std::string &tex, const uv_matrix_c *uv, int contents, int surf,
                          int value)
{
    fprintf(fp, "( %.12g %.12g %.12g ) ( %.12g %.12g %.12g ) ( %.12g %.12g %.12g ) %s ", p[0][0], p[0][1], p[0][2], p[1][0], p[1][1],
            p[1][2], p[2][0], p[2][1], p[2][2], tex.c_str());

    const auto frame = UnitFrame(p, uv);
    fprintf(fp, "[ %.9g %.9g %.9g %g ] [ %.9g %.9g %.9g %g ] 0 1 1", frame.s[0], frame.s[1],
            frame.s[2], frame.s[3], frame.t[0], frame.t[1], frame.t[2], frame.t[3]);

    if (contents || surf || value)
    {
        fprintf(fp, " %d %d %d", contents, surf, value);
    }

    fprintf(fp, "\n");
}

namespace
{
// Only compare properties actually emitted by the Valve 220 writer. Keep
// explicit UV matrices distinct from generated world-aligned coordinates.
using FaceKey = std::tuple<std::string, int, int, int, bool, std::array<float, 8>>;
using BoxKey = std::array<FaceKey, 6>;

FaceKey OutputFace(const csg_brush_c *B, const csg_property_set_c &face,
                   const uv_matrix_c *uv, const char *fallback)
{
    int contents, surf, value;
    FaceFlags(B, face, &contents, &surf, &value);
    std::array<float, 8> axes{};
    if (uv)
    {
        std::copy_n(uv->s, 4, axes.begin());
        std::copy_n(uv->t, 4, axes.begin() + 4);

        // Offset-insensitive style matching for tiling textures:
        // when both axes are unit axis-aligned, reduce UV offsets
        // modulo the 128 texture period.  Boxes whose offsets differ
        // by a whole period already tile identically, so merging
        // them (emission reuses the first box's UVs) is invisible.
        auto axis_aligned = [](float a, float b, float c) {
            int n = 0;
            for (float x : {a, b, c})
            {
                if (std::fabs(std::fabs(x) - 1.0f) < 1e-4f) n++;
                else if (std::fabs(x) > 1e-4f) return false;
            }
            return n == 1;
        };
        if (axis_aligned(axes[0], axes[1], axes[2]) &&
            axis_aligned(axes[4], axes[5], axes[6]))
        {
            auto mod128 = [](float v) {
                float r = std::fmod(v, 128.0f);
                return r < 0 ? r + 128.0f : r;
            };
            axes[3] = mod128(axes[3]);
            axes[7] = mod128(axes[7]);
        }
    }
    return {FaceTexture(face, fallback), contents, surf, value, uv != nullptr, axes};
}

struct WorldBox
{
    size_t index;
    size_t style;
    std::array<double, 3> lo, hi;
    bool changed = false;
    bool liquid = false;
    std::vector<std::string> sources;
};

void AddSources(std::vector<std::string> &dest, const std::vector<std::string> &src)
{
    for (const auto &source : src)
        if (!source.empty() && std::find(dest.begin(), dest.end(), source) == dest.end())
            dest.push_back(source);
}

// Delete boxes strictly contained inside a solid box: every point of
// the deleted brush is inside solid, so none of its faces can ever be
// visible (fillers, nested caps, double slab layers).  Strict inset
// keeps coplanar-face texture ownership unambiguous.
size_t DeleteContained(std::vector<WorldBox> &boxes, std::vector<bool> &removed)
{
    const double eps = 0.01;
    std::vector<bool> dead(boxes.size(), false);
    size_t deleted = 0;

    for (size_t i = 0; i < boxes.size(); ++i)
    {
        for (size_t j = 0; j < boxes.size(); ++j)
        {
            if (i == j || boxes[j].liquid) continue;
            bool inside = true;
            for (int k = 0; k < 3; ++k)
            {
                if (!(boxes[i].lo[k] > boxes[j].lo[k] + eps &&
                      boxes[i].hi[k] < boxes[j].hi[k] - eps))
                {
                    inside = false;
                    break;
                }
            }
            if (inside)
            {
                dead[i] = true;
                deleted++;
                break;
            }
        }
    }

    if (!deleted) return 0;

    std::vector<WorldBox> keep;
    keep.reserve(boxes.size() - deleted);
    for (size_t i = 0; i < boxes.size(); ++i)
    {
        if (dead[i]) removed[boxes[i].index] = true;
        else keep.push_back(boxes[i]);
    }
    boxes.swap(keep);
    return deleted;
}

// A union is a box only when both transverse spans match. Sweep all
// three axes to a fixed point; a vertical join may enable a horizontal one.
void MergeBoxes(std::vector<WorldBox> &boxes, std::vector<bool> &removed)
{
    size_t before;
    do
    {
        before = boxes.size();
        for (int axis = 0; axis < 3; ++axis)
        {
            const int u = (axis + 1) % 3, v = (axis + 2) % 3;
            auto span = [u,v](const WorldBox &b) {
                return std::tie(b.style, b.lo[u], b.hi[u], b.lo[v], b.hi[v]);
            };
            std::sort(boxes.begin(), boxes.end(), [&](const WorldBox &a, const WorldBox &b) {
                if (span(a) != span(b)) return span(a) < span(b);
                return std::tie(a.lo[axis], a.index) < std::tie(b.lo[axis], b.index);
            });
            size_t count = 0;
            for (const WorldBox &b : boxes)
            {
                // Keep merged boxes local: without a size cap the
                // per-seed sky slabs merge into one brush spanning
                // the full map extents, unusable in an editor.
                const double MAX_MERGE_DIM = 1024.0;
                if (count && span(boxes[count-1]) == span(b) && boxes[count-1].hi[axis] >= b.lo[axis]
                    && std::max(boxes[count-1].hi[axis], b.hi[axis]) - boxes[count-1].lo[axis] <= MAX_MERGE_DIM)
                {
                    WorldBox &a = boxes[count-1];
                    a.hi[axis] = std::max(a.hi[axis], b.hi[axis]);
                    a.changed = true;
                    AddSources(a.sources, b.sources);
                    removed[b.index] = true;
                }
                else
                    boxes[count++] = b;
            }
            boxes.resize(count);
        }
    } while (boxes.size() < before);
}
} // namespace

double MapWriter::BottomCapFor(const csg_brush_c *B) const
{
    auto it = bottom_caps.find(B);
    if (it != bottom_caps.end()) return it->second;
    return BrushBottomCap(B, bottom_cap, top_cap);
}

double MapWriter::TopCapFor(const csg_brush_c *B) const
{
    auto it = top_caps.find(B);
    if (it != top_caps.end()) return it->second;
    return BrushTopCap(B, top_cap, bottom_cap);
}

struct MapWriter::WorldBuffer
{
    struct Side
    {
        double p[3][3];
        std::string tex;
        uv_matrix_c uv;
        int contents, surf, value;
    };
    std::vector<Side> sides;
    std::vector<Solids::Brush> solids;
};

size_t MapWriter::WorldBrushes(const std::vector<const csg_brush_c *> &brushes)
{
    // Precompute neighbour-aware caps for omitted bottom planes:
    // terminate a floor/footing column 16 below the lowest real
    // surface of any brush whose footprint touches (or nearly
    // touches) its own, so height-step seams and perimeter edges
    // stay overlapped and sealed without extending to the global
    // bottom cap.  Brushes with no real plane at all (both omitted)
    // take their neighbours' lowest surface the same way.
    bottom_caps.clear();
    top_caps.clear();
    {
        // Only footprints that actually touch count as neighbours:
        // searching 64 units out let a deep pit cell beyond a wall
        // drag whole floor/wall runs hundreds of units down.
        const double CELL = 512.0, EXPAND = 2.0;
        std::vector<double> lowest(brushes.size(), 1e18);
        std::vector<double> highest(brushes.size(), -1e18);
        // Derive footprints from vertices: min_x/max_x are not
        // reliably maintained for transformed prefab brushes, and a
        // stale box silently corrupts the neighbour search.
        std::vector<double> bx1(brushes.size()), bx2(brushes.size()),
                            by1(brushes.size()), by2(brushes.size());
        std::map<std::pair<int, int>, std::vector<size_t>> cells;
        auto cell_of = [&](double v) { return (int)std::floor(v / CELL); };
        for (size_t i = 0; i < brushes.size(); ++i)
        {
            const auto *B = brushes[i];
            if (!B || B->verts.empty()) continue;
            lowest[i] = BrushLowestReal(B, bottom_cap, top_cap);
            highest[i] = BrushHighestReal(B, bottom_cap, top_cap);
            bx1[i] = by1[i] = 1e18; bx2[i] = by2[i] = -1e18;
            for (const auto *v : B->verts)
            {
                bx1[i] = std::min(bx1[i], v->x); bx2[i] = std::max(bx2[i], v->x);
                by1[i] = std::min(by1[i], v->y); by2[i] = std::max(by2[i], v->y);
            }
            for (int cx = cell_of(bx1[i]); cx <= cell_of(bx2[i]); ++cx)
                for (int cy = cell_of(by1[i]); cy <= cell_of(by2[i]); ++cy)
                    cells[{cx, cy}].push_back(i);
        }
        for (size_t i = 0; i < brushes.size(); ++i)
        {
            const auto *B = brushes[i];
            if (!B || B->verts.empty()) continue;
            const bool need_bottom = BottomUncapped(B, top_cap);
            const bool need_top = need_bottom && TopUncapped(B, bottom_cap)
                               && lowest[i] >= 1e17;
            if (!need_bottom && !need_top) continue;
            double cap = (lowest[i] < 1e17) ? lowest[i] - 16 : 1e18;
            double tcap = -1e18;
            const double x1 = bx1[i] - EXPAND, x2 = bx2[i] + EXPAND;
            const double y1 = by1[i] - EXPAND, y2 = by2[i] + EXPAND;
            for (int cx = cell_of(x1); cx <= cell_of(x2); ++cx)
            {
                for (int cy = cell_of(y1); cy <= cell_of(y2); ++cy)
                {
                    auto it = cells.find({cx, cy});
                    if (it == cells.end()) continue;
                    for (size_t j : it->second)
                    {
                        if (j == i) continue;
                        if (bx2[j] < x1 || bx1[j] > x2 || by2[j] < y1 || by1[j] > y2)
                            continue;
                        // Tall seal columns/foundations already span
                        // the full edge themselves; letting neighbours
                        // follow their far plane drags whole floor
                        // runs to the world bottom by contagion.
                        if (highest[j] - lowest[j] > 512) continue;
                        if (lowest[j] < 1e17) cap = std::min(cap, lowest[j] - 16);
                        if (highest[j] > -1e17) tcap = std::max(tcap, highest[j] + 16);
                    }
                }
            }
            if (need_bottom)
                bottom_caps[B] = std::max(cap >= 1e17 ? bottom_cap : cap, bottom_cap);
            if (need_top && tcap > -1e17)
                top_caps[B] = std::min(tcap, top_cap);
        }
    }
    std::map<std::pair<BoxKey,bool>, size_t> styles;
    std::vector<BoxKey> style_keys;
    std::vector<WorldBox> boxes;
    std::vector<bool> removed(brushes.size());
    std::vector<PolyVertex> p;
    for (size_t i = 0; i < brushes.size(); ++i)
    {
        const auto *B = brushes[i];
        if (B->link_ent || B->verts.size() != 4 || B->t.slope || B->b.slope ||
            (B->bkind != BKIND_Solid && B->bkind != BKIND_Liquid)) continue;
        NormalizePolygon(B, p);
        if (p.size() != 4 || p[0].y != p[1].y || p[1].x != p[2].x ||
            p[2].y != p[3].y || p[3].x != p[0].x) continue;
        double lo = (B->b.z <= -EXTREME_H + 1 || B->b.z >= top_cap - 1) ? BottomCapFor(B) : B->b.z;
        double hi = (B->t.z >= EXTREME_H - 1 || B->t.z <= bottom_cap + 1) ? TopCapFor(B) : B->t.z;
        lo = std::max(SnapDown(lo), bottom_cap);
        hi = std::min(SnapUp(hi), top_cap);
        if (hi - lo < 0.01) continue;
        BoxKey key;
        for (int k = 0; k < 4; ++k)
            key[k] = OutputFace(B, p[k].v->face, p[k].v->uv_mat, DEFAULT_WALL);
        key[4] = OutputFace(B, B->b.face, B->b.uv_mat, DEFAULT_CEIL);
        key[5] = OutputFace(B, B->t.face, B->t.uv_mat, DEFAULT_FLOOR);
        const auto style = styles.emplace(std::make_pair(key,B->props.getInt("roof_fill")!=0),
                                          styles.size()).first->second;
        if (style == style_keys.size()) style_keys.push_back(key);
        WorldBox box{i, style, {p[0].x,p[0].y,lo}, {p[2].x,p[2].y,hi}, false,
                     B->bkind == BKIND_Liquid};
        const auto source = B->props.getStr("tak4_source");
        if (!source.empty()) box.sources.push_back(source);
        boxes.push_back(std::move(box));
    }

    // Alternate merging and containment deletion to a fixpoint:
    // deletion can unblock span matches, merging can expose nesting.
    for (int round = 0; round < 4; ++round)
    {
        const size_t before = boxes.size();
        MergeBoxes(boxes, removed);
        DeleteContained(boxes, removed);
        if (boxes.size() == before) break;
    }
    std::vector<const WorldBox *> replacements(brushes.size());
    for (const auto &box : boxes)
        if (box.changed) replacements[box.index] = &box;

    // Emit world brushes in canonical (bbox, texture) order so the
    // written map is byte-stable for a given layout regardless of
    // Lua hash iteration order upstream.  The CSG objects used for
    // navigation, entity placement and collision are untouched.
    std::vector<size_t> order;
    order.reserve(brushes.size());
    for (size_t i = 0; i < brushes.size(); ++i)
        if (!removed[i]) order.push_back(i);
    auto sort_rect = [&](size_t i, double r[6]) {
        const auto *box = replacements[i];
        if (box)
        {
            for (int k = 0; k < 3; ++k) { r[k] = box->lo[k]; r[k + 3] = box->hi[k]; }
        }
        else
        {
            const auto *B = brushes[i];
            r[0] = B->min_x; r[1] = B->min_y; r[2] = B->b.z;
            r[3] = B->max_x; r[4] = B->max_y; r[5] = B->t.z;
        }
    };
    auto sort_key = [&](size_t i) {
        const auto *box = replacements[i];
        if (box && box->style < style_keys.size())
        {
            std::string s;
            for (const auto &fk : style_keys[box->style])
            {
                s += std::get<0>(fk);
                s += "|" + std::to_string(std::get<1>(fk));
                s += "|" + std::to_string(std::get<2>(fk));
                s += "|" + std::to_string(std::get<3>(fk));
                s += std::get<4>(fk) ? "|1" : "|0";
                for (float v : std::get<5>(fk)) s += "|" + std::to_string(v);
                s += '\n';
            }
            return s;
        }
        const auto *B = brushes[i];
        return B->verts.empty() ? std::string()
                                : FaceTexture(B->verts[0]->face, DEFAULT_WALL);
    };
    std::sort(order.begin(), order.end(), [&](size_t a, size_t b) {
        double ra[6], rb[6];
        sort_rect(a, ra);
        sort_rect(b, rb);
        for (int k = 0; k < 6; ++k)
        {
            if (ra[k] != rb[k]) return ra[k] < rb[k];
        }
        return sort_key(a) < sort_key(b);
    });
    WorldBuffer world;
    for (size_t i : order)
    {
        const auto *B = brushes[i];
        const auto *box = replacements[i];
        WriteBrush(B, box ? box->lo.data() : nullptr, box ? box->hi.data() : nullptr, &world,
                   box ? &box->sources : nullptr);
    }
    auto clean = Solids::Partition(world.solids);
    auto same_surface = [&](const Solids::Plane &a, const Solids::Plane &b) {
        const auto &m = world.sides[a.material], &n = world.sides[b.material];
        if (std::tie(m.tex,m.contents,m.surf,m.value)!=std::tie(n.tex,n.contents,n.surf,n.value))
            return false;
        const auto x=UnitFrame(world.sides[a.geometry].p,&m.uv);
        const auto y=UnitFrame(world.sides[b.geometry].p,&n.uv);
        return std::equal(x.s,x.s+4,y.s) && std::equal(x.t,x.t+4,y.t);
    };
    const auto joined=Solids::Rejoin(clean,same_surface);
    LogPrint("4TAK: partitioned %zu fixed solids into %zu brushes (%zu fragments rejoined)\n",
             world.solids.size(),clean.size(),joined);
    for (const auto &brush : clean)
    {
        if (!brush.sources.empty())
        {
            std::string source_line = "tak4-source: ";
            for (size_t i = 0; i < brush.sources.size(); ++i)
            {
                if (i) source_line += " | ";
                source_line += brush.sources[i];
            }
            Comment(source_line);
        }
        fprintf(fp, "// brush\n{\n");
        for (const auto &plane : brush.sides)
        {
            const auto &shape = world.sides[plane.geometry];
            const auto &style = world.sides[plane.material];
            double p[3][3];
            std::memcpy(p, shape.p, sizeof(p));
            if (plane.reversed) std::swap(p[0],p[2]);
            PrintSide(p,style.tex,&style.uv,style.contents,style.surf,style.value);
        }
        fprintf(fp, "}\n");
    }
    return std::count(removed.begin(), removed.end(), true);
}

void MapWriter::Brush(const csg_brush_c *B)
{
    WriteBrush(B, nullptr, nullptr);
}

void MapWriter::TriggerBox(const double lo[3], const double hi[3])
{
    fprintf(fp, "{\n");
    for (int axis = 0; axis < 3; ++axis)
    {
        const int u = (axis + 1) % 3, v = (axis + 2) % 3;
        uv_matrix_c uv{};
        uv.s[u] = 1;
        uv.t[v] = -1;
        for (int side = 0; side < 2; ++side)
        {
            double p[3][3];
            for (auto &point : p)
            {
                std::copy_n(lo, 3, point);
                point[axis] = side ? hi[axis] : lo[axis];
            }
            p[1 + side][u] = hi[u];
            p[2 - side][v] = hi[v];
            PrintSide(p, "e1u1/trigger", &uv, CONTENTS_SOLID, SURF_NODRAW, 0);
        }
    }
    fprintf(fp, "}\n");
}

void MapWriter::WriteBrush(const csg_brush_c *B, const double *lo, const double *hi, WorldBuffer *world,
                           const std::vector<std::string> *sources)
{
    if (!fp || !B || B->verts.size() < 3)
    {
        return;
    }

    std::vector<PolyVertex> poly;
    NormalizePolygon(B, poly);

    if (lo)
    {
        // Normalized boxes start at the southwest corner and wind CCW.
        poly[0].x = poly[3].x = lo[0];
        poly[1].x = poly[2].x = hi[0];
        poly[0].y = poly[1].y = lo[1];
        poly[2].y = poly[3].y = hi[1];
    }

    if (poly.size() < 3)
    {
        return;
    }

    // Determine the winding of the XY polygon.  The CSG code does not
    // guarantee a consistent order, and the outward normal of a side
    // depends on it.
    double area2 = 0;

    for (size_t i = 0; i < poly.size(); i++)
    {
        const PolyVertex &A = poly[i];
        const PolyVertex &C = poly[(i + 1) % poly.size()];

        area2 += A.x * C.y - C.x * A.y;
    }

    if (std::fabs(area2) < 1e-6)
    {
        // degenerate polygon
        return;
    }

    // drop zero-height brushes, they cannot seal anything and the
    // compiler reports them as "no visible sides"
    double low = 1e9, high = -1e9;

    for (const PolyVertex &P : poly)
    {
        low = std::min(low, std::min(B->b.CalcZ(P.x, P.y), B->t.CalcZ(P.x, P.y)));
        high = std::max(high, std::max(B->b.CalcZ(P.x, P.y), B->t.CalcZ(P.x, P.y)));
    }

    if (high - low < 0.01)
    {
        return;
    }

    const bool ccw = (area2 > 0);

    // Capture the final planes, including snapped caps and fitted slopes.
    // Brush entities bypass the static partition entirely.
    const size_t start = world ? world->sides.size() : 0;
    if (!world)
    {
        const auto source = B->props.getStr("tak4_source");
        if (!source.empty()) Comment("tak4-source: " + source);
        fprintf(fp, "// brush\n{\n");
    }
    auto emit = [&](const double p[3][3], const std::string &tex, const uv_matrix_c *uv,
                    int contents, int surf, int value) {
        if (!world) return PrintSide(p,tex,uv,contents,surf,value);
        WorldBuffer::Side side{{},tex,*uv,contents,surf,value};
        std::memcpy(side.p,p,sizeof(side.p));
        world->sides.push_back(std::move(side));
    };

    // side faces
    const int n = static_cast<int>(poly.size());

    std::vector<std::array<double, 3>> seen;

    for (int i = 0; i < n; i++)
    {
        const PolyVertex &A = poly[i];
        const PolyVertex &C = poly[(i + 1) % n];

        const double dx = C.x - A.x;
        const double dy = C.y - A.y;

        const double len = std::hypot(dx, dy);

        if (len < 1e-6)
        {
            continue;
        }

        // outward normal, and plane distance
        const double nx   = (ccw ? dy : -dy) / len;
        const double ny   = (ccw ? -dx : dx) / len;
        const double dist = nx * A.x + ny * A.y;

        bool duplicate = false;

        for (const auto &P : seen)
        {
            if (std::fabs(P[0] - nx) < 1e-4 && std::fabs(P[1] - ny) < 1e-4 && std::fabs(P[2] - dist) < 1e-3)
            {
                duplicate = true;
                break;
            }
        }

        if (duplicate)
        {
            continue;
        }

        seen.push_back({nx, ny, dist});

        double p[3][3];

        if (ccw)
        {
            p[0][0] = C.x; p[0][1] = C.y; p[0][2] = 0;
            p[1][0] = A.x; p[1][1] = A.y; p[1][2] = 0;
        }
        else
        {
            p[0][0] = A.x; p[0][1] = A.y; p[0][2] = 0;
            p[1][0] = C.x; p[1][1] = C.y; p[1][2] = 0;
        }

        p[2][0] = A.x;
        p[2][1] = A.y;
        p[2][2] = 1;

        int contents, surf, value;
        FaceFlags(B, A.v->face, &contents, &surf, &value);

        uv_matrix_c fallback;
        fallback.s[0] = dx / len; fallback.s[1] = dy / len; fallback.s[2] = 0; fallback.s[3] = 0;
        fallback.t[0] = 0; fallback.t[1] = 0; fallback.t[2] = -1; fallback.t[3] = 0;

        emit(p, FaceTexture(A.v->face, DEFAULT_WALL), A.v->uv_mat ? A.v->uv_mat : &fallback,
                  contents, surf, value);
    }

    // top
    {
        double p[3][3];
        PlanePoints(poly, B->t, true, bottom_cap, top_cap, TopCapFor(B), bottom_cap, p);
        if (hi) for (auto &point : p) point[2] = hi[2];

        int contents, surf, value;
        FaceFlags(B, B->t.face, &contents, &surf, &value);

        uv_matrix_c fallback;
        fallback.s[0] = 1; fallback.s[1] = 0; fallback.s[2] = 0; fallback.s[3] = 0;
        fallback.t[0] = 0; fallback.t[1] = 1; fallback.t[2] = 0; fallback.t[3] = 0;

        emit(p, FaceTexture(B->t.face, DEFAULT_FLOOR), B->t.uv_mat ? B->t.uv_mat : &fallback,
                  contents, surf, value);
    }

    // bottom
    {
        double p[3][3];
        PlanePoints(poly, B->b, false, bottom_cap, top_cap, top_cap, BottomCapFor(B), p);
        if (lo) for (auto &point : p) point[2] = lo[2];

        int contents, surf, value;
        FaceFlags(B, B->b.face, &contents, &surf, &value);

        uv_matrix_c fallback;
        fallback.s[0] = 1; fallback.s[1] = 0; fallback.s[2] = 0; fallback.s[3] = 0;
        fallback.t[0] = 0; fallback.t[1] = 1; fallback.t[2] = 0; fallback.t[3] = 0;

        emit(p, FaceTexture(B->b.face, DEFAULT_CEIL), B->b.uv_mat ? B->b.uv_mat : &fallback,
                  contents, surf, value);
    }

    if (!world)
    {
        fprintf(fp, "}\n");
        return;
    }
    Solids::Brush brush;
    brush.wall_miter = B->props.getInt("wall_miter")!=0;
    brush.roof_fill = B->props.getInt("roof_fill")!=0;
    if (sources) AddSources(brush.sources, *sources);
    else
    {
        const auto source = B->props.getStr("tak4_source");
        if (!source.empty()) brush.sources.push_back(source);
    }
    bool visible=false, excluded=false;
    for (size_t i=start;i<world->sides.size();++i)
    {
        const auto &s=world->sides[i];
        visible |= !(s.surf & SURF_NODRAW);
        excluded |= (s.contents & (CONTENTS_PLAYERCLIP | CONTENTS_MONSTERCLIP |
                                    CONTENTS_LAVA | CONTENTS_SLIME | CONTENTS_WATER)) != 0;
        brush.detail |= (s.contents & (CONTENTS_DETAIL | CONTENTS_WINDOW)) != 0;
        auto pt=[&](int k) -> Solids::Point { return {s.p[k][0],s.p[k][1],s.p[k][2]}; };
        auto normal=Solids::Cross(Solids::Delta(pt(0),pt(1)),Solids::Delta(pt(2),pt(1)));
        const double length=std::sqrt(Solids::Dot(normal,normal));
        if (length<Solids::eps) continue;
        for (double &v:normal) v/=length;
        brush.sides.push_back({normal,Solids::Dot(normal,pt(0)),i,i});
    }
    if (visible && !excluded && brush.Build())
        world->solids.push_back(std::move(brush));
    else
    {
        fprintf(fp,"// brush\n{\n");
        for (size_t i=start;i<world->sides.size();++i)
        {
            const auto &s=world->sides[i];
            PrintSide(s.p,s.tex,&s.uv,s.contents,s.surf,s.value);
        }
        fprintf(fp,"}\n");
    }
}

//------------------------------------------------------------------------

bool CompileMap(const std::string &mapfile, const std::string &moddir, const std::string &basedir,
                const std::string &gamedir, const std::string &flags, std::string *logfile)
{
    const std::string tool = EnvOr("TAK4TOOL", "q2tool");

    std::string cmd = "\"" + tool + "\"";

    std::string flags_arg = flags;

    if (flags_arg.empty())
    {
        // Default: geometry + visibility only.  RAD runs for hours on
        // generated maps, so it is never on by default.
        flags_arg = "-bsp -qbsp -vis -fast";
    }

    // -qbsp must always be passed: without it the brushes are never
    // converted to BSP and the world leaks at compile time.  A user
    // override in TAK4TOOL_FLAGS that omits it is corrected here rather
    // than failing the build later.
    if (flags_arg.find("-qbsp") == std::string::npos)
    {
        flags_arg += " -qbsp";
    }

    cmd += " " + flags_arg;

    if (!moddir.empty())
    {
        cmd += " -moddir \"" + moddir + "\"";
    }
    if (!basedir.empty())
    {
        cmd += " -basedir \"" + basedir + "\"";
    }
    if (!gamedir.empty())
    {
        cmd += " -gamedir \"" + gamedir + "\"";
    }

    cmd += " \"" + mapfile + "\"";

    if (logfile)
    {
        *logfile = mapfile;
        ReplaceExtension(*logfile, ".q2tool.log");
#ifndef _WIN32
        cmd += " > \"" + *logfile + "\" 2>&1";
#endif
    }

    // cmd.exe strips the first and last quote of the /c command line.
    // Wrap the whole thing so the quoted executable path survives.
    cmd = "\"" + cmd + "\"";

    LogPrint("4TAK: %s\n", cmd.c_str());

    int result = 0;

#ifdef _WIN32
    {
        const int timeout_sec = StringToInt(EnvOr("TAK4TOOL_TIMEOUT", "1800"));

        const std::string cmdline = "cmd.exe /c " + cmd;

        SECURITY_ATTRIBUTES sa;
        ZeroMemory(&sa, sizeof(sa));
        sa.nLength = sizeof(sa);
        sa.bInheritHandle = TRUE;

        HANDLE read_pipe = nullptr;
        HANDLE write_pipe = nullptr;
        if (!CreatePipe(&read_pipe, &write_pipe, &sa, 0))
        {
            LogPrint("4TAK: could not create q2tool output pipe\n");
            return false;
        }
        SetHandleInformation(read_pipe, HANDLE_FLAG_INHERIT, 0);

        STARTUPINFOA si;
        PROCESS_INFORMATION pi;

        ZeroMemory(&si, sizeof(si));
        si.cb = sizeof(si);
        si.dwFlags = STARTF_USESHOWWINDOW | STARTF_USESTDHANDLES;
        si.wShowWindow = SW_HIDE;
        si.hStdInput = GetStdHandle(STD_INPUT_HANDLE);
        si.hStdOutput = write_pipe;
        si.hStdError = write_pipe;
        ZeroMemory(&pi, sizeof(pi));

        std::vector<char> cmdbuf(cmdline.begin(), cmdline.end());
        cmdbuf.push_back('\0');

        if (!CreateProcessA(NULL, cmdbuf.data(), NULL, NULL, TRUE, CREATE_NO_WINDOW, NULL, NULL, &si, &pi))
        {
            CloseHandle(read_pipe);
            CloseHandle(write_pipe);
            LogPrint("4TAK: could not launch q2tool\n");
            return false;
        }

        CloseHandle(write_pipe);

        FILE *log = logfile ? FileOpen(*logfile, "w") : nullptr;
        const ULONGLONG started = GetTickCount64();
        const ULONGLONG timeout_ms = (timeout_sec > 0) ? static_cast<ULONGLONG>(timeout_sec) * 1000 : 0;
        bool timed_out = false;
        bool pipe_closed = false;
        char output[4096];

        for (;;)
        {
            DWORD available = 0;
            if (!pipe_closed && !PeekNamedPipe(read_pipe, nullptr, 0, nullptr, &available, nullptr))
            {
                pipe_closed = true;
            }

            if (available > 0)
            {
                DWORD bytes_read = 0;
                const DWORD request = std::min<DWORD>(available, sizeof(output));
                if (ReadFile(read_pipe, output, request, &bytes_read, nullptr) && bytes_read > 0)
                {
                    if (log)
                    {
                        fwrite(output, 1, bytes_read, log);
                        fflush(log);
                    }
                    LogPrint("%.*s", static_cast<int>(bytes_read), output);
                }
            }

            const DWORD process_state = WaitForSingleObject(pi.hProcess, 0);
            if (process_state == WAIT_OBJECT_0 && (pipe_closed || available == 0))
            {
                break;
            }

            if (process_state != WAIT_OBJECT_0 && timeout_ms > 0 && GetTickCount64() - started >= timeout_ms)
            {
                timed_out = true;
                TerminateProcess(pi.hProcess, 1);
                WaitForSingleObject(pi.hProcess, 5000);
                break;
            }

#ifndef OBSIDIAN_CONSOLE_ONLY
            Main::Ticker();
#endif
            WaitForSingleObject(pi.hProcess, 50);
        }

        if (log)
        {
            fclose(log);
        }

        if (timed_out)
        {
            LogPrint("4TAK: q2tool timed out after %d seconds, killing it\n", timeout_sec);
            result = -1;
        }
        else
        {
            DWORD code = 0;
            GetExitCodeProcess(pi.hProcess, &code);
            result = static_cast<int>(code);
        }

        CloseHandle(pi.hProcess);
        CloseHandle(pi.hThread);
        CloseHandle(read_pipe);
    }
#else
    result = std::system(cmd.c_str());
#endif

    if (result != 0)
    {
        LogPrint("4TAK: q2tool failed (code %d)\n", result);
        return false;
    }

    // q2tool returns success even when a leak was found, but then no
    // BSP file is produced.
    std::string bsp = mapfile;
    ReplaceExtension(bsp, ".bsp");

    if (!FileExists(bsp))
    {
        LogPrint("4TAK: q2tool produced no BSP (leak or error)\n");
        return false;
    }

    return true;
}

} // namespace Tak4
