-- Compatibility shim for MoreTracers / NPC Pistol Effect Fix
-- Workshop: https://steamcommunity.com/sharedfiles/filedetails/?id=3061075767

local TRAJ = TRAJ;

local next                  = next;
local muzzleflash_moretracers = nil;
local muzzleflash_pistolfix   = nil;

timer.Create( "traj_hack_muzzleflash", 3, 0, function()
    if not muzzleflash_moretracers then
        local tbl = hook.GetTable()["EntityFireBullets"];
        if tbl then muzzleflash_moretracers = tbl["MoreTracersForHL2Weps"]; end
    end

    if not muzzleflash_pistolfix then
        local tbl = hook.GetTable()["EntityFireBullets"];
        if tbl then muzzleflash_pistolfix = tbl["NPCPistolEffectFix"]; end
    end

    if not muzzleflash_moretracers or not muzzleflash_pistolfix then return; end

    if not TRAJ["traj_projectiles_enabled"] then
        hook.Add( "EntityFireBullets", "MoreTracersForHL2Weps", muzzleflash_moretracers );
        hook.Add( "EntityFireBullets", "NPCPistolEffectFix",    muzzleflash_pistolfix );
    else
        hook.Remove( "EntityFireBullets", "MoreTracersForHL2Weps" );
        hook.Remove( "EntityFireBullets", "NPCPistolEffectFix" );
    end
end );

function traj_npc_pistol_effect_fix( shooter, data )
    if muzzleflash_pistolfix then
        muzzleflash_pistolfix( shooter, data );
    end
end

print( "[TrajSim] muzzleflash hack loaded." );
