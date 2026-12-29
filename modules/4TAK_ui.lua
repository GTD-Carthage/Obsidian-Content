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
    tak4_compile_rad     = "yes",
    tak4_compile_quality = "fast",
    tak4_compile_threads = 0,
    tak4_chop            = 1024,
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
      default = "yes",
      randomize_group = "architecture",
      tooltip = _("Run the q2tool lighting pass."),
    },

    {
      name = "tak4_compile_quality",
      label = _("Lighting Quality"),
      choices = TAK4_UI.LIGHT_QUALITY,
      default = "fast",
      randomize_group = "architecture",
      tooltip = _("Fast: direct light only, no radiosity.\nNormal: 2 bounces.\nHigh: 4 bounces, extra samples and dirt mapping."),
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
      default = 1024,
      tooltip = _("Maximum polygon size before subdivision. Higher is faster; lower if the BSP has problems."),
    },

    {
      name = "tak4_keep_build",
      label = _("Keep Build Files"),
      valuator = "button",
      default = 1,
      tooltip = _("Keep the intermediate .map, .prt and compiler log next to the PK3."),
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
