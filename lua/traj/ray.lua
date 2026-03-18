AddCSLuaFile();

local TRAJ  = TRAJ;
local vector = Vector;

local MASK_SHOT_HULL  = 0x600400B;
local CONTENTS_HITBOX = 0x40000000;
local MASK_TRACE      = 0x4600400B;
local SURF_HITBOX     = 0x8000;

local trace_line_ex    = util.TraceLine;
local point_contents   = util.PointContents;
local band             = bit.band;

local vector_meta = FindMetaTable( "Vector" );
local vec_dot     = vector_meta.Dot;

local projectile_trace_config = {
    start  = vector( 0, 0, 0 ),
    endpos = vector( 0, 0, 0 ),
    mask   = MASK_TRACE,
    filter = {},
};

function traj_trace_to_exit( enter_trace, start_pos, dir, mins, maxs, shooter )
    local first_contents = point_contents( start_pos );
    local max_distance   = TRAJ["traj_penetration_trace_to_exit_max_distance"];
    local step_size      = TRAJ["traj_penetration_trace_to_exit_step_size"];

    for dist = step_size, max_distance, step_size do
        local check_pos = start_pos + ( dir * dist );

        if first_contents == 0 then
            first_contents = point_contents( check_pos );
        end

        local cur_contents = point_contents( check_pos );
        if ( band( cur_contents, MASK_SHOT_HULL ) == 0 )
        or ( band( cur_contents, CONTENTS_HITBOX ) ~= 0 and cur_contents ~= first_contents ) then

            local exit_trace = trace_line_ex({
                start  = check_pos,
                endpos = check_pos - ( dir * step_size ),
                mask   = MASK_SHOT_HULL,
                filter = shooter,
                mins   = mins,
                maxs   = maxs,
            });

            if exit_trace.StartSolid and band( exit_trace.SurfaceFlags, SURF_HITBOX ) ~= 0 then
                local box_trace = trace_line_ex({
                    start  = check_pos,
                    endpos = start_pos,
                    mask   = MASK_SHOT_HULL,
                    filter = exit_trace.Entity,
                    mins   = mins,
                    maxs   = maxs,
                });

                if ( box_trace.Fraction < 1.0 or box_trace.AllSolid ) and not box_trace.StartSolid then
                    return box_trace.HitPos, box_trace;
                end
                continue;
            end

            if not ( exit_trace.Fraction < 1.0 or exit_trace.AllSolid or exit_trace.StartSolid )
            or exit_trace.StartSolid then
                continue;
            end

            if band( exit_trace.SurfaceFlags, 0x80 ) ~= 0 then  -- NODRAW
                if band( enter_trace.SurfaceFlags, 0x80 ) ~= 0 then
                    return check_pos, exit_trace;
                end
            end

            if vec_dot( exit_trace.HitNormal, dir ) <= 1.0 then
                return exit_trace.HitPos, exit_trace;
            end
        end
    end

    return nil, nil;
end

function traj_projectile_move_trace( start, endpos, ignore_ents )
    projectile_trace_config.start  = start;
    projectile_trace_config.endpos = endpos;
    projectile_trace_config.filter = ignore_ents;
    return trace_line_ex( projectile_trace_config );
end

print( "[TrajSim] ray loaded." );
