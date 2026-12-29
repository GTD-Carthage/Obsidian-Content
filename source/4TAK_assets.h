//------------------------------------------------------------------------
//  4TAK baseq2 asset preparation (loose files or PAK extraction)
//------------------------------------------------------------------------
//
//  q2tool wants textures and the lighting colormap as loose files.  A
//  retail baseq2 install keeps them inside id PAK archives, so when
//  TAK4_BASEDIR points at such an install we extract just the files the
//  compiler needs into a cache directory and use that as the basedir.
//
//------------------------------------------------------------------------

#pragma once

#include <string>

namespace Tak4
{

enum class AssetSource
{
    Loose,     // the given directory already has usable loose assets
    Extracted, // assets were extracted from PAK files into the cache
    Missing,   // nothing usable -- caller should keep the .map only
};

// Decide where q2tool should read baseq2 assets from.
//
//   basedir   : the user-provided TAK4_BASEDIR
//   cache_dir : scratch directory for extracted files (inside the build dir)
//   out_dir   : receives the directory to pass to q2tool as -basedir
//
AssetSource PrepareAssets(const std::string &basedir, const std::string &cache_dir, std::string *out_dir);

} // namespace Tak4
