//------------------------------------------------------------------------
//  4TAK navigation (.nav) data
//------------------------------------------------------------------------

#pragma once

#include <string>

namespace NavQ2
{

void Begin();

int AddNode(int flags, double x, double y, double z, int radius);

void AddLink(int from, int to, int type, int flags);

void Finish();

bool WriteFile(const std::string &filename);

} // namespace NavQ2
