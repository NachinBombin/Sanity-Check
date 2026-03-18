AddCSLuaFile();

-- TrajSim — Trajectory Simulation System
-- Load order matters. Each file depends on the ones above it.

TRAJ = TRAJ or {};
TRAJ.shooter_velocities = TRAJ.shooter_velocities or {};

local function traj_include( path )
    if SERVER then
        include( path );
    end
    if CLIENT then
        include( path );
    end
end

-- 1. ConVar definitions (must be first — everything reads from TRAJ_CVARS)
traj_include( "traj/cvars.lua" );

-- 2. Cache: populate the TRAJ[] fast-access table from cvars
traj_include( "traj/cache.lua" );

-- 3. Surface properties (penetration resistance + ricochet per material)
traj_include( "traj/surfaceprops.lua" );

-- 4. Raycasting helpers (traj_trace_to_exit, traj_projectile_move_trace)
traj_include( "traj/ray.lua" );

-- 5. Prop precaching
traj_include( "traj/props.lua" );

-- 6. Penetration + ricochet logic
traj_include( "traj/penetration.lua" );

-- 7. Net: projectile store + broadcast_projectile / net.Receive
traj_include( "traj/net.lua" );

-- 8. FireBullets hook patch
traj_include( "traj/firebullets.lua" );

-- 9. Projectile movement, physics, wind, gravity, drag
traj_include( "traj/move.lua" );

-- 10. Client-side rendering (trails, tracers)
traj_include( "traj/render.lua" );

-- 11. Debug HUD and overlay commands
traj_include( "traj/debug.lua" );

print( "[TrajSim] fully loaded." );
