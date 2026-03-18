AddCSLuaFile();

if SERVER then
    hook.Add( "OnEntityCreated", "traj_props_precache_gibs", function( ent )
        timer.Simple( 0, function()
            if not IsValid( ent ) then return; end
            if ent:GetClass() ~= "prop_physics" then return; end
            if not ent:GetModel() then return; end
            ent:PrecacheGibs();
        end );
    end );
end

print( "[TrajSim] props loaded." );
