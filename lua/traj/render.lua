AddCSLuaFile();

local TRAJ = TRAJ;

if SERVER then return; end

local traj_projectile_store         = traj_projectile_store;
local next                          = next;
local unpredicted_cur_time          = UnPredictedCurTime;
local tick_interval                 = engine.TickInterval();
local tick_count                    = engine.TickCount;
local sqrt                          = math.sqrt;
local clamp                         = math.Clamp;
local rand                          = math.Rand;
local lerp_vector                   = LerpVector;
local set_material                  = render.SetMaterial;
local draw_sprite                   = render.DrawSprite;
local draw_beam                     = render.DrawBeam;
local local_player                  = LocalPlayer;
local eye_pos                       = EyePos;
local band                          = bit.band;

local mat_glow = Material( "sprites/light_glow02_add" );
local mat_beam = Material( "effects/laser1" );

local vector_meta     = FindMetaTable( "Vector" );
local distance_to_sqr = vector_meta.DistToSqr;
local length_sqr      = vector_meta.LengthSqr;

local entity_meta = FindMetaTable( "Entity" );
local entindex    = entity_meta.EntIndex;

-- ConVar handles
local cv_render_enabled             = GetConVar( "traj_render_enabled" );
local cv_render_min_distance        = GetConVar( "traj_render_min_distance" );
local cv_spawn_fade_distance        = GetConVar( "traj_spawn_fade_distance" );
local cv_spawn_fade_time            = GetConVar( "traj_spawn_fade_time" );
local cv_spawn_offset               = GetConVar( "traj_spawn_offset" );
local cv_spawn_offset_max_dist      = GetConVar( "traj_spawn_offset_max_dist" );
local cv_min_trail_length           = GetConVar( "traj_min_trail_length" );
local cv_distance_scale_enabled     = GetConVar( "traj_distance_scale_enabled" );
local cv_distance_scale_start       = GetConVar( "traj_distance_scale_start" );
local cv_distance_scale_max         = GetConVar( "traj_distance_scale_max" );
local cv_max_interp_distance        = GetConVar( "traj_max_interp_distance" );
local cv_max_interp_camera_distance = GetConVar( "traj_max_interp_camera_distance" );
local cv_render_disable_tracers     = GetConVar( "traj_render_disable_tracers" );

local convar_meta = FindMetaTable( "ConVar" );
local get_bool    = convar_meta.GetBool;
local get_float   = convar_meta.GetFloat;

-- Cached values
local cached_render_enabled             = get_bool(  cv_render_enabled );
local cached_render_min_distance        = get_float( cv_render_min_distance );
local cached_spawn_fade_distance        = get_float( cv_spawn_fade_distance );
local cached_spawn_fade_time            = get_float( cv_spawn_fade_time );
local cached_spawn_offset               = get_float( cv_spawn_offset );
local cached_spawn_offset_max_dist      = get_float( cv_spawn_offset_max_dist );
local cached_min_trail_length           = get_float( cv_min_trail_length );
local cached_distance_scale_enabled     = get_bool(  cv_distance_scale_enabled );
local cached_distance_scale_start       = get_float( cv_distance_scale_start );
local cached_distance_scale_max         = get_float( cv_distance_scale_max );
local cached_max_interp_distance        = get_float( cv_max_interp_distance );
local cached_max_interp_camera_distance = get_float( cv_max_interp_camera_distance );
local cached_render_disable_tracers     = get_bool(  cv_render_disable_tracers );

-- Live-update via change callbacks
cvars.AddChangeCallback( "traj_render_enabled",             function(_, _, v) cached_render_enabled             = tobool(    v ); end );
cvars.AddChangeCallback( "traj_render_min_distance",        function(_, _, v) cached_render_min_distance        = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_spawn_fade_distance",        function(_, _, v) cached_spawn_fade_distance        = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_spawn_fade_time",            function(_, _, v) cached_spawn_fade_time            = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_spawn_offset",               function(_, _, v) cached_spawn_offset               = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_spawn_offset_max_dist",      function(_, _, v) cached_spawn_offset_max_dist      = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_min_trail_length",           function(_, _, v) cached_min_trail_length           = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_distance_scale_enabled",     function(_, _, v) cached_distance_scale_enabled     = tobool(    v ); end );
cvars.AddChangeCallback( "traj_distance_scale_start",       function(_, _, v) cached_distance_scale_start       = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_distance_scale_max",         function(_, _, v) cached_distance_scale_max         = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_max_interp_distance",        function(_, _, v) cached_max_interp_distance        = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_max_interp_camera_distance", function(_, _, v) cached_max_interp_camera_distance = tonumber(  v ); end );
cvars.AddChangeCallback( "traj_render_disable_tracers",     function(_, _, v) cached_render_disable_tracers     = tobool(    v ); end );

-- Render batches (reused each frame, avoids allocations)
local sprite_batch_core  = {};
local sprite_batch_glow  = {};
local sprite_batch_outer = {};
local beam_batch         = {};

local last_cvar_update      = 0;
local cvar_update_interval  = 1.0;

local function update_cached_cvars()
    cached_render_enabled             = get_bool(  cv_render_enabled );
    cached_render_min_distance        = get_float( cv_render_min_distance );
    cached_spawn_fade_distance        = get_float( cv_spawn_fade_distance );
    cached_spawn_fade_time            = get_float( cv_spawn_fade_time );
    cached_spawn_offset               = get_float( cv_spawn_offset );
    cached_spawn_offset_max_dist      = get_float( cv_spawn_offset_max_dist );
    cached_min_trail_length           = get_float( cv_min_trail_length );
    cached_distance_scale_enabled     = get_bool(  cv_distance_scale_enabled );
    cached_distance_scale_start       = get_float( cv_distance_scale_start );
    cached_distance_scale_max         = get_float( cv_distance_scale_max );
    cached_max_interp_distance        = get_float( cv_max_interp_distance );
    cached_max_interp_camera_distance = get_float( cv_max_interp_camera_distance );
    cached_render_disable_tracers     = get_bool(  cv_render_disable_tracers );
end

local function render_projectiles()
    local cur_real_time = unpredicted_cur_time();
    if cur_real_time - last_cvar_update > cvar_update_interval then
        update_cached_cvars();
        last_cvar_update = cur_real_time;
    end

    if not cached_render_enabled then return; end

    local cur_time_val    = tick_count() * tick_interval;
    local real_time       = unpredicted_cur_time();
    local time_since_tick = real_time - cur_time_val;
    local interp_fraction = time_since_tick / tick_interval;
    if interp_fraction > 3.0 then interp_fraction = 3.0; end

    local ply               = local_player();
    local local_eidx        = entindex( ply );
    local cam_pos           = eye_pos();
    local min_dist_sqr      = cached_render_min_distance * cached_render_min_distance;
    local spawn_fade_dist   = cached_spawn_fade_distance;
    local spawn_fade_time   = cached_spawn_fade_time;
    local spawn_offset      = cached_spawn_offset;
    local spawn_off_max_sqr = cached_spawn_offset_max_dist * cached_spawn_offset_max_dist;
    local min_trail_len     = cached_min_trail_length;
    local dist_scale_start  = cached_distance_scale_start;
    local dist_scale_max    = cached_distance_scale_max;
    local max_interp_sqr    = cached_max_interp_distance        * cached_max_interp_distance;
    local max_cam_interp_sqr = cached_max_interp_camera_distance * cached_max_interp_camera_distance;

    local core_idx = 0;
    local glow_idx = 0;
    local outer_idx = 0;
    local beam_idx  = 0;

    for eidx, _ in next, traj_projectile_store do
        local store              = traj_projectile_store[eidx];
        local active_projectiles = store.active_projectiles;
        local count              = #active_projectiles;
        local is_local           = eidx == local_eidx;

        for idx = 1, count do
            local p = active_projectiles[idx];

            local render_pos  = p.pos;
            local safe_interp = false;

            if distance_to_sqr( p.pos, p.old_pos ) <= max_interp_sqr and
               distance_to_sqr( p.pos, cam_pos    ) <= max_cam_interp_sqr then
                safe_interp = true;
            end

            if safe_interp then
                if interp_fraction <= 1.0 then
                    local ov = p.old_vel or p.vel;
                    local t  = interp_fraction;
                    local t2 = t * t;
                    local t3 = t2 * t;
                    local h1 = 2*t3 - 3*t2 + 1;
                    local h2 = -2*t3 + 3*t2;
                    local h3 = t3 - 2*t2 + t;
                    local h4 = t3 - t2;
                    render_pos = ( p.old_pos * h1 ) + ( p.pos * h2 )
                               + ( ov * h3 * tick_interval )
                               + ( p.vel * h4 * tick_interval );
                else
                    local over_time = ( interp_fraction - 1.0 ) * tick_interval;
                    render_pos = p.pos + ( p.vel * over_time );
                end
            end

            local dist_to_cam_sqr = distance_to_sqr( render_pos, cam_pos );
            if is_local and dist_to_cam_sqr < min_dist_sqr then continue; end

            local dist_to_cam    = sqrt( dist_to_cam_sqr );
            local distance_scale = 1.0;
            if cached_distance_scale_enabled and dist_to_cam > dist_scale_start then
                local ratio = ( dist_to_cam - dist_scale_start ) / dist_scale_start;
                distance_scale = clamp( 1.0 + ratio * 0.5, 1.0, dist_scale_max );
            end

            local scale_mod  = rand( 0.8, 1.2 ) * distance_scale;
            local base_size  = clamp( sqrt( p.damage ) * 0.8, 4, 18 );
            local final_size = base_size * scale_mod;

            local tflags            = p.tracer_flags;
            local disable_completely = band( tflags, 0x2 ) ~= 0;
            local no_tracer          = band( tflags, 0x1 ) ~= 0;

            if not disable_completely then
                core_idx  = core_idx + 1;
                sprite_batch_core[core_idx]  = { render_pos, final_size * 0.4, p.tracer_colors[1] };

                glow_idx  = glow_idx + 1;
                sprite_batch_glow[glow_idx]  = { render_pos, final_size,       p.tracer_colors[1] };

                outer_idx = outer_idx + 1;
                sprite_batch_outer[outer_idx] = { render_pos, final_size * 1.8, p.tracer_colors[2] };
            end

            if not disable_completely and not no_tracer and not cached_render_disable_tracers then
                local tail_start          = render_pos;
                local tail_end            = p.old_pos or render_pos;
                local tail_end_interp     = tail_end;

                if p.old_pos and p.old_vel and safe_interp then
                    if interp_fraction <= 1.0 then
                        local prev_old = p.old_pos - ( p.old_vel * tick_interval );
                        local t  = interp_fraction;
                        local t2 = t * t; local t3 = t2 * t;
                        local h1 = 2*t3-3*t2+1; local h2 = -2*t3+3*t2;
                        local h3 = t3-2*t2+t;   local h4 = t3-t2;
                        tail_end_interp = ( prev_old * h1 ) + ( p.old_pos * h2 )
                                        + ( p.old_vel * h3 * tick_interval )
                                        + ( p.old_vel * h4 * tick_interval );
                        tail_end = tail_end_interp;
                    else
                        local over_time = ( interp_fraction - 1.0 ) * tick_interval;
                        tail_end_interp = p.old_pos + ( p.vel * over_time );
                        tail_end        = tail_end_interp;
                    end
                end

                -- spawn fade
                local visual_spawn = p.spawn_pos;
                if visual_spawn and spawn_offset > 0 then
                    if distance_to_sqr( visual_spawn, cam_pos ) < spawn_off_max_sqr then
                        local vls = length_sqr( p.vel );
                        if vls > 1 then
                            visual_spawn = visual_spawn + ( p.vel * ( 1.0 / sqrt( vls ) ) * spawn_offset );
                        end
                    end
                end

                if visual_spawn and p.spawn_time then
                    local time_alive  = cur_time_val - p.spawn_time;
                    local time_fade   = clamp( time_alive / spawn_fade_time, 0, 1 );
                    local dist_sq     = distance_to_sqr( p.pos, visual_spawn );
                    local dist_fade   = dist_sq < ( spawn_fade_dist * spawn_fade_dist )
                                        and clamp( sqrt( dist_sq ) / spawn_fade_dist, 0, 1 )
                                        or 1;
                    local fade_alpha  = clamp( time_fade + dist_fade * 0.5, 0, 1 );
                    if p.old_pos then
                        tail_end = ( visual_spawn * ( 1.0 - fade_alpha ) ) + ( tail_end_interp * fade_alpha );
                    else
                        tail_end = visual_spawn;
                    end
                end

                -- enforce minimum trail length
                if p.vel and min_trail_len > 0 then
                    local trail_vec = tail_start - tail_end;
                    if length_sqr( trail_vec ) < ( min_trail_len * min_trail_len ) then
                        local vls = length_sqr( p.vel );
                        if vls > 1 then
                            tail_end = tail_start - ( p.vel * ( 1.0 / sqrt( vls ) ) * min_trail_len );
                        end
                    end
                end

                if distance_to_sqr( tail_start, tail_end ) > 4.0 then
                    beam_idx = beam_idx + 1;
                    beam_batch[beam_idx] = { tail_start, tail_end, final_size * 0.6, p.tracer_colors[2] };
                end
            end
        end
    end

    -- Draw sprites
    set_material( mat_glow );
    for i = 1, core_idx  do local s = sprite_batch_core[i];  draw_sprite( s[1], s[2], s[2], s[3] ); end
    for i = 1, glow_idx  do local s = sprite_batch_glow[i];  draw_sprite( s[1], s[2], s[2], s[3] ); end
    for i = 1, outer_idx do local s = sprite_batch_outer[i]; draw_sprite( s[1], s[2], s[2], s[3] ); end

    -- Draw beams
    set_material( mat_beam );
    for i = 1, beam_idx do
        local b = beam_batch[i];
        draw_beam( b[1], b[2], b[3], 0, 1, b[4] );
    end
end

hook.Add( "PostDrawTranslucentRenderables", "traj_render", function( drawing_depth, drawing_skybox )
    if drawing_skybox or drawing_depth then return; end
    render_projectiles();
end );

print( "[TrajSim] render loaded." );
