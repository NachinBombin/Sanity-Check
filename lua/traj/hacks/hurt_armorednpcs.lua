-- Compatibility shim for Bullets Hurt Armored NPCs
-- Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3047373358

local TRAJ = TRAJ;

local bullets_hurt_armorednpcs         = nil;
local bullets_hurt_armorednpcs_patched = false;

local D_LI     = D_LI;
local is_valid = IsValid;

local convar_meta = FindMetaTable( "ConVar" );
local get_bool    = convar_meta.GetBool;

function traj_hurt_armorednpcs( shooter, trace, dmginfo )
    if is_valid( trace.Entity ) and trace.Entity.CustomBulletHit then
        local friendly        = shooter.Disposition and shooter:Disposition( trace.Entity ) == D_LI;
        local driver          = trace.Entity.Driver;
        local driver_friendly = shooter.Disposition and is_valid( driver ) and shooter:Disposition( driver ) == D_LI;

        if not friendly and not driver_friendly then
            trace.Entity:CustomBulletHit( trace, dmginfo );
            return true;
        end
    end
    return false;
end

local hook_add    = hook.Add;
local hook_remove = hook.Remove;

function traj_fx_patch_hurt_armorednpcs( enable )
    if not bullets_hurt_armorednpcs then return; end

    if enable then
        hook_add( "EntityFireBullets", "BulletsHurtArmoredNPCs", bullets_hurt_armorednpcs );
        bullets_hurt_armorednpcs_patched = false;
    else
        hook_remove( "EntityFireBullets", "BulletsHurtArmoredNPCs" );
        bullets_hurt_armorednpcs_patched = true;
    end
end

timer.Create( "traj_hack_hurt_armorednpcs", 3, 0, function()
    if not bullets_hurt_armorednpcs then
        local tbl = hook.GetTable()["EntityFireBullets"];
        if tbl then bullets_hurt_armorednpcs = tbl["BulletsHurtArmoredNPCs"]; end
    end

    if not bullets_hurt_armorednpcs then return; end

    if not TRAJ["traj_projectiles_enabled"] then
        if bullets_hurt_armorednpcs_patched then
            hook.Add( "EntityFireBullets", "BulletsHurtArmoredNPCs", bullets_hurt_armorednpcs );
            bullets_hurt_armorednpcs_patched = false;
            print( "[TrajSim] unpatched bullets_hurt_armorednpcs" );
        end
    else
        if not bullets_hurt_armorednpcs_patched then
            hook.Remove( "EntityFireBullets", "BulletsHurtArmoredNPCs" );
            bullets_hurt_armorednpcs_patched = true;
            print( "[TrajSim] patched bullets_hurt_armorednpcs" );
        end
    end
end );

print( "[TrajSim] hurt_armorednpcs hack loaded." );
