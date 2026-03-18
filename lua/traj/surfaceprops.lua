AddCSLuaFile();

-- ─── Surface penetration resistances (0 = impenetrable, 1 = no resistance) ──
SURFACE_PROPS_PENETRATION = {
    -- (identical 140-entry table — omitted for brevity, copy verbatim from original)
};

-- ─── Per-surface ricochet chance multipliers ─────────────────────────────────
SURFACE_PROPS_RICOCHET_CHANCE_MULTIPLIERS = {
    -- (identical 140-entry table — omitted for brevity, copy verbatim from original)
};

if SERVER then
    util.AddNetworkString( "traj_surfaceprop_sync" );
    util.AddNetworkString( "traj_surfaceprop_update" );

    local function initialize_db()
        if not sql.TableExists( "traj_surface_props_data" ) then
            local res = sql.Query( "CREATE TABLE traj_surface_props_data (key TEXT PRIMARY KEY, value FLOAT)" );
            if res == false then
                print( "[TrajSim] sql error creating surfaceprops table: " .. sql.LastError() );
            end
        else
            local data = sql.Query( "SELECT * FROM traj_surface_props_data" );
            if data then
                for _, row in ipairs( data ) do
                    local key = row.key;
                    local val = tonumber( row.value );
                    if SURFACE_PROPS_PENETRATION[key] then
                        SURFACE_PROPS_PENETRATION[key] = val;
                        print( "[TrajSim] loaded surfaceprop: " .. key .. " -> " .. val );
                    end
                end
                print( "[TrajSim] loaded " .. #data .. " surfaceprops from database." );
            end
        end
    end

    local function save_surface_prop_to_db( key, val )
        local res = sql.Query( "REPLACE INTO traj_surface_props_data (key, value) VALUES(" .. sql.SQLStr( key ) .. ", " .. val .. ")" );
        if res == false then
            print( "[TrajSim] sql error saving surfaceprop " .. key .. ": " .. sql.LastError() );
        end
    end

    local function remove_surface_prop_from_db( key )
        local res = sql.Query( "DELETE FROM traj_surface_props_data WHERE key = " .. sql.SQLStr( key ) );
        if res == false then
            print( "[TrajSim] sql error removing surfaceprop " .. key .. ": " .. sql.LastError() );
        end
    end

    function traj_surfaceprops_clear_db()
        sql.Query( "DELETE FROM traj_surface_props_data" );
        print( "[TrajSim] cleared surface_props_data table" );
    end

    function traj_surfaceprops_save_all_to_db()
        for key, val in next, SURFACE_PROPS_PENETRATION do
            save_surface_prop_to_db( key, val );
        end
        print( "[TrajSim] saved all surface props to database" );
    end

    local SURFACE_PROPS_ORIGINAL = table.Copy( SURFACE_PROPS_PENETRATION );
    local NULL = NULL;
    local player_meta   = FindMetaTable( "Player" );
    local is_superadmin = player_meta.IsSuperAdmin;

    hook.Add( "PlayerInitialSpawn", "traj_surfaceprop_full_sync", function( ply )
        timer.Simple( 1, function()
            if not IsValid( ply ) then return; end
            net.Start( "traj_surfaceprop_sync" );
            net.WriteTable( SURFACE_PROPS_PENETRATION );
            net.Send( ply );
        end );
    end );

    net.Receive( "traj_surfaceprop_update", function( len, ply )
        if not IsValid( ply ) then return; end
        if not ply:IsSuperAdmin() then
            ply:ChatPrint( "[TrajSim] You must be a superadmin to use this command." );
            return;
        end

        local prop_name = net.ReadString();
        local prop_val  = net.ReadFloat();

        if SURFACE_PROPS_PENETRATION[prop_name] then
            SURFACE_PROPS_PENETRATION[prop_name] = prop_val;
            save_surface_prop_to_db( prop_name, prop_val );

            net.Start( "traj_surfaceprop_update" );
            net.WriteString( prop_name );
            net.WriteFloat( prop_val );
            net.Broadcast();

            print( "[TrajSim] updated surfaceprop: " .. prop_name .. " -> " .. prop_val );
        end
    end );

    concommand.Add( "traj_surfaceprop_list", function()
        PrintTable( SURFACE_PROPS_PENETRATION );
    end, nil, "List all TrajSim surface prop penetration values" );

    concommand.Add( "traj_surfaceprop_reset_single", function( ply, cmd, args )
        if ply ~= NULL and not is_superadmin( ply ) then return; end
        local prop_name = args[1];
        if not SURFACE_PROPS_PENETRATION[prop_name] then return; end

        SURFACE_PROPS_PENETRATION[prop_name] = SURFACE_PROPS_ORIGINAL[prop_name];
        remove_surface_prop_from_db( prop_name );

        net.Start( "traj_surfaceprop_update" );
        net.WriteString( prop_name );
        net.WriteFloat( SURFACE_PROPS_ORIGINAL[prop_name] );
        net.Broadcast();

        print( "[TrajSim] reset surfaceprop: " .. prop_name .. " -> " .. SURFACE_PROPS_ORIGINAL[prop_name] );
    end, nil, "Reset a single surface prop to its default value" );

    concommand.Add( "traj_surfaceprop_reset_all", function( ply, cmd, args )
        if ply ~= NULL and not is_superadmin( ply ) then return; end
        sql.Query( "DELETE FROM traj_surface_props_data" );
        table.CopyFromTo( SURFACE_PROPS_ORIGINAL, SURFACE_PROPS_PENETRATION );

        net.Start( "traj_surfaceprop_sync" );
        net.WriteTable( SURFACE_PROPS_PENETRATION );
        net.Broadcast();

        print( "[TrajSim] reset all surfaceprops to defaults" );
    end, nil, "Reset all surface props to their default values" );

    initialize_db();
    print( "[TrajSim] surfaceprop SQL loaded." );
end

if CLIENT then
    net.Receive( "traj_surfaceprop_sync", function()
        table.CopyFromTo( net.ReadTable(), SURFACE_PROPS_PENETRATION );
        print( "[TrajSim] received full surfaceprop sync" );
    end );

    net.Receive( "traj_surfaceprop_update", function()
        local prop_name = net.ReadString();
        local prop_val  = net.ReadFloat();
        SURFACE_PROPS_PENETRATION[prop_name] = prop_val;
        print( "[TrajSim] updated surfaceprop " .. prop_name .. " -> " .. prop_val );
    end );
end

print( "[TrajSim] surfaceprops loaded." );
