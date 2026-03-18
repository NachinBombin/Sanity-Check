AddCSLuaFile();

local FCVAR_NOTIFY    = FCVAR_NOTIFY;
local FCVAR_REPLICATED = FCVAR_REPLICATED;
local FCVAR_ARCHIVE   = FCVAR_ARCHIVE;
local FCVAR_CHEAT     = FCVAR_CHEAT;
local bor             = bit.bor;

local SHARED  = bor( FCVAR_NOTIFY, FCVAR_REPLICATED, FCVAR_ARCHIVE );
local SHARED_CHEAT = bor( FCVAR_NOTIFY, FCVAR_CHEAT, FCVAR_REPLICATED, FCVAR_ARCHIVE );
local CLIENT_ONLY = FCVAR_ARCHIVE;

TRAJ_CVARS = {
    -- Core
    ["traj_projectiles_enabled"]                    = { CreateConVar( "traj_projectiles_enabled",                    "1",                        SHARED,        "Enable projectile simulation",                              0, 1      ), "bool"   },

    -- Penetration
    ["traj_penetration_power_cost_multiplier"]       = { CreateConVar( "traj_penetration_power_cost_multiplier",      "0.15",                     SHARED,        "Penetration power cost multiplier",                         0.0, 10.0  ), "float"  },
    ["traj_penetration_dmg_tax_per_unit"]            = { CreateConVar( "traj_penetration_dmg_tax_per_unit",           "2.5",                      SHARED,        "Penetration damage tax per unit distance",                  0.0        ), "float"  },
    ["traj_penetration_entry_cost_multiplier"]       = { CreateConVar( "traj_penetration_entry_cost_multiplier",      "0.5",                      SHARED,        "Penetration entry cost multiplier",                         0.0, 10.0  ), "float"  },
    ["traj_penetration_exit_cost_multiplier"]        = { CreateConVar( "traj_penetration_exit_cost_multiplier",       "0.5",                      SHARED,        "Penetration exit cost multiplier",                          0.0, 10.0  ), "float"  },
    ["traj_penetration_thin_material_threshold"]     = { CreateConVar( "traj_penetration_thin_material_threshold",    "8",                        SHARED,        "Thin material thickness threshold",                         0.0, 100.0 ), "float"  },
    ["traj_penetration_thin_material_scale"]         = { CreateConVar( "traj_penetration_thin_material_scale",        "0.5",                      SHARED,        "Thin material cost scale minimum",                          0.0, 1.0   ), "float"  },
    ["traj_penetration_trace_to_exit_max_distance"]  = { CreateConVar( "traj_penetration_trace_to_exit_max_distance", "90",                       SHARED,        "Max trace-to-exit distance",                                0.0, 1000.0 ), "float"  },
    ["traj_penetration_trace_to_exit_step_size"]     = { CreateConVar( "traj_penetration_trace_to_exit_step_size",    "4.0",                      SHARED,        "Trace-to-exit step size",                                   0.0, 30.0  ), "float"  },

    -- Weapon scaling
    ["traj_weapon_damage_scale"]                     = { CreateConVar( "traj_weapon_damage_scale",                    "1.0",                      SHARED,        "Global weapon damage scale",                                0.0, 10.0  ), "float"  },
    ["traj_penetration_power_scale"]                 = { CreateConVar( "traj_penetration_power_scale",                "1.0",                      SHARED,        "Global penetration power scale",                            0.0, 10.0  ), "float"  },
    ["traj_speed_scale"]                             = { CreateConVar( "traj_speed_scale",                            "1.0",                      SHARED,        "Global speed scale",                                        0.0, 10.0  ), "float"  },

    -- Debug
    ["traj_debug_projectiles"]                       = { CreateConVar( "traj_debug_projectiles",                      "0",                        SHARED_CHEAT,  "Draw debug lines for projectile paths",                     0, 1      ), "bool"   },
    ["traj_debug_duration"]                          = { CreateConVar( "traj_debug_duration",                         "4",                        SHARED,        "Duration of debug overlays in seconds",                     0, 99999999 ), "float"  },
    ["traj_debug_color"]                             = { CreateConVar( "traj_debug_color",                            "0 0 255",                  SHARED,        "Debug overlay color (R G B)"                                          ), "string" },
    ["traj_debug_penetration"]                       = { CreateConVar( "traj_debug_penetration",                      "0",                        SHARED_CHEAT,  "Draw debug overlays for penetration",                       0, 1      ), "bool"   },
    ["traj_debug_ricochet"]                          = { CreateConVar( "traj_debug_ricochet",                         "0",                        SHARED_CHEAT,  "Draw debug overlays for ricochet",                          0, 1      ), "bool"   },

    -- Ricochet
    ["traj_ricochet_enabled"]                        = { CreateConVar( "traj_ricochet_enabled",                       "0",                        SHARED,        "Enable bullet ricochet",                                    0, 1      ), "bool"   },
    ["traj_ricochet_chance"]                         = { CreateConVar( "traj_ricochet_chance",                        "0.1",                      SHARED,        "Base ricochet chance",                                      0.0, 1.0   ), "float"  },
    ["traj_ricochet_spread"]                         = { CreateConVar( "traj_ricochet_spread",                        "0.2",                      SHARED,        "Ricochet direction spread",                                 0.0, 1.0   ), "float"  },
    ["traj_ricochet_speed_multiplier"]               = { CreateConVar( "traj_ricochet_speed_multiplier",              "0.6",                      SHARED,        "Speed multiplier after ricochet",                           0.0, 1.0   ), "float"  },
    ["traj_ricochet_damage_multiplier"]              = { CreateConVar( "traj_ricochet_damage_multiplier",             "0.5",                      SHARED,        "Damage multiplier after ricochet",                          0.0, 1.0   ), "float"  },

    -- Drag
    ["traj_drag_enabled"]                            = { CreateConVar( "traj_drag_enabled",                           "1",                        SHARED,        "Enable bullet drag",                                        0, 1      ), "bool"   },
    ["traj_drag_multiplier"]                         = { CreateConVar( "traj_drag_multiplier",                        "1",                        SHARED,        "Drag multiplier",                                           0.0, 10.0  ), "float"  },
    ["traj_drag_water_multiplier"]                   = { CreateConVar( "traj_drag_water_multiplier",                  "4",                        SHARED,        "Drag multiplier in water",                                  1.0, 25.0  ), "float"  },

    -- Gravity
    ["traj_gravity_enabled"]                         = { CreateConVar( "traj_gravity_enabled",                        "1",                        SHARED,        "Enable bullet drop (gravity)",                              0, 1      ), "bool"   },
    ["traj_gravity_multiplier"]                      = { CreateConVar( "traj_gravity_multiplier",                     "1",                        SHARED,        "Gravity multiplier",                                        0.0, 10.0  ), "float"  },
    ["traj_gravity_water_multiplier"]                = { CreateConVar( "traj_gravity_water_multiplier",               "100",                      SHARED,        "Gravity multiplier in water",                               0.0, 1000.0 ), "float"  },

    -- Wind
    ["traj_wind_enabled"]                            = { CreateConVar( "traj_wind_enabled",                           "0",                        SHARED,        "Enable wind simulation",                                    0, 1      ), "bool"   },
    ["traj_wind_strength"]                           = { CreateConVar( "traj_wind_strength",                          "10",                       SHARED,        "Base wind strength in units/s",                             0.0, 1000.0 ), "float"  },
    ["traj_wind_strength_min_variance"]              = { CreateConVar( "traj_wind_strength_min_variance",             "0.7",                      SHARED,        "Wind strength min variance multiplier",                     0.0, 10.0  ), "float"  },
    ["traj_wind_strength_max_variance"]              = { CreateConVar( "traj_wind_strength_max_variance",             "1.3",                      SHARED,        "Wind strength max variance multiplier",                     0.0, 10.0  ), "float"  },
    ["traj_wind_min_update_interval"]                = { CreateConVar( "traj_wind_min_update_interval",               "25",                       SHARED,        "Min wind direction update interval (seconds)",              0, 99999999 ), "float"  },
    ["traj_wind_max_update_interval"]                = { CreateConVar( "traj_wind_max_update_interval",               "50",                       SHARED,        "Max wind direction update interval (seconds)",              0, 99999999 ), "float"  },
    ["traj_wind_gust_chance"]                        = { CreateConVar( "traj_wind_gust_chance",                       "0.1",                      SHARED,        "Chance per wind update of triggering a gust",               0.0, 1.0   ), "float"  },
    ["traj_wind_gust_min_strength"]                  = { CreateConVar( "traj_wind_gust_min_strength",                 "1.5",                      SHARED,        "Min gust strength multiplier",                              0.0, 10.0  ), "float"  },
    ["traj_wind_gust_max_strength"]                  = { CreateConVar( "traj_wind_gust_max_strength",                 "2.5",                      SHARED,        "Max gust strength multiplier",                              0.0, 10.0  ), "float"  },
    ["traj_wind_gust_min_duration"]                  = { CreateConVar( "traj_wind_gust_min_duration",                 "2.0",                      SHARED,        "Min gust duration in seconds",                              0.0, 99999999 ), "float"  },
    ["traj_wind_gust_max_duration"]                  = { CreateConVar( "traj_wind_gust_max_duration",                 "8.0",                      SHARED,        "Max gust duration in seconds",                              0.0, 99999999 ), "float"  },
    ["traj_wind_jitter_amount"]                      = { CreateConVar( "traj_wind_jitter_amount",                     "0.1",                      SHARED,        "Wind turbulence / jitter multiplier",                       0.0, 100.0 ), "float"  },

    -- Render (CLIENT_ONLY — not broadcast)
    ["traj_render_enabled"]                          = { CreateConVar( "traj_render_enabled",                         "1",                        CLIENT_ONLY,   "Enable projectile trail rendering",                         0, 1      ), "bool"   },
    ["traj_render_min_distance"]                     = { CreateConVar( "traj_render_min_distance",                    "100",                      CLIENT_ONLY,   "Min camera distance to render projectiles",                 0, 10000  ), "float"  },
    ["traj_spawn_fade_distance"]                     = { CreateConVar( "traj_spawn_fade_distance",                    "100",                      CLIENT_ONLY,   "Distance before switching from spawn pos to trail",         0, 1000   ), "float"  },
    ["traj_spawn_fade_time"]                         = { CreateConVar( "traj_spawn_fade_time",                        "0.15",                     CLIENT_ONLY,   "Spawn trail fade-in time in seconds",                       0, 2.0   ), "float"  },
    ["traj_spawn_offset"]                            = { CreateConVar( "traj_spawn_offset",                           "40",                       CLIENT_ONLY,   "Forward offset for local player spawn trails",              0, 200   ), "float"  },
    ["traj_spawn_offset_max_dist"]                   = { CreateConVar( "traj_spawn_offset_max_dist",                  "64",                       CLIENT_ONLY,   "Max distance from spawn to apply spawn offset",             0, 500   ), "float"  },
    ["traj_min_trail_length"]                        = { CreateConVar( "traj_min_trail_length",                       "4",                        CLIENT_ONLY,   "Minimum visual trail length",                               0, 100   ), "float"  },
    ["traj_distance_scale_enabled"]                  = { CreateConVar( "traj_distance_scale_enabled",                 "1",                        CLIENT_ONLY,   "Enable distance-based trail scale",                         0, 1     ), "bool"   },
    ["traj_distance_scale_start"]                    = { CreateConVar( "traj_distance_scale_start",                   "1024",                     CLIENT_ONLY,   "Distance at which trails start scaling up",                 0, 10000 ), "float"  },
    ["traj_distance_scale_max"]                      = { CreateConVar( "traj_distance_scale_max",                     "3.0",                      CLIENT_ONLY,   "Max trail distance scale multiplier",                       1.0, 10.0 ), "float"  },
    ["traj_max_interp_distance"]                     = { CreateConVar( "traj_max_interp_distance",                    "1000",                     CLIENT_ONLY,   "Max inter-tick movement before disabling interpolation",    0, 10000 ), "float"  },
    ["traj_max_interp_camera_distance"]              = { CreateConVar( "traj_max_interp_camera_distance",             "3000",                     CLIENT_ONLY,   "Max camera distance for trail interpolation",               0, 50000 ), "float"  },
    ["traj_render_wind_hud"]                         = { CreateConVar( "traj_render_wind_hud",                        "1",                        CLIENT_ONLY,   "Show wind direction HUD",                                   0, 1     ), "bool"   },
    ["traj_render_disable_tracers"]                  = { CreateConVar( "traj_render_disable_tracers",                 "0",                        CLIENT_ONLY,   "Disable tracer effects",                                    0, 1     ), "bool"   },
    ["traj_debug_hud"]                               = { CreateConVar( "traj_debug_hud",                              "0",                        CLIENT_ONLY,   "Show projectile debug HUD",                                 0, 1     ), "bool"   },

    -- Net
    ["traj_net_reliable"]                            = { CreateConVar( "traj_net_reliable",                           "0",                        SHARED,        "Use reliable networking for projectile packets",            0, 1      ), "bool"   },
    ["traj_net_send_method"]                         = { CreateConVar( "traj_net_send_method",                        "1",                        SHARED,        "Network send method: 0=PVS 1=PAS 2=Broadcast",             0, 2      ), "int"    },

    -- Damage
    ["traj_damage_scaling"]                          = { CreateConVar( "traj_damage_scaling",                         "1",                        SHARED,        "Enable hitgroup damage scaling (headshots etc)",            0, 1      ), "bool"   },
    ["traj_damage_force_multiplier"]                 = { CreateConVar( "traj_damage_force_multiplier",                "0.1",                      SHARED,        "Damage impulse force multiplier",                           0.0, 50.0  ), "float"  },
    ["traj_damage_dropoff_enabled"]                  = { CreateConVar( "traj_damage_dropoff_enabled",                 "1",                        SHARED,        "Enable damage falloff over distance",                       0, 1      ), "bool"   },

    -- NPC / Misc
    ["traj_npc_shootpos_forward"]                    = { CreateConVar( "traj_npc_shootpos_forward",                   "0",                        SHARED,        "Forward offset for NPC bullet spawn position",              0, 200    ), "float"  },
    ["traj_use_firebullets"]                         = { CreateConVar( "traj_use_firebullets",                        "0",                        SHARED,        "Use FireBullets() for damage application",                  0, 1      ), "bool"   },
    ["traj_blood_splatter_enabled"]                  = { CreateConVar( "traj_blood_splatter_enabled",                 "1",                        SHARED,        "Enable client blood splatter effects",                      0, 1      ), "bool"   },
    ["traj_inherit_shooter_velocity"]                = { CreateConVar( "traj_inherit_shooter_velocity",               "1",                        SHARED,        "Inherit shooter velocity on fire",                          0, 1      ), "bool"   },
    ["traj_inherit_shooter_velocity_scale"]          = { CreateConVar( "traj_inherit_shooter_velocity_scale",         "1.0",                      SHARED,        "Shooter velocity inheritance scale",                        0.0, 2.0   ), "float"  },
    ["traj_inherit_ground_entity_velocity"]          = { CreateConVar( "traj_inherit_ground_entity_velocity",         "1",                        SHARED,        "Inherit moving platform / vehicle velocity",                0, 1      ), "bool"   },
    ["traj_auto_calculate_speed"]                    = { CreateConVar( "traj_auto_calculate_speed",                   "0",                        SHARED,        "Auto-calculate muzzle speed from damage and ammo type",     0, 1      ), "bool"   },
    ["traj_disable_clientside_prediction"]           = { CreateConVar( "traj_disable_clientside_prediction",          "0",                        SHARED,        "Disable clientside projectile prediction",                  0, 1      ), "bool"   },
};

print( "[TrajSim] cvars loaded." );
