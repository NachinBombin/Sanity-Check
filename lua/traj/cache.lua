AddCSLuaFile();

local TRAJ          = TRAJ;
local next          = next;
local TRAJ_CVARS    = TRAJ_CVARS;

local convar_meta = FindMetaTable( "ConVar" );
local get_bool    = convar_meta.GetBool;
local get_float   = convar_meta.GetFloat;
local get_int     = convar_meta.GetInt;
local get_string  = convar_meta.GetString;

local get_funcs = {
    ["bool"]   = get_bool,
    ["float"]  = get_float,
    ["int"]    = get_int,
    ["string"] = get_string,
};

-- Populate TRAJ table with current cvar values on load
for cvar_name, cvar_data in next, TRAJ_CVARS do
    local cvar      = cvar_data[1];
    local cvar_type = cvar_data[2];
    TRAJ[cvar_name] = get_funcs[cvar_type]( cvar );
end

if SERVER then
    util.AddNetworkString( "traj_cache_update" );

    local net_start    = net.Start;
    local write_bool   = net.WriteBool;
    local write_float  = net.WriteFloat;
    local write_int    = net.WriteInt;
    local write_string = net.WriteString;
    local broadcast    = net.Broadcast;

    local write_funcs = {
        ["bool"]   = write_bool,
        ["float"]  = write_float,
        ["int"]    = function( val ) write_int( val, 32 ); end,
        ["string"] = write_string,
    };

    local function change_callback( cvar_name, old_value, new_value )
        local cvar_data = TRAJ_CVARS[cvar_name];
        if not cvar_data then return; end

        local cvar      = cvar_data[1];
        local cvar_type = cvar_data[2];
        local value     = get_funcs[cvar_type]( cvar );
        TRAJ[cvar_name] = value;

        net_start( "traj_cache_update" );
        write_string( cvar_name );
        write_funcs[cvar_type]( value );
        broadcast();
    end

    -- Client-only render cvars don't need to be broadcast
    local IGNORE_CVARS = {
        ["traj_render_enabled"]             = true,
        ["traj_render_min_distance"]        = true,
        ["traj_spawn_fade_distance"]        = true,
        ["traj_spawn_fade_time"]            = true,
        ["traj_spawn_offset"]               = true,
        ["traj_spawn_offset_max_dist"]      = true,
        ["traj_min_trail_length"]           = true,
        ["traj_distance_scale_enabled"]     = true,
        ["traj_distance_scale_start"]       = true,
        ["traj_distance_scale_max"]         = true,
        ["traj_render_wind_hud"]            = true,
        ["traj_max_interp_distance"]        = true,
        ["traj_max_interp_camera_distance"] = true,
        ["traj_render_disable_tracers"]     = true,
        ["traj_debug_hud"]                  = true,
    };

    for cvar_name, _ in next, TRAJ_CVARS do
        if IGNORE_CVARS[cvar_name] then continue; end
        cvars.AddChangeCallback( cvar_name, change_callback, "traj_cache" );
    end
end

if CLIENT then
    local read_bool   = net.ReadBool;
    local read_float  = net.ReadFloat;
    local read_int    = net.ReadInt;
    local read_string = net.ReadString;

    local read_funcs = {
        ["bool"]   = read_bool,
        ["float"]  = read_float,
        ["int"]    = function() return read_int( 32 ); end,
        ["string"] = read_string,
    };

    net.Receive( "traj_cache_update", function()
        local cvar_name = read_string();
        local cvar_data = TRAJ_CVARS[cvar_name];
        if not cvar_data then return; end

        local cvar_type     = cvar_data[2];
        TRAJ[cvar_name]     = read_funcs[cvar_type]();

        LocalPlayer():ChatPrint( "[TrajSim] Updated " .. cvar_name .. " = " .. tostring( TRAJ[cvar_name] ) );
    end );
end

print( "[TrajSim] cache loaded." );
