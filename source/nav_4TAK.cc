//------------------------------------------------------------------------
//  4TAK navigation (.nav) data
//------------------------------------------------------------------------
//
//  File format (NAV3 v6, little endian):
//
//    header:   "NAV3", u32 version
//    data:     s32 num_nodes, s32 num_links, s32 num_traversals, f32 heuristic
//    nodes:    u16 flags, s16 num_links, s16 first_link, s16 radius
//    positions f32 x, y, z
//    links:    s16 target, u8 type, u8 flags, s16 traversal
//    travers.: f32 funnel[3], start[3], end[3], ladder_plane[3]
//    edicts:   s32 num_edicts, then s16 link, s32 model, f32 mins[3], maxs[3]
//
//------------------------------------------------------------------------

#include "nav_4TAK.h"

#include <cstdint>
#include <cstdio>
#include <vector>

#include "lib_util.h"
#include "sys_debug.h"

namespace NavQ2
{

namespace
{

struct Node
{
    int    flags;
    double x, y, z;
    int    radius;
};

struct Link
{
    int target;
    int type;
    int flags;
};

std::vector<Node>              nodes;
std::vector<std::vector<Link>> links;

template <typename T>
void WriteVal(FILE *fp, T value)
{
    static_assert(sizeof(T) <= 8);
    fwrite(&value, sizeof(T), 1, fp);
}

} // namespace

void Begin()
{
    nodes.clear();
    links.clear();
}

int AddNode(int flags, double x, double y, double z, int radius)
{
    nodes.push_back({flags, x, y, z, radius});
    links.emplace_back();
    return static_cast<int>(nodes.size()) - 1;
}

void AddLink(int from, int to, int type, int flags)
{
    if (from < 0 || to < 0 || from >= static_cast<int>(nodes.size()) || to >= static_cast<int>(nodes.size()) ||
        from == to)
    {
        return;
    }

    for (const Link &L : links[from])
    {
        if (L.target == to && L.type == type)
        {
            return;
        }
    }

    links[from].push_back({to, type, flags});
}

void Finish()
{
    // nothing else to do; WriteFile handles the serialization
}

bool WriteFile(const std::string &filename)
{
    if (nodes.empty())
    {
        return false;
    }

    int total_links = 0;

    for (const auto &lst : links)
    {
        total_links += static_cast<int>(lst.size());
    }

    // node ids and per-node link indices are 16 bit in the file
    if (nodes.size() > 32767 || total_links > 32767)
    {
        LogPrint("NAV: too large (%d nodes, %d links), skipping\n", static_cast<int>(nodes.size()), total_links);
        return false;
    }

    FILE *fp = FileOpen(filename, "wb");

    if (!fp)
    {
        LogPrint("NAV: cannot create %s\n", filename.c_str());
        return false;
    }

    fwrite("NAV3", 1, 4, fp);

    WriteVal<uint32_t>(fp, 6);

    WriteVal<int32_t>(fp, static_cast<int32_t>(nodes.size()));
    WriteVal<int32_t>(fp, static_cast<int32_t>(total_links));
    WriteVal<int32_t>(fp, 0);
    WriteVal<float>(fp, 1.0f);

    int first_link = 0;

    for (size_t i = 0; i < nodes.size(); i++)
    {
        WriteVal<uint16_t>(fp, static_cast<uint16_t>(nodes[i].flags));
        WriteVal<int16_t>(fp, static_cast<int16_t>(links[i].size()));
        WriteVal<int16_t>(fp, static_cast<int16_t>(first_link));
        WriteVal<int16_t>(fp, static_cast<int16_t>(nodes[i].radius));

        first_link += static_cast<int>(links[i].size());
    }

    for (const Node &N : nodes)
    {
        WriteVal<float>(fp, static_cast<float>(N.x));
        WriteVal<float>(fp, static_cast<float>(N.y));
        WriteVal<float>(fp, static_cast<float>(N.z));
    }

    for (const auto &lst : links)
    {
        for (const Link &L : lst)
        {
            WriteVal<int16_t>(fp, static_cast<int16_t>(L.target));
            WriteVal<uint8_t>(fp, static_cast<uint8_t>(L.type));
            WriteVal<uint8_t>(fp, static_cast<uint8_t>(L.flags));
            WriteVal<int16_t>(fp, -1);
        }
    }

    WriteVal<int32_t>(fp, 0);

    fclose(fp);

    LogPrint("NAV: wrote %s (%d nodes, %d links)\n", filename.c_str(), static_cast<int>(nodes.size()), total_links);

    return true;
}

} // namespace NavQ2
