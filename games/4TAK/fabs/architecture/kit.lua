-- Native Valve 220 components. +Y faces the room.
PREFABS.TAK4_Sconce =
{
  file="architecture/sconce.map", kind="architecture", where="edge",
  feature="light", bay=true, prob=130, height=104, mount=72, max_per_room=6,
}

-- Selected explicitly by the ceiling and outdoor passes. Keep these out
-- of the generic point-decoration lottery.
PREFABS.TAK4_Ceiling_Twin =
{
  file="architecture/ceiling_twin.map", kind="fixture", where="point", prob=100,
}
PREFABS.TAK4_Yard_Post =
{
  file="architecture/yard_post.map", kind="fixture", where="point", prob=100,
}
-- (The freight elevator is assembled parametrically by
-- TAK4_MACHINERY.elevator in scripts/machinery_4TAK.lua; the authored
-- architecture/freight.map remains as a reference recipe only.)
-- Ceiling machines are rigid: never stretch a rotor or its swept clearance.
PREFABS.TAK4_Fan_Service =
{
  file="architecture/fan_service.map", kind="machinery", where="seeds",
  prob=100, passage=true, clearance=160,
}

PREFABS.TAK4_Fan_Guarded =
{
  file="architecture/fan_guarded.map", kind="machinery", where="seeds",
  prob=100, clearance=128,
}

-- The slab stretches to the opening; all relief fits in the next 8 units.
PREFABS.TAK4_Kit_Slab =
{
  file = "architecture/slab.map",
  kind = "architecture", where = "seeds", prob = 100,
  x_fit = "stretch", y_fit = "stretch", z_fit = "stretch",
  world_uv = true,
  ["tex_e1u1/metal1_1"] = "?wall",
  ["flat_e1u1/floor3_1"] = "?floor",
  ["flat_e1u1/ceil1_1"] = "?ceil",
}

-- Stacked layers fitted to one planner footprint, including diagonal
-- and irregular cave cells. The lower layer continues to the map cap.
PREFABS.TAK4_Kit_Pool =
{
  file = "architecture/pool.map",
  kind = "architecture", where = "seeds", prob = 100,
  world_uv = true,
}

PREFABS.TAK4_Kit_Rib =
{
  file = "architecture/rib.map",
  kind = "architecture", where = "edge", prob = 100,
  z_fit = "stretch", world_uv = true,
  ["tex_e1u1/support1_1"] = "?trim",
  ["flat_e1u1/support1_1"] = "?trim",
}

-- Fixed-size wall inserts keep their authored texture scale. Height is
-- the minimum wall clearance, including any light outside the brushwork.
PREFABS.TAK4_Kit_Strip =
{
  file = "architecture/strip.map",
  kind = "architecture", where = "edge", prob = 50,
  bay = true, height = 80, mount = 128, feature = "light",
  ["tex_e1u1/metal1_1"] = "?panel",
  ["flat_e1u1/metal1_1"] = "?panel",
  ["tex_e1u1/support1_1"] = "?trim",
  ["flat_e1u1/support1_1"] = "?trim",
  ["tex_e1u1/comp1_1"] = "?screen",
  ["tex_e1u1/baselt_2"] = "?lamp",
}

PREFABS.TAK4_Kit_Console =
{
  template = "TAK4_Kit_Strip", file = "architecture/console.map",
  height = 120, mount = 24, env = "building", prob = 55,
  preferred_theme = "q2base", feature = "console", max_per_room = 3,
}

PREFABS.TAK4_Kit_Conduit =
{
  template = "TAK4_Kit_Strip", file = "architecture/conduit.map",
  height = 112, mount = 32, prob = 30, preferred_theme = "q2industrial", feature = "pipe",
}

PREFABS.TAK4_Kit_Vent =
{
  template = "TAK4_Kit_Strip", file = "architecture/vent.map",
  height = 112, mount = 24, prob = 25, preferred_theme = "q2city", feature = "vent",
}

PREFABS.TAK4_Kit_Beamed =
{
  template = "TAK4_Kit_Strip", file = "architecture/beamed.map",
  height = 128, mount = 0, prob = 45, z_fit = { 32, 96 }, feature = "frame",
}
