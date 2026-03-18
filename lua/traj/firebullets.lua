-- todo: maybe quantize position and direction to prevent precision issues

AddCSLuaFile();

local TRAJ = TRAJ;

local zero_vec      = Vector( 0, 0, 0 );
local rand          = math.Rand;
local abs           = math.abs;
local shared_random = util.SharedRandom;
local band          = bit.band;

local angle_meta  = FindMetaTable( "Angle" );
local angle_right = angle_meta.Right;
local angle_up    = angle_meta.Up;

local vector_meta    = FindMetaTable( "Vector" );
local vec_angle      = vector_meta.Angle;
local vec_dot        = vector_meta.Dot;
local vec_normalize  = vector_meta.Normalize;

local CONFIG_TYPES = CONFIG_TYPES;

local function get_weapon_spread( weapon, class_name, dir, spread, seed )
    if spread.x == 0.0 and spread.y == 0.0 then return dir; end

    local WEAPON_SPREAD_BIAS = CONFIG_TYPES["spread_bias"];
    local bias     = WEAPON_SPREAD_BIAS[class_name] or WEAPON_SPREAD_BIAS["default"];
    local flatness = abs( bias * 0.5 );
    local angle_dir = vec_angle( dir );
    local vec_r     = angle_right( angle_dir );
    local vec_u     = angle_up( angle_dir );

    local sx, sy;
    local attempt = 1;
    repeat
        sx = shared_random( "spread_x1", -1, 1, band( seed + attempt,        0x7FFFFFFF ) ) * flatness
           + shared_random( "spread_x2", -1, 1, band( seed + attempt * 1000, 0x7FFFFFFF ) ) * ( 1.0 - flatness );
        sy = shared_random( "spread_y1", -1, 1, band( seed + attempt * 2000, 0x7FFFFFFF ) ) * flatness
           + shared_random( "spread_y2", -1, 1, band( seed + attempt * 3000, 0x7FFFFFFF ) ) * ( 1.0 - flatness );
        if bias < 0.0 then
            sx = sx >= 0.0 and ( 1.0 - sx ) or ( -1.0 - sx );
            sy = sy >= 0.0 and ( 1.0 - sy ) or ( -1.0 - sy );
        end
        attempt = attempt + 1;
    until ( sx * sx + sy * sy ) <= 1.0;

    local final_dir = dir + ( sx * spread.x * vec_r ) + ( sy * spread.y * vec_u );
    vec_normalize( final_dir );
    return final_dir;
end

local TURRET_AND_MOUNTED_WEAPONS_WHITELIST = {
    ["npc_turret_floor"]   = true,
    ["npc_turret_ceiling"] = true,
    ["npc_turret_ground"]  = true,
    ["prop_vehicle_airboat"] = true,
};

local OTHER_TURRETS_FIX = {
    ["func_tank"]   = true,
    ["gmod_turret"] = true,
};

local traj_broadcast_projectile     = traj_broadcast_projectile;
local traj_calculate_lean_pos       = traj_calculate_lean_pos;
local get_weapon_speed              = get_weapon_speed;
local get_weapon_damage             = get_weapon_damage;
local get_weapon_penetration_power  = get_weapon_penetration_power;
local get_weapon_penetration_count  = get_weapon_penetration_count;
local get_weapon_drag               = get_weapon_drag;
local get_weapon_mass               = get_weapon_mass;
local get_weapon_drop               = get_weapon_drop;
local get_weapon_min_speed          = get_weapon_min_speed;
local get_weapon_max_distance       = get_weapon_max_distance;
local get_weapon_tracer_colors      = get_weapon_tracer_colors;
local get_weapon_tracer_flags       = get_weapon_tracer_flags;
local get_weapon_dropoff_start      = get_weapon_dropoff_start;
local get_weapon_dropoff_end        = get_weapon_dropoff_end;
local get_weapon_dropoff_min_multiplier = get_weapon_dropoff_min_multiplier;
local is_weapon_blacklisted         = is_weapon_blacklisted;

-- ─── SERVER ────────────────────────────────────────────────────────────────

if SERVER then
    local player_meta            = FindMetaTable( "Player" );
    local get_lean_amount        = player_meta.GetLeanAmount;
    local player_get_active_weapon = player_meta.GetActiveWeapon;

    local vector_meta    = FindMetaTable( "Vector" );
    local vec_angle      = vector_meta.Angle;
    local get_normalized = vector_meta.GetNormalized;
    local vec_length     = vector_meta.Length;

    local entity_meta    = FindMetaTable( "Entity" );
    local get_class      = entity_meta.GetClass;
    local entindex       = entity_meta.EntIndex;
    local get_velocity   = entity_meta.GetVelocity;
    local get_ground_ent = entity_meta.GetGroundEntity;

    local npc_meta             = FindMetaTable( "NPC" );
    local npc_get_active_weapon = npc_meta.GetActiveWeapon;

    local traj_npc_pistol_effect_fix = traj_npc_pistol_effect_fix;

    local NULL = NULL;

    hook.Add( "EntityFireBullets", "traj_firebullets", function( shooter, data )
        if TRAJ.disable_fire_bullets or not TRAJ["traj_projectiles_enabled"] then return; end
        if not shooter or shooter == NULL then return; end

        local inflictor     = nil;
        local is_gmod_turret = false;
        local _is_npc       = shooter:IsNPC();
        local _is_player    = shooter:IsPlayer();
        local _is_weapon    = shooter:IsWeapon();
        local lean_amount   = ( get_lean_amount and _is_player ) and get_lean_amount( shooter ) or 0.0;

        if ( not data.Inflictor or data.Inflictor == NULL ) and shooter ~= NULL then
            local shooter_class = get_class( shooter );
            if _is_player then
                inflictor = player_get_active_weapon( shooter );
            elseif _is_npc then
                if not TURRET_AND_MOUNTED_WEAPONS_WHITELIST[shooter_class] then
                    inflictor = npc_get_active_weapon( shooter );
                else
                    inflictor = shooter;
                end
            elseif OTHER_TURRETS_FIX[shooter_class] and data.Attacker ~= NULL then
                inflictor       = shooter;
                shooter         = data.Attacker;
                is_gmod_turret  = shooter_class == "gmod_turret";
            end
        else
            inflictor = data.Inflictor;
        end

        -- weapon-as-shooter fix
        if _is_weapon then
            local owner = shooter:GetOwner();
            if owner ~= NULL then shooter = owner; end
        end

        if not inflictor or inflictor == NULL or shooter == NULL then return; end

        local inflictor_class = get_class( inflictor );
        if is_weapon_blacklisted( inflictor, inflictor_class ) then return; end

        local damage             = get_weapon_damage( inflictor, inflictor_class, data.Damage );
        local speed              = get_weapon_speed( inflictor, inflictor_class, damage, data.AmmoType );
        damage                   = damage * TRAJ["traj_weapon_damage_scale"];
        speed                    = speed  * TRAJ["traj_speed_scale"];

        local src = traj_calculate_lean_pos
            and traj_calculate_lean_pos( data.Src, vec_angle( data.Dir ), lean_amount, shooter )
            or data.Src;

        if _is_npc then
            local npc_offset = TRAJ["traj_npc_shootpos_forward"];
            if npc_offset > 0 then src = src + data.Dir * npc_offset; end
        end

        local penetration_power      = get_weapon_penetration_power( inflictor, inflictor_class ) * TRAJ["traj_penetration_power_scale"];
        local penetration_count      = get_weapon_penetration_count( inflictor, inflictor_class );
        local drag                   = get_weapon_drag( inflictor, inflictor_class );
        local mass                   = get_weapon_mass( inflictor, inflictor_class );
        local drop                   = get_weapon_drop( inflictor, inflictor_class );
        local min_speed              = get_weapon_min_speed( inflictor, inflictor_class );
        local max_distance           = get_weapon_max_distance( inflictor, inflictor_class );
        local tracer_colors          = get_weapon_tracer_colors( inflictor, inflictor_class );
        local tracer_flags           = get_weapon_tracer_flags( inflictor, inflictor_class );
        local dropoff_start          = get_weapon_dropoff_start( inflictor, inflictor_class );
        local dropoff_end            = get_weapon_dropoff_end( inflictor, inflictor_class );
        local dropoff_min_multiplier = get_weapon_dropoff_min_multiplier( inflictor, inflictor_class );
        local dir    = data.Dir;
        local spread = data.Spread;

        for idx = 1, data.Num do
            local final_dir   = get_weapon_spread( inflictor, inflictor_class, dir, spread, idx * 1000 );
            local final_speed = speed;

            if TRAJ["traj_inherit_shooter_velocity"] then
                local inherited_vel = is_gmod_turret and zero_vec or ( TRAJ.shooter_velocities[shooter] or get_velocity( shooter ) );
                if TRAJ["traj_inherit_ground_entity_velocity"] then
                    local ground = get_ground_ent( shooter );
                    if ground and ground ~= NULL then
                        inherited_vel = inherited_vel + get_velocity( ground );
                    end
                end

                local scale        = TRAJ["traj_inherit_shooter_velocity_scale"];
                local combined_vel = final_dir * speed + inherited_vel * scale;
                final_dir          = get_normalized( combined_vel );
                final_speed        = vec_length( combined_vel );
            end

            traj_broadcast_projectile(
                shooter, inflictor, src,
                final_dir, final_speed,
                damage, drag, penetration_power, penetration_count,
                mass, drop, min_speed, max_distance,
                tracer_colors, tracer_flags,
                is_gmod_turret,
                dropoff_start, dropoff_end, dropoff_min_multiplier,
                data.AmmoType,
                TRAJ["traj_net_reliable"],
                idx
            );
        end

        traj_npc_pistol_effect_fix( shooter, data );
        return false;
    end );

    local MAX_PLAYERS = game.MaxPlayers();
    hook.Add( "OnEntityCreated", "traj_cleanup_players", function( ent )
        local eidx = entindex( ent );
        local store = traj_projectile_store[eidx];
        if eidx <= MAX_PLAYERS and store then
            store.received          = 0;
            store.last_received_idx = 0;
            store.active_projectiles = {};
        end
    end );
end

-- ─── CLIENT ────────────────────────────────────────────────────────────────

if CLIENT then
    local local_player   = LocalPlayer;
    local band           = bit.band;
    local bxor           = bit.bxor;
    local cur_time       = CurTime;
    local floor          = math.floor;
    local tick_interval  = engine.TickInterval();
    local NULL           = NULL;

    local entity_meta    = FindMetaTable( "Entity" );
    local get_class      = entity_meta.GetClass;
    local get_velocity   = entity_meta.GetVelocity;
    local get_ground_ent = entity_meta.GetGroundEntity;
    local entindex       = entity_meta.EntIndex;

    local player_meta            = FindMetaTable( "Player" );
    local get_lean_amount        = player_meta.GetLeanAmount;
    local player_get_active_weapon = player_meta.GetActiveWeapon;

    local vector_meta    = FindMetaTable( "Vector" );
    local vec_angle_meta = vector_meta.Angle;
    local get_normalized = vector_meta.GetNormalized;
    local vec_length     = vector_meta.Length;

    local function create_local_projectile( shooter, weapon, pos, dir, speed, damage, drag, penetration_power, penetration_count, mass, drop, min_speed, max_distance, tracer_colors, tracer_flags, dropoff_start, dropoff_end, dropoff_min_multiplier, ammo_type, bullet_idx )
        local eidx = entindex( shooter );
        if not traj_projectile_store[eidx] then
            traj_create_projectile_store( eidx );
        end

        local time       = cur_time();
        local tick       = floor( 0.5 + time / tick_interval );
        local seed       = band( tick * 73856093 + eidx * 19349663 + ( bullet_idx or 1 ) * 83492791, 0x7FFFFFFF );
        local store      = traj_projectile_store[eidx];
        local proj_idx   = band( store.received - 1, store.buffer_size - 1 ) + 1;
        local projectile = store.buffer[proj_idx];
        store.received   = store.received + 1;

        projectile.weapon                 = weapon;
        projectile.time                   = time;
        projectile.pos.x                  = pos.x;
        projectile.pos.y                  = pos.y;
        projectile.pos.z                  = pos.z;
        projectile.dir.x                  = dir.x;
        projectile.dir.y                  = dir.y;
        projectile.dir.z                  = dir.z;
        projectile.speed                  = speed;
        projectile.damage                 = damage;
        projectile.damage_initial         = damage;
        projectile.drag                   = drag;
        projectile.penetration_power      = penetration_power;
        projectile.penetration_count      = penetration_count;
        projectile.last_hit_entity        = nil;
        projectile.hit                    = false;
        projectile.mass                   = mass;
        projectile.drop                   = drop;
        projectile.min_speed              = min_speed;
        projectile.distance_traveled      = 0.0;
        projectile.max_distance           = max_distance;
        projectile.random_seed            = seed;
        projectile.old_pos.x              = pos.x;
        projectile.old_pos.y              = pos.y;
        projectile.old_pos.z              = pos.z;
        projectile.tracer_colors[1]       = tracer_colors[1];
        projectile.tracer_colors[2]       = tracer_colors[2];
        projectile.tracer_flags           = tracer_flags;
        projectile.is_gmod_turret         = false;
        projectile.spawn_pos.x            = pos.x;
        projectile.spawn_pos.y            = pos.y;
        projectile.spawn_pos.z            = pos.z;
        projectile.spawn_time             = time;
        projectile.vel.x                  = dir.x * speed;
        projectile.vel.y                  = dir.y * speed;
        projectile.vel.z                  = dir.z * speed;
        projectile.old_vel.x              = projectile.vel.x;
        projectile.old_vel.y              = projectile.vel.y;
        projectile.old_vel.z              = projectile.vel.z;
        projectile.dropoff_start          = dropoff_start;
        projectile.dropoff_end            = dropoff_end;
        projectile.dropoff_min_multiplier = dropoff_min_multiplier;
        projectile.ammo_type              = ammo_type;

        store.active_projectiles[#store.active_projectiles + 1] = projectile;
    end

    local is_first_time_predicted = IsFirstTimePredicted;

    hook.Add( "EntityFireBullets", "traj_firebullets", function( shooter, data )
        if not TRAJ["traj_projectiles_enabled"]       then return; end
        if TRAJ.currently_using_firebullets           then return; end
        if TRAJ["traj_disable_clientside_prediction"] then return false; end
        if not is_first_time_predicted()              then return false; end

        local local_ply = local_player();
        if shooter ~= local_ply then
            if shooter:IsWeapon() then shooter = shooter:GetOwner(); end
            if shooter ~= local_ply then return false; end
        end

        local inflictor = data.Inflictor;
        if not inflictor or inflictor == NULL then
            inflictor = player_get_active_weapon( shooter );
        end
        if not inflictor or inflictor == NULL then return false; end

        local inflictor_class = get_class( inflictor );
        if is_weapon_blacklisted( inflictor, inflictor_class ) then return; end

        local damage             = get_weapon_damage( inflictor, inflictor_class, data.Damage );
        local speed              = get_weapon_speed( inflictor, inflictor_class, damage, data.AmmoType );
        damage                   = damage * TRAJ["traj_weapon_damage_scale"];
        speed                    = speed  * TRAJ["traj_speed_scale"];

        local lean_amount = get_lean_amount and get_lean_amount( shooter ) or 0.0;
        local src = traj_calculate_lean_pos
            and traj_calculate_lean_pos( data.Src, vec_angle_meta( data.Dir ), lean_amount, shooter )
            or data.Src;

        local penetration_power      = get_weapon_penetration_power( inflictor, inflictor_class ) * TRAJ["traj_penetration_power_scale"];
        local penetration_count      = get_weapon_penetration_count( inflictor, inflictor_class );
        local drag                   = get_weapon_drag( inflictor, inflictor_class );
        local mass                   = get_weapon_mass( inflictor, inflictor_class );
        local drop                   = get_weapon_drop( inflictor, inflictor_class );
        local min_speed              = get_weapon_min_speed( inflictor, inflictor_class );
        local max_distance           = get_weapon_max_distance( inflictor, inflictor_class );
        local tracer_colors          = get_weapon_tracer_colors( inflictor, inflictor_class );
        local tracer_flags           = get_weapon_tracer_flags( inflictor, inflictor_class );
        local dropoff_start          = get_weapon_dropoff_start( inflictor, inflictor_class );
        local dropoff_end            = get_weapon_dropoff_end( inflictor, inflictor_class );
        local dropoff_min_multiplier = get_weapon_dropoff_min_multiplier( inflictor, inflictor_class );
        local dir    = data.Dir;
        local spread = data.Spread;

        for idx = 1, data.Num do
            local final_dir   = get_weapon_spread( inflictor, inflictor_class, dir, spread, idx * 1000 );
            local final_speed = speed;

            if TRAJ["traj_inherit_shooter_velocity"] then
                local inherited_vel = TRAJ.shooter_velocities[shooter] or get_velocity( shooter );
                if TRAJ["traj_inherit_ground_entity_velocity"] then
                    local ground = get_ground_ent( shooter );
                    if ground and ground ~= NULL then
                        inherited_vel = inherited_vel + get_velocity( ground );
                    end
                end

                local scale        = TRAJ["traj_inherit_shooter_velocity_scale"];
                local combined_vel = final_dir * speed + inherited_vel * scale;
                final_dir          = get_normalized( combined_vel );
                final_speed        = vec_length( combined_vel );
            end

            create_local_projectile(
                shooter, inflictor, src,
                final_dir, final_speed,
                damage, drag, penetration_power, penetration_count,
                mass, drop, min_speed, max_distance,
                tracer_colors, tracer_flags,
                dropoff_start, dropoff_end, dropoff_min_multiplier,
                data.AmmoType, idx
            );
        end

        return false;
    end );
end

print( "[TrajSim] firebullets loaded." );
