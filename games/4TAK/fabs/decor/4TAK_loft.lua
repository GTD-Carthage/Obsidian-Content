--
-- 4TAK loft / mezzanine
--
-- The lower level stays walkable under the platform; the item on top is
-- visible from below but only reachable by the stairs.  This is the first
-- rooms-over-rooms structure.
--
-- TODO: multi-storey atriums, balconies overlooking adjacent rooms,
-- controlled vistas between rooms, stacked room volumes in the layout.
--

PREFABS.TAK4_Loft =
{
  file   = "decor/4TAK_loft.map",

  prob   = 1500,

  where  = "point",
  kind   = "decor",

  size   = 256,

  bound_z1 = 0,
  bound_z2 = 128,
}
