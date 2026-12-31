//------------------------------------------------------------------------
//  ARCHIVE Handling : Quake II PAK files
//------------------------------------------------------------------------

#pragma once

#include <string>
#include <string_view>

bool PAKF_OpenWrite(const std::string &filename);
bool PAKF_AddFile(const std::string &filename, std::string_view archive_path);
bool PAKF_CloseWrite();
