AddCSLuaFile();

local TRAJ = TRAJ;

if SERVER then
    include( "realistic_blood.lua" );
    include( "shellshock.lua" );
    include( "muzzleflash.lua" );
    include( "hurt_armorednpcs.lua" );
end

include( "enhanced_blood_splatters.lua" );

local traj_fx_patch_rlb_fire_bullets    = traj_fx_patch_rlb_fire_bullets;
local traj_fx_patch_shellshock          = traj_fx_patch_shellshock;
local traj_fx_patch_hurt_armorednpcs    = traj_fx_patch_hurt_armorednpcs;
local traj_fx_patch_dyn_splatter        = traj_fx_patch_dyn_splatter;

function traj_fx_patch_all( enable )
    TRAJ.currently_using_firebullets = enable;
    if SERVER then
        traj_fx_patch_rlb_fire_bullets( enable );
        traj_fx_patch_shellshock( enable );
        traj_fx_patch_hurt_armorednpcs( enable );
        traj_fx_patch_dyn_splatter( enable );
    end
end

print( "[TrajSim] hacks loaded." );
