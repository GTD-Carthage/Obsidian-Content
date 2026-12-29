//------------------------------------------------------------------------
//  4TAK baseq2 asset preparation (loose files or PAK extraction)
//------------------------------------------------------------------------

#include "4TAK_assets.h"

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <set>
#include <string>
#include <vector>

#include "lib_util.h"
#include "sys_debug.h"

namespace fs = std::filesystem;

namespace Tak4
{

namespace
{

constexpr uint32_t PAK_HEADER_SIZE = 12;
constexpr uint32_t PAK_ENTRY_SIZE  = 64;
constexpr uint32_t PAK_NAME_SIZE   = 56;

struct pak_entry_t
{
    std::string name;
    uint32_t    offset;
    uint32_t    length;
};

uint32_t ReadLE32(const unsigned char *p)
{
    return static_cast<uint32_t>(p[0]) | (static_cast<uint32_t>(p[1]) << 8) | (static_cast<uint32_t>(p[2]) << 16) |
           (static_cast<uint32_t>(p[3]) << 24);
}

std::string LowerASCII(const std::string &text)
{
    std::string result = text;

    for (char &c : result)
    {
        if (c >= 'A' && c <= 'Z')
        {
            c = static_cast<char>(c - 'A' + 'a');
        }
    }

    return result;
}

std::string NormalizePakName(const std::string &raw)
{
    std::string name = raw;

    for (char &c : name)
    {
        if (c == '\\')
        {
            c = '/';
        }
    }

    while (!name.empty() && name.front() == '/')
    {
        name.erase(name.begin());
    }

    // never let an archive entry escape the cache directory
    if (name.empty() || name.find("..") != std::string::npos || name.find(':') != std::string::npos)
    {
        return "";
    }

    return name;
}

// Only what q2tool actually opens: textures are always WAL files, and
// the lighting code needs the base palette.
bool WantedPakEntry(const std::string &name_lower)
{
    if (name_lower == "pics/colormap.pcx")
    {
        return true;
    }

    if (name_lower.size() <= 4 || name_lower.compare(0, 9, "textures/") != 0)
    {
        return false;
    }

    return name_lower.compare(name_lower.size() - 4, 4, ".wal") == 0;
}

bool HasLooseAssets(const std::string &dir)
{
    // The colormap is the one asset q2tool cannot get from a PAK in the
    // basedir (it only checks the moddir for that), so its presence is
    // what makes a directory usable as-is.
    return FileExists(PathAppend(dir, "pics/colormap.pcx"));
}

std::vector<std::string> CollectPaks(const std::string &dir)
{
    std::vector<std::string> paks;

    std::error_code ec;

    for (fs::directory_iterator it(fs::path(dir), ec), end; !ec && it != end; it.increment(ec))
    {
        std::error_code file_ec;

        if (!it->is_regular_file(file_ec))
        {
            continue;
        }

        const std::string ext = LowerASCII(it->path().extension().string());

        if (ext == ".pak")
        {
            paks.push_back(it->path().string());
        }
    }

    std::sort(paks.begin(), paks.end());

    return paks;
}

bool ReadPakDirectory(std::ifstream &in, const std::string &pak, std::vector<pak_entry_t> &entries)
{
    in.seekg(0, std::ios::end);
    const std::streamoff file_size = in.tellg();
    in.seekg(0, std::ios::beg);

    if (file_size < static_cast<std::streamoff>(PAK_HEADER_SIZE))
    {
        LogPrint("4TAK: PAK %s is too short\n", pak.c_str());
        return false;
    }

    unsigned char header[PAK_HEADER_SIZE];

    if (!in.read(reinterpret_cast<char *>(header), PAK_HEADER_SIZE))
    {
        return false;
    }

    if (std::memcmp(header, "PACK", 4) != 0)
    {
        LogPrint("4TAK: ignoring %s (not a PAK file)\n", pak.c_str());
        return false;
    }

    const uint32_t dir_offset = ReadLE32(header + 4);
    const uint32_t dir_length = ReadLE32(header + 8);

    if (dir_offset > static_cast<uint32_t>(file_size) ||
        dir_length > static_cast<uint32_t>(file_size) - dir_offset || (dir_length % PAK_ENTRY_SIZE) != 0)
    {
        LogPrint("4TAK: PAK %s has a broken directory\n", pak.c_str());
        return false;
    }

    std::vector<unsigned char> dir(dir_length);

    in.seekg(static_cast<std::streamoff>(dir_offset), std::ios::beg);

    if (dir_length > 0 && !in.read(reinterpret_cast<char *>(dir.data()), dir_length))
    {
        return false;
    }

    const uint32_t count = dir_length / PAK_ENTRY_SIZE;

    for (uint32_t i = 0; i < count; i++)
    {
        const unsigned char *raw = dir.data() + i * PAK_ENTRY_SIZE;

        char name_buf[PAK_NAME_SIZE + 1];
        std::memcpy(name_buf, raw, PAK_NAME_SIZE);
        name_buf[PAK_NAME_SIZE] = 0;

        const std::string name = NormalizePakName(name_buf);

        if (name.empty())
        {
            continue;
        }

        const uint32_t offset = ReadLE32(raw + PAK_NAME_SIZE);
        const uint32_t length = ReadLE32(raw + PAK_NAME_SIZE + 4);

        if (offset > static_cast<uint32_t>(file_size) ||
            length > static_cast<uint32_t>(file_size) - offset)
        {
            continue;
        }

        entries.push_back({name, offset, length});
    }

    return true;
}

bool WritePakEntry(std::ifstream &in, const pak_entry_t &entry, const std::string &dest)
{
    std::vector<unsigned char> data(entry.length);

    in.clear();
    in.seekg(static_cast<std::streamoff>(entry.offset), std::ios::beg);

    if (entry.length > 0 && !in.read(reinterpret_cast<char *>(data.data()), entry.length))
    {
        return false;
    }

    std::error_code ec;
    fs::create_directories(fs::path(dest).parent_path(), ec);

    std::ofstream out(dest, std::ios::binary | std::ios::trunc);

    if (!out)
    {
        return false;
    }

    if (entry.length > 0)
    {
        out.write(reinterpret_cast<const char *>(data.data()), entry.length);
    }

    return out.good();
}

} // namespace

AssetSource PrepareAssets(const std::string &basedir, const std::string &cache_dir, std::string *out_dir)
{
    *out_dir = basedir;

    if (basedir.empty())
    {
        return AssetSource::Missing;
    }

    if (HasLooseAssets(basedir))
    {
        LogPrint("4TAK: using loose baseq2 assets at %s\n", basedir.c_str());
        return AssetSource::Loose;
    }

    const std::vector<std::string> paks = CollectPaks(basedir);

    if (paks.empty())
    {
        LogPrint("4TAK: no loose baseq2 assets and no PAK files in %s\n", basedir.c_str());
        return AssetSource::Missing;
    }

    // several levels share one work dir: extract the PAKs only once
    // (the marker is only written after a complete extraction)
    if (FileExists(PathAppend(cache_dir, ".complete")) && FileExists(PathAppend(cache_dir, "pics/colormap.pcx")))
    {
        LogPrint("4TAK: reusing extracted baseq2 assets in %s\n", cache_dir.c_str());
        *out_dir = cache_dir;
        return AssetSource::Extracted;
    }

    LogPrint("4TAK: auto-extracting baseq2 assets from %d PAK file(s) in %s\n", static_cast<int>(paks.size()),
             basedir.c_str());

    std::set<std::string> written;
    int                   files = 0;

    for (const std::string &pak : paks)
    {
        std::ifstream in(pak, std::ios::binary);

        if (!in)
        {
            LogPrint("4TAK: could not open PAK %s\n", pak.c_str());
            continue;
        }

        std::vector<pak_entry_t> entries;

        if (!ReadPakDirectory(in, pak, entries))
        {
            continue;
        }

        for (const pak_entry_t &entry : entries)
        {
            const std::string lower = LowerASCII(entry.name);

            if (!WantedPakEntry(lower))
            {
                continue;
            }

            // first match wins, like the engine's PAK search order
            if (written.count(lower))
            {
                continue;
            }

            const std::string dest = PathAppend(cache_dir, entry.name);

            if (!WritePakEntry(in, entry, dest))
            {
                LogPrint("4TAK: could not extract %s from %s\n", entry.name.c_str(), pak.c_str());
                continue;
            }

            written.insert(lower);
            files++;
        }
    }

    if (files == 0 || !FileExists(PathAppend(cache_dir, "pics/colormap.pcx")))
    {
        LogPrint("4TAK: PAK extraction produced no usable assets (colormap missing)\n");
        return AssetSource::Missing;
    }

    {
        std::ofstream marker(PathAppend(cache_dir, ".complete"), std::ios::binary | std::ios::trunc);
    }

    LogPrint("4TAK: extracted %d baseq2 file(s) into %s\n", files, cache_dir.c_str());

    *out_dir = cache_dir;

    return AssetSource::Extracted;
}

} // namespace Tak4
