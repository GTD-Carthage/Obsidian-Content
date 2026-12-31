----------------------------------------------------------------
--  MODULE: 4TAK options
----------------------------------------------------------------
--
--  4TAK only.  Controls the q2tool passes and 4TAK-specific
--  generation options.
--
----------------------------------------------------------------

TAK4_UI = {}

TAK4_UI.VIS_MODES =
{
  "fast", _("Fast (single pass)"),
  "full", _("Full"),
  "none", _("Skip VIS"),
}

TAK4_UI.LIGHT_QUALITY =
{
  "fast",   _("Fast (direct light only)"),
  "normal", _("Normal"),
  "high",   _("High (extra samples + dirt)"),
}

TAK4_UI.YES_NO =
{
  "yes", _("Yes"),
  "no",  _("No"),
}

function TAK4_UI.setup(self)
  module_param_up(self)

  -- batch configs may not contain the new keys yet
  local defaults =
  {
    tak4_compile_vis     = "fast",
    tak4_compile_rad     = "no",
    tak4_compile_threads = 0,
    tak4_chop            = 240,
    tak4_choplight       = 240,
    tak4_ambient         = 0,
    tak4_bounce          = 4,
    tak4_blend           = 1.0,
    tak4_sundiffuse      = 30,
    tak4_blendangle      = 61,
    tak4_dirt            = 0,
    tak4_maxlight        = 255,
    tak4_smooth          = 61,
    tak4_subdiv          = 64,
    tak4_extra_samples   = 0,
    tak4_compile_moddir  = "auto",
    tak4_compile_basedir = "auto",
    tak4_compile_gamedir = "auto",
    tak4_compile_extra   = "none",
    tak4_keep_build      = 1,
    tak4_coop_extra      = 50,
    tak4_liquid_depth    = 256,
    bool_tak4_arc        = 1,
    bool_tak4_sky_regions = 1,
    tak4_strict_nav      = 0,
    tak4_ambience_factor = 1.0,
  }

  for k, v in pairs(defaults) do
    if PARAM[k] == nil then PARAM[k] = v end
  end
end

OB_MODULES["4TAK_ui"] =
{
  name = "4TAK_ui",

  label = _("4TAK"),

  side = "left",
  priority = 105,
  where = "arch",

  game = { ["4TAK"] = 1 },

  hooks =
  {
    setup = TAK4_UI.setup,
  },

  options =
  {
    {
      name = "tak4_liquid_depth",
      label = _("Liquid Depth"),
      valuator = "slider",
      min = 32,
      max = 512,
      increment = 16,
      default = 256,
      tooltip = _("Depth in map units for liquid floors without an explicit bottom."),
    },

    {
      name = "tak4_compile_vis",
      label = _("VIS"),
      choices = TAK4_UI.VIS_MODES,
      default = "fast",
      randomize_group = "architecture",
      tooltip = _("4TAK VIS pass. Fast is a single pass and matches the old Oblige speed; Full is slower but cleaner."),
    },

    {
      name = "tak4_compile_rad",
      label = _("Lighting"),
      choices = TAK4_UI.YES_NO,
      default = "no",
      randomize_group = "architecture",
      tooltip = _("Run the q2tool lighting pass."),
    },

    {
      name = "tak4_ambient",
      label = _("Ambient"),
      valuator = "slider",
      min = 0,
      max = 255,
      increment = 1,
      default = 0,
      tooltip = _("Minimum light level passed to q2tool RAD."),
    },

    {
      name = "tak4_compile_threads",
      label = _("Compiler Threads"),
      valuator = "slider",
      min = 0,
      max = 32,
      increment = 1,
      default = 0,
      tooltip = _("Number of threads for q2tool. 0 lets the compiler choose."),
    },

    {
      name = "tak4_chop",
      label = _("BSP Chop"),
      valuator = "slider",
      min = 32,
      max = 1024,
      increment = 32,
      default = 240,
      tooltip = _("Maximum polygon size before subdivision. Higher is faster; lower if the BSP has problems."),
    },

    {
      name = "tak4_choplight",
      label = _("Light Chop"),
      valuator = "slider",
      min = 32,
      max = 1024,
      increment = 16,
      default = 240,
      tooltip = _("q2tool -choplight: subdivision size for surface lights."),
    },

    {
      name = "tak4_bounce",
      label = _("Light Bounces"),
      valuator = "slider",
      min = 0,
      max = 8,
      increment = 1,
      default = 4,
      tooltip = _("Maximum radiosity bounce count."),
    },

    {
      name = "tak4_blend",
      label = _("Face Blend"),
      valuator = "slider",
      min = 0,
      max = 1,
      increment = 0.05,
      default = 1.0,
      tooltip = _("q2tool -blend: blending between adjacent faces."),
    },

    {
      name = "tak4_sundiffuse",
      label = _("Sun Diffuse"),
      valuator = "slider",
      min = 0,
      max = 90,
      increment = 1,
      default = 30,
      tooltip = _("Soft-shadow diffuse angle in degrees."),
    },

    {
      name = "tak4_blendangle",
      label = _("Blend Angle"),
      valuator = "slider",
      min = 0,
      max = 180,
      increment = 1,
      default = 61,
      tooltip = _("Maximum angle between face normals for blending."),
    },

    {
      name = "tak4_dirt",
      label = _("Dirt Mapping"),
      valuator = "slider",
      min = 0,
      max = 1,
      increment = 0.05,
      default = 0,
      tooltip = _("Ambient-occlusion dirt factor; 0 disables dirt mapping."),
    },

    {
      name = "tak4_maxlight",
      label = _("Maximum Light"),
      valuator = "slider",
      min = 0,
      max = 255,
      increment = 1,
      default = 255,
      tooltip = _("Maximum output light level."),
    },

    {
      name = "tak4_smooth",
      label = _("Phong Smooth"),
      valuator = "slider",
      min = 0,
      max = 90,
      increment = 1,
      default = 61,
      tooltip = _("Automatic phong smoothing threshold in degrees."),
    },

    {
      name = "tak4_subdiv",
      label = _("RAD Patch Size"),
      valuator = "slider",
      min = 8,
      max = 256,
      increment = 8,
      default = 64,
      tooltip = _("q2tool -subdiv: maximum radiosity patch size."),
    },

    {
      name = "tak4_extra_samples",
      label = _("Extra Light Samples"),
      valuator = "button",
      default = 0,
      tooltip = _("Enable q2tool -extra for smoother lighting (slower)."),
    },

    {
      name = "tak4_compile_moddir",
      label = _("Compiler Mod Dir"),
      valuator = "text",
      default = "auto",
      tooltip = _("q2tool -moddir. Use auto for the generated build directory."),
    },

    {
      name = "tak4_compile_basedir",
      label = _("Asset Base Dir"),
      valuator = "text",
      default = "auto",
      tooltip = _("q2tool -basedir / asset source. Use auto to use TAK4_BASEDIR and the extracted asset cache."),
    },

    {
      name = "tak4_compile_gamedir",
      label = _("Game Dir"),
      valuator = "text",
      default = "auto",
      tooltip = _("q2tool -gamedir. Use auto to derive it from the asset directory."),
    },

    {
      name = "tak4_compile_extra",
      label = _("Extra q2tool Args"),
      valuator = "text",
      default = "none",
      tooltip = _("Additional q2tool command-line arguments appended after the generated options. Use none for no extras."),
    },

    {
      name = "tak4_keep_build",
      label = _("Keep Build Files"),
      valuator = "button",
      default = 1,
      tooltip = _("Keep the intermediate .map, .prt and compiler log next to the PAK."),
    },

    {
      name = "bool_tak4_arc",
      label = _("Encounter Arc"),
      valuator = "button",
      default = 1,
      tooltip = _("Boss/arena encounter pacing along the critical path (intro/build/ambush/arena/climax roles)."),
    },

    {
      name = "bool_tak4_sky_regions",
      label = _("Sky Regions"),
      valuator = "button",
      default = 1,
      tooltip = _("Logical sky regions by flood-fill over outdoor areas, with per-region planes and gable sealing. Off falls back to legacy zone sky planes."),
    },

    {
      name = "tak4_strict_nav",
      label = _("Strict Nav Checks"),
      valuator = "button",
      default = 0,
      tooltip = _("Treat navigation reachability issues as build errors instead of warnings."),
    },

    {
      name = "tak4_ambience_factor",
      label = _("Ambience Amount"),
      valuator = "slider",
      min = 0,
      max = 2,
      increment = 0.25,
      default = 1.0,
      units = "x",
      tooltip = _("Scales the chance of looping ambience sounds per room. 0 disables ambience."),
    },

    {
      name = "tak4_coop_extra",
      label = _("Coop Extra Monsters"),
      valuator = "slider",
      min = 0,
      max = 100,
      increment = 5,
      default = 50,
      units = "%",
      tooltip = _("Chance that a placed monster also gets a coop-only twin (SPAWNFLAG_COOP_ONLY)."),
    },
  },
}
