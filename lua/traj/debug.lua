AddCSLuaFile();

local TRAJ                          = TRAJ;
local traj_projectile_store         = traj_projectile_store;
local traj_broadcast_projectile     = traj_broadcast_projectile;
local get_weapon_speed              = get_weapon_speed;
local get_weapon_damage             = get_weapon_damage;
local get_weapon_drag               = get_weapon_drag;
local get_weapon_penetration_power  = get_weapon_penetration_power;
local get_weapon_penetration_count  = get_weapon_penetration_count;
local get_weapon_mass               = get_weapon_mass;
local get_weapon_drop               = get_weapon_drop;
local get_weapon_min_speed          = get_weapon_min_speed;
local get_weapon_max_distance       = get_weapon_max_distance;
local get_weapon_tracer_colors      = get_weapon_tracer_colors;
local get_weapon_tracer_flags       = get_weapon_tracer_flags;
local get_weapon_dropoff_start      = get_weapon_dropoff_start;
local get_weapon_dropoff_end        = get_weapon_dropoff_end;
local get_weapon_dropoff_min_multiplier = get_weapon_dropoff_min_multiplier;
local get_current_wind_seed         = get_current_wind_seed;
local IsValid                       = IsValid;
local vector                        = Vector;
local color                         = Color;
local cur_time                      = CurTime;
local sys_time                      = SysTime;
local next                          = next;
local tonumber                      = tonumber;
local tostring                      = tostring;
local string_format                 = string.format;
local NULL                          = NULL;

local math_sin    = math.sin;
local math_cos    = math.cos;
local math_rad    = math.rad;
local math_random = math.random;

local engine_tick_interval = engine.TickInterval;

local player_meta    = FindMetaTable( "Player" );
local is_superadmin  = player_meta.IsSuperAdmin;
local chat_print     = player_meta.ChatPrint;
local get_ping       = player_meta.Ping;
local get_active_weapon = player_meta.GetActiveWeapon;

local entity_meta  = FindMetaTable( "Entity" );
local get_class    = entity_meta.GetClass;
local is_valid     = entity_meta.IsValid;
local eye_pos      = entity_meta.EyePos;
local eye_angles   = entity_meta.EyeAngles;

local angle_meta    = FindMetaTable( "Angle" );
local angle_forward = angle_meta.Forward;
local angle_right   = angle_meta.Right;
local angle_up      = angle_meta.Up;

local vector_meta   = FindMetaTable( "Vector" );
local get_normalized = vector_meta.GetNormalized;

local timer_create = timer.Create;
local timer_remove = timer.Remove;

-- ─── Shared helper ─────────────────────────────────────────────────────────

local function get_total_active_projectiles()
    local total = 0;
    for _, store in next, traj_projectile_store do
        if store and store.active_projectiles then
            total = total + #store.active_projectiles;
        end
    end
    return total;
end

-- ─── SERVER ────────────────────────────────────────────────────────────────

if SERVER then
    local stress_test_data = {
        active           = false,
        start_time       = 0.0,
        total_spawned    = 0,
        last_report_time = 0.0,
    };

    local function spawn_projectile_pattern( ply, pos, pattern, count, spread_radius )
        local weapon = get_active_weapon( ply );
        if not is_valid( weapon ) then weapon = ply; end

        local weapon_class             = get_class( weapon );
        local speed                    = get_weapon_speed( weapon, weapon_class, 25, "" );
        local damage                   = get_weapon_damage( weapon, weapon_class, 25 );
        local drag                     = get_weapon_drag( weapon, weapon_class );
        local penetration_power        = get_weapon_penetration_power( weapon, weapon_class );
        local penetration_count        = get_weapon_penetration_count( weapon, weapon_class );
        local mass                     = get_weapon_mass( weapon, weapon_class );
        local drop                     = get_weapon_drop( weapon, weapon_class );
        local min_speed                = get_weapon_min_speed( weapon, weapon_class );
        local max_distance             = get_weapon_max_distance( weapon, weapon_class );
        local tracer_colors            = get_weapon_tracer_colors( weapon, weapon_class );
        local tracer_flags             = get_weapon_tracer_flags( weapon, weapon_class );
        local dropoff_start            = get_weapon_dropoff_start( weapon, weapon_class );
        local dropoff_end              = get_weapon_dropoff_end( weapon, weapon_class );
        local dropoff_min_multiplier   = get_weapon_dropoff_min_multiplier( weapon, weapon_class );

        speed           = speed           * TRAJ["traj_speed_scale"];
        damage          = damage          * TRAJ["traj_weapon_damage_scale"];
        penetration_power = penetration_power * TRAJ["traj_penetration_power_scale"];

        local eye_ang = eye_angles( ply );
        local aim_dir = angle_forward( eye_ang );
        local r_vec   = angle_right( eye_ang );
        local u_vec   = angle_up( eye_ang );

        for idx = 1, count do
            local dir;

            if pattern == "radial" then
                local ang = math_rad( ( 360 / count ) * idx );
                dir = get_normalized( vector( math_cos( ang ), math_sin( ang ), 0 ) );
            elseif pattern == "sphere" then
                local phi   = math_rad( math_random( 0, 360 ) );
                local theta = math_rad( math_random( 0, 180 ) );
                dir = get_normalized( vector(
                    math_sin( theta ) * math_cos( phi ),
                    math_sin( theta ) * math_sin( phi ),
                    math_cos( theta )
                ) );
            elseif pattern == "cone" then
                local spread_ang  = math_rad( math_random( 0, 360 ) );
                local spread_dist = math_random( 0, spread_radius );
                dir = get_normalized(
                    aim_dir + r_vec * ( math_cos( spread_ang ) * spread_dist ) + u_vec * ( math_sin( spread_ang ) * spread_dist )
                );
            else
                dir = aim_dir;
            end

            traj_broadcast_projectile(
                ply, weapon, pos, dir,
                speed, damage, drag, penetration_power, penetration_count,
                mass, drop, min_speed, max_distance,
                tracer_colors, tracer_flags,
                false,
                dropoff_start, dropoff_end, dropoff_min_multiplier,
                "", false, idx, true
            );
        end

        stress_test_data.total_spawned = stress_test_data.total_spawned + count;
    end

    -- traj_stress_test <count> <pattern> <interval> <spread>
    concommand.Add( "traj_stress_test", function( ply, cmd, args )
        if is_valid( ply ) and not is_superadmin( ply ) then
            chat_print( ply, "[TrajSim] You must be a superadmin to use this command." );
            return;
        end

        local count    = math.min( tonumber( args[1] ) or 100, 10000 );
        local pattern  = args[2] or "sphere";
        local interval = tonumber( args[3] ) or 0;
        local spread   = tonumber( args[4] ) or 0.1;

        local spawn_pos = is_valid( ply ) and eye_pos( ply ) or vector( 0, 0, 100 );

        stress_test_data.active           = true;
        stress_test_data.start_time       = sys_time();
        stress_test_data.total_spawned    = 0;
        stress_test_data.last_report_time = cur_time();

        local msg = string_format( "[TrajSim] Stress Test: %d TRAJ, %s pattern%s",
            count, pattern, interval > 0 and string_format( ", %.1fs spread", interval ) or " (instant)" );

        if is_valid( ply ) then chat_print( ply, msg ); end
        print( msg );

        if interval > 0 then
            local batch_size = 10;
            local spawned    = 0;
            timer_create( "traj_stress_spawn", interval / ( count / batch_size ), count / batch_size, function()
                if not is_valid( ply ) then timer_remove( "traj_stress_spawn" ); return; end
                spawn_projectile_pattern( ply, eye_pos( ply ), pattern, batch_size, spread );
                spawned = spawned + batch_size;
                if spawned >= count then
                    timer_remove( "traj_stress_spawn" );
                    local done_msg = string_format( "[TrajSim] Stress Test complete: %d spawned", spawned );
                    if is_valid( ply ) then chat_print( ply, done_msg ); end
                    print( done_msg );
                end
            end );
        else
            spawn_projectile_pattern( ply, spawn_pos, pattern, count, spread );
        end
    end, nil, "Spawn TRAJ for stress testing. Usage: traj_stress_test <count> <pattern> <interval> <spread>" );

    concommand.Add( "traj_stress_clear", function( ply, cmd, args )
        if is_valid( ply ) and not is_superadmin( ply ) then
            chat_print( ply, "[TrajSim] You must be a superadmin to use this command." );
            return;
        end

        local cleared = 0;
        for _, store in next, traj_projectile_store do
            if store and store.active_projectiles then
                cleared = cleared + #store.active_projectiles;
                store.active_projectiles = {};
            end
        end

        stress_test_data.active = false;
        local msg = string_format( "[TrajSim] Cleared %d active TRAJ", cleared );
        if is_valid( ply ) then chat_print( ply, msg ); end
        print( msg );
    end, nil, "Clear all active TrajSim TRAJ" );

    concommand.Add( "traj_stress_stats", function( ply, cmd, args )
        if is_valid( ply ) and not is_superadmin( ply ) then
            chat_print( ply, "[TrajSim] You must be a superadmin to use this command." );
            return;
        end

        local active    = get_total_active_projectiles();
        local runtime   = stress_test_data.active and ( sys_time() - stress_test_data.start_time ) or 0.0;
        local avg_rate  = runtime > 0.0 and ( stress_test_data.total_spawned / runtime ) or 0.0;
        local tick_rate = 1.0 / engine_tick_interval();

        local msg = string_format(
            "[TrajSim Stress Stats]\nActive: %d\nTotal Spawned: %d\nRuntime: %.2fs\nAvg Spawn Rate: %.1f/s\nTickrate: %.1f",
            active, stress_test_data.total_spawned, runtime, avg_rate, tick_rate
        );

        if is_valid( ply ) then chat_print( ply, msg ); end
        print( msg );
    end, nil, "Show TrajSim stress test statistics" );

    hook.Add( "Tick", "traj_stress_monitor", function()
        if not stress_test_data.active then return; end
        local now = cur_time();
        if now - stress_test_data.last_report_time >= 5.0 then
            stress_test_data.last_report_time = now;
            print( string_format( "[TrajSim] Active: %d | Spawned: %d | Runtime: %.1fs",
                get_total_active_projectiles(),
                stress_test_data.total_spawned,
                sys_time() - stress_test_data.start_time
            ) );
        end
    end );
end

-- ─── CLIENT ────────────────────────────────────────────────────────────────

if CLIENT then
    local draw_simple_text  = draw.SimpleText;
    local color_white       = color_white;
    local scrw              = ScrW;
    local scrh              = ScrH;
    local frame_time        = FrameTime;
    local local_player      = LocalPlayer;
    local TEXT_ALIGN_LEFT   = TEXT_ALIGN_LEFT;

    local convar_meta = FindMetaTable( "ConVar" );
    local get_bool    = convar_meta.GetBool;

    local cv_debug_hud = GetConVar( "traj_debug_hud" );

    hook.Add( "HUDPaint", "traj_debug_hud", function()
        if not get_bool( cv_debug_hud ) then return; end

        local x = scrw() - 250;
        local y = 50;

        draw_simple_text( "TrajSim Debug", "DermaDefaultBold", x, y, color_white, TEXT_ALIGN_LEFT );
        y = y + 20;

        draw_simple_text( string_format( "Active Projectiles: %d", get_total_active_projectiles() ),
            "DermaDefault", x, y, color_white, TEXT_ALIGN_LEFT );
        y = y + 15;

        draw_simple_text( string_format( "Client FPS: %.1f", 1.0 / frame_time() ),
            "DermaDefault", x, y, color_white, TEXT_ALIGN_LEFT );
        y = y + 15;

        draw_simple_text( string_format( "Ping: %dms", get_ping( local_player() ) ),
            "DermaDefault", x, y, color_white, TEXT_ALIGN_LEFT );
        y = y + 15;

        draw_simple_text( string_format( "Wind Seed: %d", get_current_wind_seed() ),
            "DermaDefault", x, y, color_white, TEXT_ALIGN_LEFT );
    end );
end

print( "[TrajSim] debug loaded." );
