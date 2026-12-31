//------------------------------------------------------------------------
//  ARCHIVE Handling : Quake II PAK files
//------------------------------------------------------------------------
//
//  PAK is the uncompressed PACK/ directory format used by Quake II.
//
//------------------------------------------------------------------------

#include "lib_pak.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <limits>
#include <string>
#include <vector>

namespace
{

struct pak_entry_t
{
    std::string name;
    uint32_t    offset;
    uint32_t    length;
};

std::ofstream          pak_writer;
std::vector<pak_entry_t> pak_entries;

bool WriteU32(std::ostream &out, uint32_t value)
{
    const std::array<char, 4> bytes = {
        static_cast<char>(value & 0xFF),
        static_cast<char>((value >> 8) & 0xFF),
        static_cast<char>((value >> 16) & 0xFF),
        static_cast<char>((value >> 24) & 0xFF),
    };
    out.write(bytes.data(), static_cast<std::streamsize>(bytes.size()));
    return out.good();
}

bool WriteZeros(std::ostream &out, size_t count)
{
    const std::array<char, 64> zeros = {};
    while (count > 0)
    {
        const size_t amount = std::min(count, zeros.size());
        out.write(zeros.data(), static_cast<std::streamsize>(amount));
        if (!out.good())
            return false;
        count -= amount;
    }
    return true;
}

bool ValidArchivePath(std::string_view path)
{
    if (path.empty() || path.size() > 55 || path.front() == '/' ||
        path.find('\\') != std::string_view::npos)
        return false;

    size_t start = 0;
    while (start <= path.size())
    {
        const size_t end = path.find('/', start);
        const auto part = path.substr(start, end == std::string_view::npos ? path.size() - start : end - start);
        if (part.empty() || part == "." || part == "..")
            return false;
        if (end == std::string_view::npos)
            break;
        start = end + 1;
    }
    return true;
}

} // namespace

bool PAKF_OpenWrite(const std::string &filename)
{
    if (pak_writer.is_open())
        pak_writer.close();
    pak_entries.clear();

    pak_writer.open(filename, std::ios::binary | std::ios::out | std::ios::trunc);
    if (!pak_writer)
        return false;

    pak_writer.write("PACK", 4);
    if (!WriteZeros(pak_writer, 8))
    {
        pak_writer.close();
        return false;
    }
    return true;
}

bool PAKF_AddFile(const std::string &filename, std::string_view archive_path)
{
    namespace fs = std::filesystem;

    if (!pak_writer.is_open() || !ValidArchivePath(archive_path))
        return false;

    std::error_code ec;
    const uintmax_t input_size = fs::file_size(fs::path(filename), ec);
    if (ec || input_size > std::numeric_limits<uint32_t>::max())
        return false;

    const std::streampos current = pak_writer.tellp();
    if (current < 0 || static_cast<uint64_t>(current) > std::numeric_limits<uint32_t>::max())
        return false;

    std::ifstream input(filename, std::ios::binary);
    if (!input)
        return false;

    std::array<char, 64 * 1024> buffer;
    uintmax_t remaining = input_size;
    while (remaining > 0)
    {
        const auto amount = static_cast<std::streamsize>(std::min<uintmax_t>(remaining, buffer.size()));
        input.read(buffer.data(), amount);
        if (input.gcount() != amount)
            return false;
        pak_writer.write(buffer.data(), amount);
        if (!pak_writer.good())
            return false;
        remaining -= static_cast<uintmax_t>(amount);
    }

    pak_entries.push_back({std::string(archive_path), static_cast<uint32_t>(current),
                           static_cast<uint32_t>(input_size)});
    return true;
}

bool PAKF_CloseWrite()
{
    if (!pak_writer.is_open())
        return false;

    const std::streampos directory_pos = pak_writer.tellp();
    const uint64_t directory_size = static_cast<uint64_t>(pak_entries.size()) * 64;
    bool ok = directory_pos >= 0 &&
              static_cast<uint64_t>(directory_pos) <= std::numeric_limits<uint32_t>::max() &&
              directory_size <= std::numeric_limits<uint32_t>::max();

    if (ok)
    {
        for (const auto &entry : pak_entries)
        {
            std::array<char, 56> name = {};
            std::copy(entry.name.begin(), entry.name.end(), name.begin());
            pak_writer.write(name.data(), static_cast<std::streamsize>(name.size()));
            if (!WriteU32(pak_writer, entry.offset) || !WriteU32(pak_writer, entry.length))
            {
                ok = false;
                break;
            }
        }
    }

    if (ok && pak_writer.good())
    {
        pak_writer.seekp(0, std::ios::beg);
        pak_writer.write("PACK", 4);
        ok = WriteU32(pak_writer, static_cast<uint32_t>(directory_pos)) &&
             WriteU32(pak_writer, static_cast<uint32_t>(directory_size)) && pak_writer.good();
    }
    else
    {
        ok = false;
    }

    pak_writer.flush();
    if (!pak_writer.good())
        ok = false;
    pak_writer.close();
    pak_entries.clear();
    return ok;
}
