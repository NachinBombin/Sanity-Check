-- Compatibility shim for Enhanced/Dynamic Blood Splatters
-- Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=2837128795

AddCSLuaFile();

local TRAJ = TRAJ;

local is_singleplayer = game.SinglePlayer();
local is_valid        = IsValid;
local effect          = util.Effect;
local effect_data     = EffectData;
local _CLIENT         = CLIENT;
local _SERVER         = SERVER;

local entity_meta = FindMetaTable( "Entity" );
local get_owner   = entity_meta.GetOwner;

local effect_data_meta = FindMetaTable( "CEffectData" );
local set_origin    = effect_data_meta.SetOrigin;
local set_normal    = effect_data_meta.SetNormal;
local set_magnitude = effect_data_meta.SetMagnitude;
local set_radius    = effect_data_meta.SetRadius;
local set_entity    = effect_data_meta.SetEntity;
local set_flags     = effect_data_meta.SetFlags;

local convar_meta = FindMetaTable( "ConVar" );
local get_bool    = convar_meta.GetBool;

local cv_splatter_enabled = nil;
local cv_splatter_predict = nil;

local dyn_splatter_backup = nil;
local splatter_patched    = false;

local function should_bullet_impact( ent )
    if is_singleplayer and _SERVER then return true; end
    if _CLIENT and not is_singleplayer then return true; end

    local owner      = get_owner( ent );
    local is_firing  = ent:IsPlayer() or ( ent:IsWeapon() and is_valid( owner ) and owner:IsPlayer() );
    if _SERVER and not is_singleplayer and not is_firing then return true; end

    return false;
end

function traj_dyn_splatter( shooter, hit_entity, hit_pos, hit_normal, damage )
    if not cv_splatter_enabled or not get_bool( cv_splatter_enabled ) or not should_bullet_impact( shooter ) then return false; end

    local ed = effect_data();
    set_origin(    ed, hit_pos );
    set_normal(    ed, -hit_normal );
    set_magnitude( ed, 1.2 );
    set_radius(    ed, damage );
    set_entity(    ed, hit_entity );
    set_flags(     ed, hit_entity:GetBloodColor() + 1 );
    effect( "dynamic_blood_splatter_effect", ed, true, true );

    return true;
end

local hook_add    = hook.Add;
local hook_remove = hook.Remove;

function traj_fx_patch_dyn_splatter( enable )
    if not dyn_splatter_backup then return; end

    if enable then
        hook_add( "EntityFireBullets", "dynsplatter", dyn_splatter_backup );
        splatter_patched = false;
    else
        hook_remove( "EntityFireBullets", "dynsplatter" );
        splatter_patched = true;
    end
end

timer.Create( "traj_patch_dyn_splatter", 3, 0, function()
    if not dyn_splatter_backup then
        local tbl = hook.GetTable()["EntityFireBullets"];
        if tbl then dyn_splatter_backup = tbl["dynsplatter"]; end

        if not dyn_splatter_backup then return; end

        cv_splatter_enabled = GetConVar( "dynamic_blood_splatter_enable_mod" );
        cv_splatter_predict = GetConVar( "dynamic_blood_splatter_predict" );
    end

    if TRAJ["traj_projectiles_enabled"] then
        if not splatter_patched then
            hook.Remove( "EntityFireBullets", "dynsplatter" );
            splatter_patched = true;
            print( "[TrajSim] patched dynsplatter" );
        end
    else
        if splatter_patched then
            hook.Add( "EntityFireBullets", "dynsplatter", dyn_splatter_backup );
            splatter_patched = false;
            print( "[TrajSim] unpatched dynsplatter" );
        end
    end
end );

print( "[TrajSim] enhanced_blood_splatters hack loaded." );
